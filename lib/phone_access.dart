import 'dart:async';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'auth_theme.dart';
import 'aihc_brand.dart';
import 'dashboard_motion_icon.dart';

bool validInternationalPhone(String n) =>
    RegExp(r'^\+[1-9][0-9]{7,14}$').hasMatch(n);

String phoneAuthFailureMessage(String code) => switch (code) {
  'network-request-failed' => 'Check your internet connection and try again.',
  'invalid-phone-number' => 'Enter a valid phone number with country code.',
  'invalid-verification-code' => 'The verification code was rejected. Check it and try again.',
  'session-expired' || 'invalid-verification-id' => 'The verification session expired. Request another code.',
  'too-many-requests' || 'quota-exceeded' => 'SMS verification is temporarily unavailable. Try again later or use email sign-in.',
  'operation-not-allowed' || 'app-not-authorized' || 'billing-not-enabled' =>
    'SMS verification is unavailable for this app configuration. Use email sign-in.',
  _ => 'Verification failed. Check your code or try again.',
};

class PhoneAccess extends StatefulWidget {
  const PhoneAccess({super.key, this.link = false});
  final bool link;
  @override
  State<PhoneAccess> createState() => _PhoneAccessState();
}

class _PhoneAccessState extends State<PhoneAccess> {
  final phone = TextEditingController(), code = TextEditingController();
  String? verification;
  String message = '';
  bool busy = false, finishing = false;
  int generation = 0;
  Timer? smsWatchdog;
  late final owner = FirebaseAuth.instance.currentUser?.uid;
  @override
  void dispose() {
    generation++;
    smsWatchdog?.cancel();
    phone.dispose();
    code.dispose();
    super.dispose();
  }

  bool valid(int g) =>
      mounted &&
      generation == g &&
      (!widget.link ||
          owner != null && FirebaseAuth.instance.currentUser?.uid == owner);
  void requestFailed(int g, String feedback) {
    if (!valid(g) || finishing || verification != null) return;
    smsWatchdog?.cancel();
    setState(() {
      generation++; // Retire callbacks from the failed or timed-out SMS attempt.
      busy = false;
      message = feedback;
    });
  }

  Future<void> submit(PhoneAuthCredential credential, int g) async {
    if (finishing || !valid(g) || ModalRoute.of(context)?.isCurrent == false) return;
    smsWatchdog?.cancel();
    setState(() {
      finishing = true;
      busy = true;
    });
    try {
      if (widget.link) {
        await FirebaseAuth.instance.currentUser!.linkWithCredential(credential);
      } else {
        await FirebaseAuth.instance.signInWithCredential(credential);
      }
      if (valid(g)) {
        generation++; // Ignore late native callbacks after success.
        if (ModalRoute.of(context)?.isCurrent != false) {
          Navigator.of(context).pop();
        } else {
          // Do not pop a different route if navigation changed during verification.
          setState(() { finishing = false; busy = false; });
        }
      }
    } on FirebaseAuthException catch (error) {
      if (valid(g)) setState(() => message = phoneAuthFailureMessage(error.code));
    } catch (_) {
      if (valid(g)) setState(() => message = 'Verification failed. Check the code or sign in again before linking.');
    } finally {
      if (valid(g)) {
        setState(() { finishing = false; busy = false; });
      }
    }
  }

  Future<void> send() async {
    if (busy || finishing) return;
    final n = phone.text.trim();
    if (!validInternationalPhone(n)) {
      setState(() => message = 'Include your country code, for example +91 followed by your number.');
      return;
    }
    final g = ++generation;
    smsWatchdog?.cancel();
    setState(() {
      busy = true;
      message = 'Requesting a verification SMS…';
      verification = null;
      code.clear();
    });
    // Bound the SMS-request UI only. Never time out an in-flight Firebase
    // credential write: it might still complete and change the real session.
    smsWatchdog = Timer(const Duration(seconds: 75), () =>
      requestFailed(g, 'SMS request did not complete. Check your connection and try again.'));
    try {
      await FirebaseAuth.instance.verifyPhoneNumber(
        phoneNumber: n,
        timeout: const Duration(seconds: 60),
        verificationCompleted: (c) => submit(c, g),
        verificationFailed: (error) => requestFailed(g, phoneAuthFailureMessage(error.code)),
        codeSent: (id, _) {
          if (!valid(g)) return;
          smsWatchdog?.cancel();
          setState(() {
            verification = id;
            // Store the manual code ID even during automatic verification.
            // Do not unlock controls or overwrite progress while signing in.
            if (!finishing) {
              busy = false;
              message = 'Enter the SMS code sent to this number.';
            }
          });
        },
        codeAutoRetrievalTimeout: (id) {
          if (!valid(g)) return;
          smsWatchdog?.cancel();
          setState(() {
            final first = verification == null;
            verification ??= id;
            if (first && !finishing) {
              busy = false;
              message = 'Enter the SMS code manually or request another.';
            }
          });
        },
      );
    } on FirebaseAuthException catch (error) {
      requestFailed(g, phoneAuthFailureMessage(error.code));
    } catch (_) {
      requestFailed(g, 'Unable to request SMS verification. Please retry.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = authTheme(Theme.of(context));
    final c = theme.colorScheme;
    final t = theme.textTheme;
    return Theme(data: theme, child: PopScope(canPop: !finishing, child: Scaffold(
      backgroundColor: c.surfaceContainerLowest,
      appBar: AppBar(backgroundColor: c.surfaceContainerLowest,
        foregroundColor: c.onSurface,
        title: Text(widget.link ? 'Link verified phone' : 'Phone sign-in')),
      body: SafeArea(child: SingleChildScrollView(
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        padding: const EdgeInsets.all(24),
        child: Center(child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            const Center(child: AnimatedAihcLogo(size: 72)),
            const SizedBox(height: 20),
            Text(verification == null ? 'Verify your phone' : 'Enter your verification code',
              style: t.headlineSmall),
            const SizedBox(height: 8),
            Text(widget.link ? 'Link your number to this account for future sign-in.' : 'Use a number linked to your account. A new number creates a separate phone-only account. Blood coordination also requires a verified email.',
              style: t.bodyMedium?.copyWith(color: c.onSurfaceVariant)),
            const SizedBox(height: 14),
            DecoratedBox(decoration: BoxDecoration(color: c.secondaryContainer,
              borderRadius: BorderRadius.circular(14)),
              child: Padding(padding: const EdgeInsets.all(12),
                child: Text('Requesting a code shares your number with Firebase for authentication. SMS charges may apply.',
                  style: t.bodySmall?.copyWith(color: c.onSecondaryContainer)))),
            const SizedBox(height: 20),
            TextField(
              controller: phone,
              enabled: !busy && verification == null,
              keyboardType: TextInputType.phone,
              style: t.bodyMedium?.copyWith(fontSize: 16),
              decoration: const InputDecoration(
                labelText: 'Phone number with country code',
                prefixIcon: DashboardMotionIcon(Icons.phone_android),
              ),
            ),
            const SizedBox(height: 16),
            if (verification == null)
              FilledButton.icon(
                onPressed: busy ? null : send,
                icon: const DashboardMotionIcon(Icons.sms_outlined),
                label: const Text('Send SMS code'),
              )
            else ...[
              TextField(
                controller: code,
                enabled: !busy,
                maxLength: 6,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                autofillHints: const [AutofillHints.oneTimeCode],
                keyboardType: TextInputType.number,
                style: t.bodyMedium?.copyWith(fontSize: 16),
                decoration: const InputDecoration(labelText: 'Six-digit code',
                  prefixIcon: DashboardMotionIcon(Icons.lock_outline)),
              ),
              const SizedBox(height: 12),
              FilledButton.icon(
                onPressed: busy ? null : () {
                  if (code.text.length != 6) {
                    setState(() => message = 'Enter the six-digit code.');
                    return;
                  }
                  submit(PhoneAuthProvider.credential(
                    verificationId: verification!, smsCode: code.text), generation);
                },
                icon: const DashboardMotionIcon(Icons.verified_outlined),
                label: const Text('Verify code'),
              ),
              const SizedBox(height: 8),
              TextButton(
                onPressed: busy ? null : () {
                  setState(() {
                    generation++;
                    verification = null;
                    message = '';
                    code.clear();
                  });
                },
                child: const Text('Change number or resend'),
              ),
            ],
            if (busy) ...[
              const SizedBox(height: 12),
              const LinearProgressIndicator(semanticsLabel: 'Verifying phone'),
            ],
            if (message.isNotEmpty) ...[
              const SizedBox(height: 12),
              Semantics(liveRegion: true, child: Text(message,
                style: t.bodyMedium?.copyWith(color: c.onSurface))),
            ],
          ]),
        )),
      )),
    )));
  }
}
