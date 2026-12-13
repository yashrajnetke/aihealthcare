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
import 'aihc_brand.dart';
import 'auth_theme.dart';
import 'dashboard_motion_icon.dart';

// Public emergency navigation never depends on authentication or Firebase.
Widget emergencyEntry(BuildContext context) => IconButton(
  key: const ValueKey('public-emergency-entry'),
  tooltip: 'Emergency assistance (India 112)',
  icon: const DashboardMotionIcon(Icons.emergency_outlined),
  color: Theme.of(context).colorScheme.error,
  onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(
    builder: (_) => const EmergencyAssistance(),
  )),
);

Widget authStatusScreen(BuildContext context, Widget content) => Theme(data: authTheme(Theme.of(context)), child: Scaffold(
  appBar: AppBar(title: const Text('AI Health Care'), actions: [emergencyEntry(context)]),
  body: SafeArea(child: Center(child: SingleChildScrollView(
    padding: const EdgeInsets.all(24),
    child: Column(mainAxisSize: MainAxisSize.min, children: [
      const AnimatedAihcLogo(size: 92),
      const SizedBox(height: 24),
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
));

class AuthGate extends StatefulWidget {
  const AuthGate({super.key, required this.child, this.initializeBackend, this.sessionStream});
  final Widget child;
  final Future<void> Function()? initializeBackend;
  /// Optional injection for isolated session failure/retry tests.
  final Stream<User?> Function()? sessionStream;
  @override State<AuthGate> createState() => _AuthGateState();
}
class _AuthGateState extends State<AuthGate> {
  Future<Stream<User?>> initialize() async {
    // Both synchronous and asynchronous startup errors reach the retry UI.
    await (widget.initializeBackend ?? HealthBackend.initialize)();
    return (widget.sessionStream ?? () => HealthBackend().session)();
  }
  late Future<Stream<User?>> initialization = initialize();

  void retry() => setState(() { initialization = initialize(); });

  Widget unavailable(BuildContext context, String message) =>
    authStatusScreen(context, Column(mainAxisSize: MainAxisSize.min, children: [
      Text(message, textAlign: TextAlign.center),
      const SizedBox(height: 12),
      FilledButton(onPressed: retry, child: const Text('Retry')),
    ]));

  @override Widget build(BuildContext context) => FutureBuilder<Stream<User?>>(
    future: initialization,
    builder: (context, snapshot) {
      if (snapshot.connectionState != ConnectionState.done) {
        return authStatusScreen(context, const CircularProgressIndicator(semanticsLabel: 'Connecting'));
      }
      if (snapshot.hasError || !snapshot.hasData) {
        return unavailable(context, 'Unable to connect to Firebase. Check configuration and connection.');
      }
      return StreamBuilder<User?>(key: ObjectKey(snapshot.data), stream: snapshot.data,
        builder: (context, session) {
          if (session.hasError ||
              session.connectionState == ConnectionState.done) {
            return unavailable(context, 'Authentication unavailable. Check your connection and retry.');
          }
          if (session.connectionState == ConnectionState.waiting ||
              session.connectionState == ConnectionState.none) {
            return authStatusScreen(context, const CircularProgressIndicator(semanticsLabel: 'Checking session'));
          }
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
  'invalid-email' => 'Enter a valid email address.',
  'staging-email-password-only' => 'Google sign-in is unavailable in this staging build. Use email sign-in.',
  'missing-firebase-user' => 'Sign-in could not establish a session. Please retry.',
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
    final theme = authTheme(Theme.of(context));
    final c = theme.colorScheme;
    final t = theme.textTheme;
    Widget heading(String label) => Text(label, style: t.labelLarge?.copyWith(
      color: c.onSurface, fontWeight: FontWeight.w600));
    return Theme(data: theme, child: PopScope(
      canPop: login && !busy,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && !login && !busy) changePage(_AuthPage.login);
      },
      child: Scaffold(
        backgroundColor: c.surfaceContainerLowest,
        appBar: AppBar(
          backgroundColor: c.surfaceContainerLowest,
          foregroundColor: c.onSurface,
          title: login ? null : const Text('AI Health Care'),
          actions: [emergencyEntry(context)],
          leading: login ? null : IconButton(
            tooltip: 'Back to sign in',
            onPressed: busy ? null : () => changePage(_AuthPage.login),
            icon: const DashboardMotionIcon(Icons.arrow_back)),
        ),
        body: SafeArea(child: LayoutBuilder(builder: (context, limits) {
          final compact = limits.maxHeight < 540;
          return AutofillGroup(child: SingleChildScrollView(
            key: ValueKey(page),
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            padding: const EdgeInsets.fromLTRB(24, 4, 24, 24),
            child: Center(child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                Center(child: DecoratedBox(
                  decoration: BoxDecoration(color: c.primaryContainer, shape: BoxShape.circle),
                  child: Padding(padding: const EdgeInsets.all(8),
                    child: login ? LoginAihcLogo(size: compact ? 54 : 76)
                      : AnimatedAihcLogo(size: compact ? 54 : 76)),
                )),
                const SizedBox(height: 10),
                if (login) ...[
                  Text('AI Health Care', textAlign: TextAlign.center,
                    style: t.titleLarge?.copyWith(fontWeight: FontWeight.w700)),
                  const SizedBox(height: 4),
                  Text('Your health. Our priority.', textAlign: TextAlign.center,
                    style: t.bodyMedium?.copyWith(color: c.onSurfaceVariant)),
                  const SizedBox(height: 18),
                ] else const SizedBox(height: 8),
                Text(reset ? 'Reset password' : register ? 'Create your account' : 'Welcome back',
                  style: t.headlineSmall?.copyWith(fontSize: 28, fontWeight: FontWeight.w700)),
                const SizedBox(height: 5),
                Text(reset ? 'Enter your registered email address to request a reset link.'
                  : register ? 'Create an account to access your healthcare services.'
                  : 'Sign in to access your healthcare services.',
                  style: t.bodyMedium?.copyWith(color: c.onSurfaceVariant)),
                const SizedBox(height: 18),
                heading('Email address'),
                const SizedBox(height: 6),
                TextField(controller: email, enabled: !busy,
                  style: t.bodyMedium?.copyWith(fontSize: 16),
                  keyboardType: TextInputType.emailAddress, autocorrect: false,
                  textInputAction: reset ? TextInputAction.done : TextInputAction.next,
                  onSubmitted: reset ? (_) => submit() : null,
                  autofillHints: const [AutofillHints.email],
                  decoration: const InputDecoration(hintText: 'Enter your email',
                    prefixIcon: DashboardMotionIcon(Icons.email_outlined))),
                if (!reset) ...[
                  const SizedBox(height: 14),
                  heading('Password'),
                  const SizedBox(height: 6),
                  TextField(controller: password, enabled: !busy,
                    style: t.bodyMedium?.copyWith(fontSize: 16),
                    obscureText: !showPassword, autocorrect: false, enableSuggestions: false,
                    textInputAction: register ? TextInputAction.next : TextInputAction.done,
                    onSubmitted: register ? null : (_) => submit(),
                    autofillHints: [register ? AutofillHints.newPassword : AutofillHints.password],
                    decoration: InputDecoration(hintText: 'Enter your password',
                      prefixIcon: const DashboardMotionIcon(Icons.lock_outline),
                      suffixIcon: IconButton(
                        tooltip: showPassword ? 'Hide password' : 'Show password',
                        onPressed: busy ? null : () => setState(() => showPassword = !showPassword),
                        icon: DashboardMotionIcon(showPassword ? Icons.visibility_off : Icons.visibility)))),
                ],
                if (register) ...[
                  const SizedBox(height: 14),
                  Semantics(container: true, child: heading('Confirm password')),
                  const SizedBox(height: 6),
                  TextField(key: const ValueKey('registration-confirmation'), controller: confirmation,
                    style: t.bodyMedium?.copyWith(fontSize: 16),
                    enabled: !busy, obscureText: !showPassword,
                    autocorrect: false, enableSuggestions: false,
                    textInputAction: TextInputAction.done, onSubmitted: (_) => submit(),
                    decoration: const InputDecoration(hintText: 'Re-enter password',
                      prefixIcon: DashboardMotionIcon(Icons.lock_outline))),
                ],
                if (login)
                  Align(alignment: Alignment.centerRight, child: TextButton(
                    onPressed: busy ? null : () => changePage(_AuthPage.reset),
                    child: const Text('Forgot password?')))
                else const SizedBox(height: 18),
                if (message.isNotEmpty) ...[
                  Semantics(liveRegion: true, child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: success ? c.secondaryContainer : c.errorContainer,
                      borderRadius: BorderRadius.circular(12)),
                    child: Padding(padding: const EdgeInsets.all(12),
                      child: Text(message, style: t.bodyMedium?.copyWith(color: success
                        ? c.onSecondaryContainer : c.onErrorContainer))))),
                  const SizedBox(height: 12),
                ],
                FilledButton(onPressed: busy ? null : submit,
                  child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                    Flexible(child: Text(reset ? 'Send reset link' : register ? 'Register' : 'Sign in')),
                    const SizedBox(width: 10),
                    const DashboardMotionIcon(Icons.arrow_forward, size: 18),
                  ])),
                if (busy) ...[
                  const SizedBox(height: 10),
                  const LinearProgressIndicator(semanticsLabel: 'Contacting Firebase'),
                ],
                if (!reset) ...[
                  const SizedBox(height: 16),
                  Row(children: [
                    Expanded(child: Divider(color: c.outlineVariant)),
                    Flexible(flex: 3, child: Padding(padding: const EdgeInsets.symmetric(horizontal: 8),
                      child: Text('Or continue with', textAlign: TextAlign.center,
                        style: t.bodySmall?.copyWith(color: c.onSurfaceVariant)))),
                    Expanded(child: Divider(color: c.outlineVariant)),
                  ]),
                  const SizedBox(height: 10),
                  OutlinedButton(
                    onPressed: busy ? null : submitGoogle,
                    child: const Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                      AuthGoogleMark(),
                      SizedBox(width: 10),
                      Flexible(child: Text('Continue with Google', textAlign: TextAlign.center)),
                    ]),
                  ),
                  const SizedBox(height: 8),
                  OutlinedButton(
                    onPressed:busy?null:()=>Navigator.of(context).push(MaterialPageRoute<void>(builder:(_)=>const PhoneAccess())),
                    child: const Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                      DashboardMotionIcon(Icons.phone_android, size: 21),
                      SizedBox(width: 10),
                      Flexible(child: Text('Continue with phone', textAlign: TextAlign.center)),
                    ])),
                ],
                const SizedBox(height: 10),
                if (login)
                  Wrap(alignment: WrapAlignment.center, crossAxisAlignment: WrapCrossAlignment.center,
                    children: [
                      Text('New to AIHC?', style: t.bodyMedium?.copyWith(color: c.onSurfaceVariant)),
                      TextButton(onPressed: busy ? null : () => changePage(_AuthPage.register),
                        child: const Text('Create account')),
                    ])
                else TextButton(onPressed: busy ? null : () => changePage(_AuthPage.login),
                  child: const Text('Return to sign in')),
              ]),
            )),
          ));
        })),
      ),
    ));
  }
}
