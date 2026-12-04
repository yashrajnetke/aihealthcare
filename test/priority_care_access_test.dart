import 'package:aihealthcare/emergency_assistance.dart';
import 'package:aihealthcare/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('Emergency assistance is visible on a compact home screen', (tester) async {
    await tester.binding.setSurfaceSize(const Size(360, 640));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(const MaterialApp(home: Shell()));
    final entry = find.byKey(const ValueKey('home-emergency'));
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

  testWidgets('Urgent blood request wording does not imply live dispatch', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: Shell()));
    expect(find.text('Prepare a blood request'), findsOneWidget);
    expect(find.text('Save and share a private request; not a live dispatch'), findsOneWidget);
    expect(find.text('Blood banks and hospitals'), findsOneWidget);
    expect(find.text('Find nearby facilities; confirm stock directly'), findsOneWidget);
  });
}
