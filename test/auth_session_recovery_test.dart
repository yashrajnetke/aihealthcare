import 'dart:async';
import 'package:aihealthcare/auth_gate.dart';
import 'package:aihealthcare/phone_access.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('Synchronous startup failure recovers on retry and never opens private UI', (t) async {
    var attempts = 0;
    final session = StreamController<User?>();
    addTearDown(session.close);
    await t.pumpWidget(MaterialApp(home: AuthGate(
      initializeBackend: () {
        if (++attempts == 1) throw StateError('offline');
        return Future<void>.value();
      },
      sessionStream: () => session.stream,
      child: const Text('Private dashboard'),
    )));
    await t.pumpAndSettle();
    expect(find.text('Retry'), findsOneWidget);
    expect(find.text('Private dashboard'), findsNothing);
    await t.tap(find.text('Retry'));
    await t.pump();
    session.add(null);
    await t.pumpAndSettle();
    expect(find.byType(LoginScreen), findsOneWidget);
    expect(find.text('Private dashboard'), findsNothing);
    expect(attempts, 2);
    await t.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('Authentication stream failure can resubscribe', (t) async {
    final first = StreamController<User?>();
    final second = StreamController<User?>();
    addTearDown(first.close);
    addTearDown(second.close);
    var sessions = 0;
    await t.pumpWidget(MaterialApp(home: AuthGate(
      initializeBackend: () async {},
      sessionStream: () => ++sessions == 1 ? first.stream : second.stream,
      child: const Text('Private dashboard'),
    )));
    await t.pump();
    first.addError(StateError('stream offline'));
    await t.pumpAndSettle();
    expect(find.text('Retry'), findsOneWidget);
    expect(find.text('Private dashboard'), findsNothing);
    await t.tap(find.text('Retry'));
    await t.pump();
    second.add(null);
    await t.pumpAndSettle();
    expect(find.byType(LoginScreen), findsOneWidget);
    expect(sessions, 2);
    await t.pumpWidget(const SizedBox.shrink());
  });

  test('Phone failures remain actionable without exposing account details', () {
    expect(phoneAuthFailureMessage('invalid-verification-code'), contains('rejected'));
    expect(phoneAuthFailureMessage('session-expired'), contains('Request another code'));
    expect(phoneAuthFailureMessage('billing-not-enabled'), contains('Use email sign-in'));
    expect(phoneAuthFailureMessage('credential-already-in-use'),
      phoneAuthFailureMessage('unexpected'));
    expect(validInternationalPhone('+919876543210'), isTrue);
    expect(validInternationalPhone('9876543210'), isFalse);
  });
}
