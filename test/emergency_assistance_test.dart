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
}
