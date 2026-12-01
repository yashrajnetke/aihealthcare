import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'backend.dart';

class AuthGate extends StatefulWidget {
  const AuthGate({super.key, required this.child});
  final Widget child;
  @override State<AuthGate> createState() => _AuthGateState();
}
class _AuthGateState extends State<AuthGate> {
  late Future<void> initialization = HealthBackend.initialize();
  late final Stream<User?> authSession = HealthBackend().session;
  @override Widget build(BuildContext context) => FutureBuilder<void>(
    future: initialization,
    builder: (context, snapshot) {
      if (snapshot.hasError) return Scaffold(body: Center(child: Column(
        mainAxisSize: MainAxisSize.min, children: [
          const Text('Unable to connect to Firebase. Check configuration and connection.'),
          FilledButton(onPressed: () => setState(() { initialization = HealthBackend.initialize(); }), child: const Text('Retry')),
        ])));
      if (snapshot.connectionState != ConnectionState.done) return const Scaffold(body: Center(child: CircularProgressIndicator()));
      return StreamBuilder<User?>(stream: authSession, builder: (context, session) {
        if (session.hasError) return const Scaffold(body: Center(child: Text('Authentication unavailable')));
        if (session.connectionState == ConnectionState.waiting) return const Scaffold(body: Center(child: CircularProgressIndicator()));
        return session.data == null ? const LoginScreen() : widget.child;
      });
    });
}
class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});
  @override State<LoginScreen> createState() => _LoginScreenState();
}
class _LoginScreenState extends State<LoginScreen> {
  final email = TextEditingController();
  final password = TextEditingController();
  bool busy = false;
  bool showPassword = false;
  String message = '';
  @override void dispose() { email.dispose(); password.dispose(); super.dispose(); }
  Future<void> submit(String action) async {
    if (busy) return;
    if (!RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+ {
      setState(() => message = 'Enter a valid email and password if required.'); return;
    }
    if (action == 'register' && password.text.length < 6) {
      setState(() => message = 'Choose a password of at least six characters.'); return;
    }
    FocusScope.of(context).unfocus();
    setState(() { busy = true; message = ''; });
    try {
      final backend = HealthBackend();
      if (action == 'reset') {
        await backend.reset(email.text);
        if (mounted) setState(() => message = 'If the account exists, check your email for reset instructions.');
      } else if (action == 'register') {
        await backend.register(email.text, password.text);
      } else {
        await backend.login(email.text, password.text);
      }
    } on FirebaseAuthException catch (e) {
      final detail = switch (e.code) {
        'network-request-failed' => 'Check your internet connection.',
        'operation-not-allowed' => 'Email/password authentication is not enabled.',
        'invalid-api-key' => 'Firebase API key is invalid.',
        'app-not-authorized' => 'This Android build is not authorized by Firebase.',
        'weak-password' => 'Choose a stronger password (at least six characters).',
        'email-already-in-use' => 'Account creation failed. Try signing in or resetting your password.',
        'invalid-credential' => 'Check your email and password.',
        'too-many-requests' => 'Too many attempts. Try again later.',
        _ => 'Firebase rejected the request.',
      };
      if (mounted) setState(() => message = '$detail (${e.code})');
    } catch (_) {
      if (mounted) setState(() => message = 'Service unavailable. Please try again.');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }
  @override Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('AI Health Care')),
    body: ListView(padding: const EdgeInsets.all(24), children: [
      const Icon(Icons.favorite, size: 72, color: Colors.pink),
      const Text('Welcome', style: TextStyle(fontSize: 28)),
      TextField(controller: email, enabled: !busy, keyboardType: TextInputType.emailAddress, autocorrect: false, autofillHints: const [AutofillHints.email], decoration: const InputDecoration(labelText: 'Email')),
      TextField(controller: password, enabled: !busy, obscureText: !showPassword, autocorrect: false, enableSuggestions: false, decoration: InputDecoration(labelText: 'Password', suffixIcon: IconButton(tooltip: showPassword ? 'Hide password' : 'Show password', onPressed: () => setState(() => showPassword = !showPassword), icon: Icon(showPassword ? Icons.visibility_off : Icons.visibility)))),
      const SizedBox(height: 20),
      FilledButton(onPressed: busy ? null : () => submit('login'), child: const Text('Sign in')),
      OutlinedButton(onPressed: busy ? null : () => submit('register'), child: const Text('Create account')),
      TextButton(onPressed: busy ? null : () => submit('reset'), child: const Text('Forgot password?')),
      if (busy) const LinearProgressIndicator(),
      Text(message, style: TextStyle(color: Theme.of(context).colorScheme.error)),
    ]));
}
).hasMatch(email.text.trim()) || (action != 'reset' && password.text.isEmpty)) {
      setState(() => message = 'Enter a valid email and password if required.'); return;
    }
    setState(() { busy = true; message = ''; });
    try {
      final backend = HealthBackend();
      if (action == 'reset') {
        await backend.reset(email.text);
        if (mounted) setState(() => message = 'If the account exists, check your email for reset instructions.');
      } else if (action == 'register') {
        await backend.register(email.text, password.text);
      } else {
        await backend.login(email.text, password.text);
      }
    } on FirebaseAuthException catch (e) {
      final detail = switch (e.code) {
        'network-request-failed' => 'Check your internet connection.',
        'operation-not-allowed' => 'Email/password authentication is not enabled.',
        'invalid-api-key' => 'Firebase API key is invalid.',
        'app-not-authorized' => 'This Android build is not authorized by Firebase.',
        'weak-password' => 'Choose a stronger password (at least six characters).',
        'email-already-in-use' => 'Account creation failed. Try signing in or resetting your password.',
        'invalid-credential' => 'Check your email and password.',
        'too-many-requests' => 'Too many attempts. Try again later.',
        _ => 'Firebase rejected the request.',
      };
      if (mounted) setState(() => message = '$detail (${e.code})');
    } catch (_) {
      if (mounted) setState(() => message = 'Service unavailable. Please try again.');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }
  @override Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('AI Health Care')),
    body: ListView(padding: const EdgeInsets.all(24), children: [
      const Icon(Icons.favorite, size: 72, color: Colors.pink),
      const Text('Welcome', style: TextStyle(fontSize: 28)),
      TextField(controller: email, keyboardType: TextInputType.emailAddress, decoration: const InputDecoration(labelText: 'Email')),
      TextField(controller: password, obscureText: true, decoration: const InputDecoration(labelText: 'Password')),
      const SizedBox(height: 20),
      FilledButton(onPressed: busy ? null : () => submit('login'), child: const Text('Sign in')),
      OutlinedButton(onPressed: busy ? null : () => submit('register'), child: const Text('Create account')),
      TextButton(onPressed: busy ? null : () => submit('reset'), child: const Text('Forgot password?')),
      if (busy) const LinearProgressIndicator(),
      Text(message, style: TextStyle(color: Theme.of(context).colorScheme.error)),
    ]));
}
