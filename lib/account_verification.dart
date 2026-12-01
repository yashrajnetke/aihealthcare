import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';

class AccountVerification extends StatefulWidget {
  const AccountVerification({super.key});
  @override State<AccountVerification> createState() => _AccountVerificationState();
}
class _AccountVerificationState extends State<AccountVerification> {
  bool busy = false;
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
        if (refreshed.emailVerified) await refreshed.getIdToken(true);
        if (mounted && auth.currentUser?.uid == user.uid) {
          setState(() => message = auth.currentUser!.emailVerified
            ? 'Email verified.' : 'Email verification is still pending.');
        }
      }
    } on FirebaseAuthException catch (error) {
      if (mounted) setState(() => message = error.code == 'too-many-requests'
        ? 'Too many requests. Try again later.' : 'Verification unavailable. Try again.');
    } catch (_) {
      if (mounted) setState(() => message = 'Verification unavailable. Try again.');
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
        if (!user.emailVerified) ...[
          OutlinedButton(onPressed: busy ? null : () => run(true),
            child: const Text('Send verification email')),
          TextButton(onPressed: busy ? null : () => run(false),
            child: const Text('Refresh verification status')),
        ],
        if (busy) const LinearProgressIndicator(),
        if (message.isNotEmpty) Text(message),
      ],
    )));
  }
}
