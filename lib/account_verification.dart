import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';

class AccountVerification extends StatefulWidget {
  const AccountVerification({super.key});
  @override State<AccountVerification> createState() => _AccountVerificationState();
}
class _AccountVerificationState extends State<AccountVerification> {
  bool busy = false;
  bool tokenRefreshNeeded = false;
  String message = '';
  Future<void> run(bool send) async {
    if (busy) return;
    final auth = FirebaseAuth.instance;
    final user = auth.currentUser;
    if (user == null || user.email == null) return;
    setState(() { busy = true; message = ''; });
    try {
      if (send) {
        if (!user.emailVerified) await user.sendEmailVerification();
        if (mounted && auth.currentUser?.uid == user.uid) {
          setState(() => message = user.emailVerified
            ? 'Email already verified.' : 'Verification email requested. Check your inbox.');
        }
      } else {
        await user.reload();
        final refreshed = auth.currentUser;
        if (!mounted || refreshed == null || refreshed.uid != user.uid) return;
        if (refreshed.emailVerified) {
          final token = await refreshed.getIdTokenResult(true);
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
    if (user == null || user.email == null) return const SizedBox.shrink();
    return Card(child: Padding(padding: const EdgeInsets.all(16), child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(user.emailVerified ? 'Email verified' : 'Email not verified'),
        Text(user.email!),
        if (!user.emailVerified)
          OutlinedButton(onPressed: busy ? null : () => run(true),
            child: const Text('Send verification email')),
        TextButton(onPressed: busy ? null : () => run(false),
          child: const Text('Refresh verification status')),
        if (tokenRefreshNeeded) const Text('Service access may be out of date. Refresh again when connected.'),
        if (busy) const LinearProgressIndicator(),
        if (message.isNotEmpty) Text(message),
      ],
    )));
  }
}
