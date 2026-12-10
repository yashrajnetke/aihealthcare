import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:aihealthcare/service_availability.dart';

void main() {
  testWidgets('Unavailable service explicitly says no request was sent and offers fallback', (tester) async {
    var called = false;
    await tester.pumpWidget(MaterialApp(home: ServiceUnavailableScreen(
      feature: 'Clinic appointments',
      alternativeLabel: 'Find doctors',
      onAlternative: () => called = true,
    )));
    expect(find.text('Clinic appointments is not enabled in this build.'), findsOneWidget);
    expect(find.textContaining('No request has been sent.'), findsOneWidget);
    await tester.tap(find.text('Find doctors'));
    expect(called, isTrue);
  });
}
