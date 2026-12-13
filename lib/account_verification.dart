import 'dart:async';
import 'package:flutter/material.dart';
import 'care_backend_safety.dart';
import 'package:firebase_auth/firebase_auth.dart';

class AccountVerification extends StatefulWidget {
  const AccountVerification({super.key,this.showEmail=true});
  final bool showEmail;
  @override State<AccountVerification> createState() => _AccountVerificationState();
}
class _AccountVerificationState extends State<AccountVerification> {
  bool busy = false;
  bool tokenRefreshNeeded = false;
  String message = '';
  late final String? owner = FirebaseAuth.instance.currentUser?.uid;
  StreamSubscription<User?>? subscription;
  @override void initState() {
    super.initState();
    final account = owner;
    subscription = FirebaseAuth.instance.userChanges().listen((u) {
      if (mounted && u?.uid == account) setState(() {});
    }, onError: (Object _) {
      if (mounted) setState(() => tokenRefreshNeeded = true);
    });
  }
  @override void dispose() { unawaited(subscription?.cancel()); super.dispose(); }
  Future<void> run(bool send) async {
    if (busy) return;
    final auth = FirebaseAuth.instance;
    final user = auth.currentUser;
    if (user == null || user.uid != owner || user.email == null) return;
    setState(() { busy = true; message = ''; });
    try {
      if (send) {
        if (!user.emailVerified) await awaitCareWrite(user.sendEmailVerification, onSlow: () {
          if (mounted && auth.currentUser?.uid == user.uid) setState(() => message = 'Waiting for email request confirmation. Do not resend yet.');
        });
        if (mounted && auth.currentUser?.uid == user.uid) {
          setState(() => message = user.emailVerified
            ? 'Email already verified.' : 'Verification email requested. Check your inbox.');
        }
      } else {
        await user.reload().timeout(const Duration(seconds:20));
        final refreshed = auth.currentUser;
        if (!mounted || refreshed == null || refreshed.uid != user.uid) return;
        if (refreshed.emailVerified) {
          final token = await refreshed.getIdTokenResult(true).timeout(const Duration(seconds:20));
          if (!mounted || auth.currentUser?.uid != user.uid) return;
          if (token.claims?['email_verified'] != true) {
            setState(() {
              tokenRefreshNeeded = true;
              message = 'Email verified, but service access is not refreshed. Retry verification status.';
            });
            return;
          }
        }
        if (mounted && auth.currentUser?.uid == user.uid) {
          setState(() {
            tokenRefreshNeeded = false;
            message = auth.currentUser!.emailVerified
              ? 'Email verified. Service access refreshed.' : 'Email verification is still pending.';
          });
        }
      }
    } on FirebaseAuthException catch (error) {
      if (mounted && auth.currentUser?.uid == user.uid) setState(() {
        if (!send) tokenRefreshNeeded = true;
        message = error.code == 'too-many-requests'
          ? 'Too many requests. Try again later.' : 'Verification unavailable. Try again.';
      });
    } catch (_) {
      if (mounted && auth.currentUser?.uid == user.uid) setState(() {
        if (!send) tokenRefreshNeeded = true;
        message = 'Verification unavailable. Try again.';
      });
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }
  @override Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null || user.uid != owner || user.email == null) return const SizedBox.shrink();
    return Card(child: Padding(padding: const EdgeInsets.all(16), child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children:[Icon(user.emailVerified ? Icons.verified_outlined : Icons.info_outline,
          color:Theme.of(context).colorScheme.primary),const SizedBox(width:8),
          Expanded(child:Text(user.emailVerified ? 'Email verified' : 'Email not verified',style:Theme.of(context).textTheme.titleSmall))]),
        if(widget.showEmail) Text(user.email!),
        if (!user.emailVerified)
          OutlinedButton(onPressed: busy ? null : () => run(true),
            child: const Text('Send verification email')),
        TextButton(onPressed: busy ? null : () => run(false),
          child: const Text('Refresh verification status')),
        if (tokenRefreshNeeded) const Text('Service access may be out of date. Refresh again when connected.'),
        if (busy) const LinearProgressIndicator(),
        if (message.isNotEmpty) Semantics(liveRegion:true,child:Text(message)),
      ],
    )));
  }
}
