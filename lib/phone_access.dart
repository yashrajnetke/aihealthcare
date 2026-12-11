import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

bool validInternationalPhone(String n) =>
    RegExp(r'^\+[1-9][0-9]{7,14}$').hasMatch(n);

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
  late final owner = FirebaseAuth.instance.currentUser?.uid;
  @override
  void dispose() {
    generation++;
    phone.dispose();
    code.dispose();
    super.dispose();
  }

  bool valid(int g) =>
      mounted &&
      generation == g &&
      (!widget.link ||
          owner != null && FirebaseAuth.instance.currentUser?.uid == owner);
  Future<void> submit(PhoneAuthCredential credential, int g) async {
    if (finishing || !valid(g)) return;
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
      if (mounted) Navigator.of(context).pop();
    } catch (_) {
      if (valid(g))
        setState(
          () => message = 'Verification failed. Check the code or sign in again before linking.',
        );
    } finally {
      if (valid(g))
        setState(() {
          finishing = false;
          busy = false;
        });
    }
  }

  Future<void> send() async {
    final n = phone.text.trim();
    if (!validInternationalPhone(n)) {
      setState(
        () => message = 'Include your country code, for example +91 followed by your number.',
      );
      return;
    }
    final g = ++generation;
    setState(() {
      busy = true;
      message = 'Requesting a verification SMS…';
      verification = null;
      code.clear();
    });
    try {
      await FirebaseAuth.instance.verifyPhoneNumber(
        phoneNumber: n,
        timeout: const Duration(seconds: 60),
        verificationCompleted: (c) => submit(c, g),
        verificationFailed: (_) {
          if (valid(g))
            setState(() {
              busy = false;
              message = 'SMS verification unavailable. Try again later or use email sign-in.';
            });
        },
        codeSent: (id, _) {
          if (valid(g))
            setState(() {
              verification = id;
              busy = false;
              message = 'Enter the SMS code sent to this number.';
            });
        },
        codeAutoRetrievalTimeout: (id) {
          if (valid(g) && !finishing)
            setState(() {
              verification = id;
              busy = false;
              message = 'Enter the SMS code manually or request another.';
            });
        },
      );
    } catch (_) {
      if (valid(g))
        setState(() {
          busy = false;
          message = 'Unable to request SMS verification.';
        });
    }
  }

  @override
  Widget build(BuildContext c) => Scaffold(
    appBar: AppBar(
      title: Text(widget.link ? 'Link verified phone' : 'Phone sign-in'),
    ),
    body: ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Text(
          widget.link ? 'Link your number to this account for future sign-in.' : 'Use a number linked to your account. A new number creates a separate phone-only account. Blood coordination also requires a verified email.',
        ),
        const Text(
          'Requesting a code shares your number with Firebase for authentication. SMS charges may apply.',
        ),
        const SizedBox(height: 16),
        TextField(
          controller: phone,
          enabled: !busy && verification == null,
          keyboardType: TextInputType.phone,
          decoration: const InputDecoration(
            labelText: 'Phone number with country code',
          ),
        ),
        if (verification == null)
          FilledButton(
            onPressed: busy ? null : send,
            child: const Text('Send SMS code'),
          )
        else ...[
          const SizedBox(height: 16),
          TextField(
            controller: code,
            enabled: !busy,
            maxLength: 6,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            autofillHints: const [AutofillHints.oneTimeCode],
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(labelText: 'Six-digit code'),
          ),
          FilledButton(
            onPressed: busy
                ? null
                : () {
                    if (code.text.length != 6) {
                      setState(() => message = 'Enter the six-digit code.');
                      return;
                    }
                    submit(
                      PhoneAuthProvider.credential(
                        verificationId: verification!,
                        smsCode: code.text,
                      ),
                      generation,
                    );
                  },
            child: const Text('Verify code'),
          ),
          TextButton(
            onPressed: busy
                ? null
                : () {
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
        if (message.isNotEmpty)
          Semantics(liveRegion: true, child: Text(message)),
      ],
    ),
  );
}
