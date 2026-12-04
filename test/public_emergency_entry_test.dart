import 'dart:async';
import 'package:aihealthcare/auth_gate.dart';
import 'package:aihealthcare/emergency_assistance.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final entry = find.byKey(const ValueKey('public-emergency-entry'));

  testWidgets('Signed-out user can open emergency screen without signing in', (tester) async {
    await tester.binding.setSurfaceSize(const Size(360, 640));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(const MaterialApp(home: LoginScreen()));
    expect(entry.hitTestable(), findsOneWidget);
    await tester.tap(entry);
    await tester.pumpAndSettle();
    expect(find.byType(EmergencyAssistance), findsOneWidget);
    expect(find.text('Open 112 dialer (India)'), findsOneWidget);
    await tester.pageBack();
    await tester.pumpAndSettle();
    expect(entry.hitTestable(), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Failed Firebase initialization retains public emergency access', (tester) async {
    await tester.pumpWidget(MaterialApp(home: AuthGate(
      initializeBackend: () async => throw StateError('test offline'),
      child: const Text('Private dashboard'),
    )));
    await tester.pumpAndSettle();
    expect(find.text('Retry'), findsOneWidget);
    expect(find.text('Private dashboard'), findsNothing);
    await tester.tap(entry);
    await tester.pumpAndSettle();
    expect(find.byType(EmergencyAssistance), findsOneWidget);
    expect(find.text('Open 112 dialer (India)'), findsOneWidget);
  });

  testWidgets('Pending startup still exposes public emergency action', (tester) async {
    final pending = Completer<void>();
    await tester.pumpWidget(MaterialApp(home: AuthGate(
      initializeBackend: () => pending.future,
      child: const Text('Private dashboard'),
    )));
    expect(entry.hitTestable(), findsOneWidget);
    expect(find.text('Private dashboard'), findsNothing);
    await tester.tap(entry);
    // The underlying loading spinner can keep scheduling frames.
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.byType(EmergencyAssistance), findsOneWidget);
    expect(find.text('Open 112 dialer (India)'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
