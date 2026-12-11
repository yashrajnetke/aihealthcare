import 'dart:async';
import 'package:flutter/material.dart';
import 'action_feedback.dart';
import 'push_settings.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'backend.dart';
import 'phone_access.dart';
import 'emergency_assistance.dart';

// Public emergency navigation never depends on authentication or Firebase.
Widget emergencyEntry(BuildContext context) => IconButton(
  key: const ValueKey('public-emergency-entry'),
  tooltip: 'Emergency assistance (India 112)',
  icon: const Icon(Icons.emergency_outlined),
  color: Theme.of(context).colorScheme.error,
  onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(
    builder: (_) => const EmergencyAssistance(),
  )),
);

Widget authStatusScreen(BuildContext context, Widget content) => Scaffold(
  appBar: AppBar(title: const Text('AI Health Care'), actions: [emergencyEntry(context)]),
  body: SafeArea(child: Center(child: SingleChildScrollView(
    padding: const EdgeInsets.all(24),
    child: Column(mainAxisSize: MainAxisSize.min, children: [
      content,
      const SizedBox(height: 24),
      const Text('For a life-threatening emergency in India, call 112.', textAlign: TextAlign.center),
      const SizedBox(height: 8),
      OutlinedButton.icon(
        onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const EmergencyAssistance())),
        icon: const Icon(Icons.phone_outlined), label: const Text('Emergency assistance'),
      ),
    ]),
  ))),
);

class AuthGate extends StatefulWidget {
  const AuthGate({super.key, required this.child, this.initializeBackend});
  final Widget child;
  final Future<void> Function()? initializeBackend;
  @override State<AuthGate> createState() => _AuthGateState();
}
class _AuthGateState extends State<AuthGate> {
  Future<void> initialize() => (widget.initializeBackend ?? HealthBackend.initialize)();
  late Future<void> initialization = initialize();
  late final Stream<User?> authSession = HealthBackend().session;
  @override Widget build(BuildContext context) => FutureBuilder<void>(
    future: initialization,
    builder: (context, snapshot) {
      if (snapshot.hasError) return authStatusScreen(context, Column(
        mainAxisSize: MainAxisSize.min, children: [
          const Text('Unable to connect to Firebase. Check configuration and connection.', textAlign: TextAlign.center),
          FilledButton(onPressed: () => setState(() { initialization = initialize(); }), child: const Text('Retry')),
        ]));
      if (snapshot.connectionState != ConnectionState.done) return authStatusScreen(context, const CircularProgressIndicator(semanticsLabel: 'Connecting'));
      return StreamBuilder<User?>(stream: authSession, builder: (context, session) {
        if (session.hasError) return authStatusScreen(context, const Text('Authentication unavailable'));
        if (session.connectionState == ConnectionState.waiting) return authStatusScreen(context, const CircularProgressIndicator(semanticsLabel: 'Checking session'));
        final uid = session.data?.uid;
        if (uid == null) return const LoginScreen();
        return SignedInNavigation(key: ValueKey(uid), child: widget.child);
      });
    });
}
// Every signed-in route and its state belong to exactly one Firebase session.
class SignedInNavigation extends StatefulWidget {
  const SignedInNavigation({super.key, required this.child});
  final Widget child;

  @override
  State<SignedInNavigation> createState() => _SignedInNavigationState();
}

class _SignedInNavigationState extends State<SignedInNavigation> {
  final navigator = GlobalKey<NavigatorState>();
  @override void initState(){super.initState();final uid=Firebase.apps.isEmpty?null:FirebaseAuth.instance.currentUser?.uid;if(uid!=null)unawaited(PushPreferences.restore(uid).catchError((Object _){}));}

  @override
  Widget build(BuildContext context) => NavigatorPopHandler<Object?>(
    onPopWithResult: (result) => navigator.currentState?.pop(result),
    child: Navigator(
      key: navigator,
      onGenerateRoute: (_) => MaterialPageRoute<void>(builder: (_) => widget.child),
    ),
  );
}

// Keep account-existence and credential errors indistinguishable in the UI.
String authFailureMessage(String code) => switch (code) {
  'network-request-failed' => 'Check your internet connection.',
  'operation-not-allowed' => 'Email/password authentication is not enabled.',
  'invalid-api-key' => 'Firebase API key is invalid.',
  'app-not-authorized' => 'This Android build is not authorized by Firebase.',
  'weak-password' => 'Choose a stronger password (at least six characters).',
  'email-already-in-use' => 'Account creation failed. Try signing in or resetting your password.',
  'user-not-found' || 'wrong-password' || 'invalid-login-credentials' ||
  'invalid-credential' || 'user-disabled' => 'Check your email and password.',
  'too-many-requests' => 'Too many attempts. Try again later.',
  _ => 'Firebase rejected the request.',
};

enum _AuthPage { login, register, reset }

Future<bool> _googleLogin() => HealthBackend().loginWithGoogle();

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key, this.googleLogin = _googleLogin});
  final Future<bool> Function() googleLogin;
  @override State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final email = TextEditingController();
  final password = TextEditingController();
  final confirmation = TextEditingController();
  _AuthPage page = _AuthPage.login;
  bool busy = false, showPassword = false;
  String message = '';
  bool success = false;

  @override void dispose() {
    email.dispose(); password.dispose(); confirmation.dispose(); super.dispose();
  }

  void changePage(_AuthPage next) {
    if (busy) return;
    FocusScope.of(context).unfocus();
    password.clear();
    confirmation.clear();
    setState(() {
      page = next; message = ''; success = false; showPassword = false;
    });
  }

  Future<void> submit() async {
    if (busy) return;
    final action = page;
    final address = email.text.trim();
    final secret = password.text;
    String? validation;
    if (!RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]+$').hasMatch(address) ||
        (action != _AuthPage.reset && secret.isEmpty)) {
      validation = 'Enter a valid email and password if required.';
    } else if (action == _AuthPage.register && secret.length < 6) {
      validation = 'Choose a password of at least six characters.';
    } else if (action == _AuthPage.register && secret != confirmation.text) {
      validation = 'Passwords do not match.';
    }
    if (validation != null) {
      setState(() { message = validation!; success = false; });
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() { busy = true; message = ''; success = false; });
    const resetMessage = 'If the account exists, check your email for reset instructions.';
    try {
      final backend = HealthBackend();
      switch (action) {
        case _AuthPage.reset:
          await backend.reset(address);
          if (mounted) setState(() { message = resetMessage; success = true; });
          break;
        case _AuthPage.register:
          await backend.register(address, secret);
          break;
        case _AuthPage.login:
          await backend.login(address, secret);
          break;
      }
    } on FirebaseAuthException catch (e) {
      if (!mounted) return;
      if (action == _AuthPage.reset && e.code == 'user-not-found') {
        setState(() { message = resetMessage; success = true; });
      } else {
        setState(() => message = authFailureMessage(e.code));
      }
    } catch (_) {
      if (mounted) setState(() => message = 'Service unavailable. Please try again.');
    } finally {
      if (mounted) { setState(() => busy = false); showActionFeedback(context, message); }
    }
  }

  Future<void> submitGoogle() async {
    if (busy) return;
    FocusScope.of(context).unfocus();
    setState(() { busy = true; message = ''; success = false; });
    try {
      final signedIn = await widget.googleLogin();
      // Only AuthGate's real Firebase session can open the signed-in dashboard.
      if (mounted && !signedIn) {
        setState(() => message = 'Google sign-in did not complete. Retry; if it fails again, check your Google account and registered APK signing certificate.');
      }
    } on GoogleSignInException catch (error) {
      if (mounted) setState(() => message =
        error.code == GoogleSignInExceptionCode.canceled
          ? 'Google sign-in did not complete. Retry; if it fails again, check your Google account and registered APK signing certificate.'
          : 'Google sign-in unavailable. Check the device account, connection and Android OAuth configuration.');
    } on FirebaseAuthException catch (error) {
      if (mounted) setState(() => message = switch (error.code) {
        'operation-not-allowed' => 'Google sign-in is not enabled in Firebase.',
        'account-exists-with-different-credential' || 'credential-already-in-use' =>
          'Use your existing sign-in method. Contact support if you need to link accounts.',
        'missing-google-id-token' => 'Google did not return an identity token. Check OAuth configuration.',
        'invalid-credential' => 'Google credentials were rejected by Firebase. Check OAuth configuration.',
        _ => authFailureMessage(error.code),
      });
    } catch (_) {
      if (mounted) setState(() => message = 'Google sign-in failed. Please try again.');
    } finally {
      if (mounted) { setState(() => busy = false); showActionFeedback(context, message); }
    }
  }

  @override Widget build(BuildContext context) {
    final reset = page == _AuthPage.reset;
    final register = page == _AuthPage.register;
    final login = page == _AuthPage.login;
    return PopScope(
      canPop: login,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && !login && !busy) changePage(_AuthPage.login);
      },
      child: Scaffold(
        appBar: AppBar(
          title: const Text('AI Health Care'),
          actions: [emergencyEntry(context)],
          leading: login ? null : IconButton(
            tooltip: 'Back to sign in',
            onPressed: busy ? null : () => changePage(_AuthPage.login),
            icon: const Icon(Icons.arrow_back)),
        ),
        body: SafeArea(child: AutofillGroup(child: ListView(
          padding: const EdgeInsets.all(24),
          children: [
            const Icon(Icons.favorite, size: 72, color: Colors.pink),
            const SizedBox(height: 16),
            Text(reset ? 'Reset password' : register ? 'Create your account' : 'Welcome',
              style: Theme.of(context).textTheme.headlineMedium),
            const SizedBox(height: 20),
            if (reset) const Padding(
              padding: EdgeInsets.only(bottom: 16),
              child: Text('Enter your registered email address to request a reset link.')),
            TextField(controller: email, enabled: !busy,
              keyboardType: TextInputType.emailAddress, autocorrect: false,
              textInputAction: reset ? TextInputAction.done : TextInputAction.next,
              onSubmitted: reset ? (_) => submit() : null,
              autofillHints: const [AutofillHints.email],
              decoration: const InputDecoration(labelText: 'Email')),
            if (!reset) ...[
              const SizedBox(height: 16),
              TextField(controller: password, enabled: !busy,
                obscureText: !showPassword, autocorrect: false, enableSuggestions: false,
                textInputAction: register ? TextInputAction.next : TextInputAction.done,
                onSubmitted: register ? null : (_) => submit(),
                autofillHints: [register ? AutofillHints.newPassword : AutofillHints.password],
                decoration: InputDecoration(labelText: 'Password', suffixIcon: IconButton(
                  tooltip: showPassword ? 'Hide password' : 'Show password',
                  onPressed: busy ? null : () => setState(() => showPassword = !showPassword),
                  icon: Icon(showPassword ? Icons.visibility_off : Icons.visibility)))),
            ],
            if (register) ...[
              const SizedBox(height: 16),
              // Keep the visible heading separate from the editable semantics node.
              // Android UIAutomator does not reliably expose Flutter text field hints.
              Semantics(container: true, child: const Text('Confirm password')),
              const SizedBox(height: 6),
              TextField(key: const ValueKey('registration-confirmation'), controller: confirmation,
                enabled: !busy, obscureText: !showPassword,
                autocorrect: false, enableSuggestions: false,
                textInputAction: TextInputAction.done, onSubmitted: (_) => submit(),
                decoration: const InputDecoration(hintText: 'Re-enter password')),
            ],
            const SizedBox(height: 20),
            FilledButton(onPressed: busy ? null : submit,
              child: Text(reset ? 'Send reset link' : register ? 'Register' : 'Sign in')),
            if (login) ...[
              OutlinedButton(onPressed: busy ? null : () => changePage(_AuthPage.register),
                child: const Text('Create account')),
              TextButton(onPressed: busy ? null : () => changePage(_AuthPage.reset),
                child: const Text('Forgot password?')),
            ] else
              TextButton(onPressed: busy ? null : () => changePage(_AuthPage.login),
                child: const Text('Return to sign in')),
            if (busy) const LinearProgressIndicator(semanticsLabel: 'Contacting Firebase'),
            if (message.isNotEmpty) Semantics(liveRegion: true,
              child: Text(message, style: TextStyle(color: success
                ? Theme.of(context).colorScheme.onSurface
                : Theme.of(context).colorScheme.error))),
            if (!reset) ...[
              const SizedBox(height: 12),
              OutlinedButton(
                onPressed: busy ? null : submitGoogle,
                child: const Text('Continue with Google'),
              ),
              TextButton(onPressed:busy?null:()=>Navigator.of(context).push(MaterialPageRoute<void>(builder:(_)=>const PhoneAccess())),child:const Text('Continue with phone')),
            ],
          ],
        ))),
      ),
    );
  }
}
