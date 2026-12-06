import 'package:aihealthcare/blood_requests.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('review shows the draft and requires a distinct save action',
      (tester) async {
    final results = <bool?>[];
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(body: Builder(builder: (context) => TextButton(
        onPressed: () async => results.add(await showDialog<bool>(
          context: context,
          builder: (_) => const BloodRequestReview(
            details: 'Hospital: City Hospital\nCity: Pune\nBlood group: B-\nUnits: 2',
          ),
        )),
        child: const Text('Review'),
      ))),
    ));

    await tester.tap(find.text('Review'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Hospital: City Hospital'), findsOneWidget);
    expect(find.textContaining('No one is notified.'), findsOneWidget);
    expect(results, isEmpty);

    await tester.tap(find.text('Keep editing'));
    await tester.pumpAndSettle();
    expect(results, [false]);

    await tester.tap(find.text('Review'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Save private draft'));
    await tester.pumpAndSettle();
    expect(results, [false, true]);
  });
}
