import 'dart:async';
import 'package:aihealthcare/auth_gate.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  Future<void> open(WidgetTester t, Future<bool> Function() login) async {
    await t.binding.setSurfaceSize(const Size(800, 1100));
    addTearDown(() => t.binding.setSurfaceSize(null));
    await t.pumpWidget(MaterialApp(home: LoginScreen(googleLogin: login)));
  }

  testWidgets('Google cancellation leaves login visible and permits retry', (t) async {
    var calls = 0;
    await open(t, () async { calls++; return false; });
    await t.ensureVisible(find.text('Continue with Google'));
    await t.pumpAndSettle();
    await t.tap(find.text('Continue with Google'));
    await t.pumpAndSettle();
    expect(calls, 1);
    expect(find.text('Google sign-in did not complete. Retry; if it fails again, check your Google account and registered APK signing certificate.'), findsOneWidget);
    expect(find.text('Sign in'), findsOneWidget);
    await t.ensureVisible(find.text('Continue with Google'));
    await t.pumpAndSettle();
    await t.tap(find.text('Continue with Google'));
    await t.pumpAndSettle();
    expect(calls, 2);
  });

  testWidgets('Google provider disabled displays configuration error', (t) async {
    await open(t, () async => throw FirebaseAuthException(code: 'operation-not-allowed'));
    await t.ensureVisible(find.text('Continue with Google'));
    await t.pumpAndSettle();
    await t.tap(find.text('Continue with Google'));
    await t.pumpAndSettle();
    expect(find.text('Google sign-in is not enabled in Firebase.'), findsOneWidget);
    expect(find.text('Sign in'), findsOneWidget);
  });

  testWidgets('Google account conflict does not bypass existing authentication', (t) async {
    await open(t, () async => throw FirebaseAuthException(code: 'account-exists-with-different-credential'));
    await t.ensureVisible(find.text('Continue with Google'));
    await t.pumpAndSettle();
    await t.tap(find.text('Continue with Google'));
    await t.pumpAndSettle();
    expect(find.text('Use your existing sign-in method. Contact support if you need to link accounts.'), findsOneWidget);
    expect(find.text('Sign in'), findsOneWidget);
  });

  testWidgets('Pending Google request disables authentication controls', (t) async {
    var calls = 0;
    final pending = Completer<bool>();
    await open(t, () { calls++; return pending.future; });
    await t.ensureVisible(find.text('Continue with Google'));
    await t.pumpAndSettle();
    await t.tap(find.text('Continue with Google'));
    await t.pump();
    final google = find.widgetWithText(OutlinedButton, 'Continue with Google');
    expect(t.widget<OutlinedButton>(google).onPressed, isNull);
    expect(t.widget<FilledButton>(find.widgetWithText(FilledButton, 'Sign in')).onPressed, isNull);
    expect(calls, 1);
    pending.complete(false);
    await t.pumpAndSettle();
    expect(t.widget<OutlinedButton>(google).onPressed, isNotNull);
  });

  testWidgets('Google action also exists on registration but not password reset', (t) async {
    await open(t, () async => false);
    await t.ensureVisible(find.text('Create account'));
    await t.pumpAndSettle();
    await t.tap(find.text('Create account'));
    await t.pumpAndSettle();
    expect(find.text('Continue with Google'), findsOneWidget);
    await t.ensureVisible(find.text('Return to sign in'));
    await t.pumpAndSettle();
    await t.tap(find.text('Return to sign in'));
    await t.pumpAndSettle();
    await t.ensureVisible(find.text('Forgot password?'));
    await t.pumpAndSettle();
    await t.tap(find.text('Forgot password?'));
    await t.pumpAndSettle();
    expect(find.text('Continue with Google'), findsNothing);
  });
}
