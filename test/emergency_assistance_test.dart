import 'package:aihealthcare/emergency_assistance.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('India emergency dial URI contains only the official number', () {
    expect(indiaEmergencyDialUri().toString(), 'tel:112');
  });
  testWidgets('requires confirmation and opens the dialer only on user action', (tester) async {
    final calls = <Uri>[];
    await tester.binding.setSurfaceSize(const Size(800, 1000));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(MaterialApp(home: EmergencyAssistance(
      openDialer: (uri) async { calls.add(uri); return true; },
    )));
    await tester.tap(find.text('Open 112 dialer (India)'));
    await tester.pumpAndSettle();
    expect(calls, isEmpty);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(calls, isEmpty);
    await tester.tap(find.text('Open 112 dialer (India)'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Open dialer'));
    await tester.pumpAndSettle();
    expect(calls, [indiaEmergencyDialUri()]);
    expect(find.text('Dialer opened. This app cannot confirm that a call was made.'), findsOneWidget);
  });

  for (final throws in [false, true]) {
    testWidgets('manual emergency fallback persists when dialer fails (throws: $throws)', (tester) async {
      await tester.binding.setSurfaceSize(const Size(800, 1000));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      var attempts = 0;
      await tester.pumpWidget(MaterialApp(home: EmergencyAssistance(
        openDialer: (uri) async {
          expect(uri, indiaEmergencyDialUri());
          attempts++;
          if (throws) throw StateError('test launcher failure');
          return false;
        },
      )));
      const manual = 'In India, you can also open your phone app and dial 112 directly. Do not wait for this app.';
      const failure = 'Could not confirm the dialer opened. Open your phone app and dial 112 if you are in India.';
      expect(find.text(manual), findsOneWidget);
      expect(attempts, 0);
      for (var i = 0; i < 2; i++) {
        await tester.tap(find.text('Open 112 dialer (India)'));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Open dialer'));
        await tester.pumpAndSettle();
        expect(attempts, i + 1);
        expect(find.text(failure), findsOneWidget);
        expect(find.text(manual), findsOneWidget);
        expect(find.text('Dialer opened. This app cannot confirm that a call was made.'), findsNothing);
      }
    });
  }
}
