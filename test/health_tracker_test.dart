import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/material.dart';
import 'package:aihealthcare/health_tracker.dart';

void main() {
  testWidgets('rapid health consent actions open one dialog and cancel unlocks both',
      (tester) async {
    await tester.pumpWidget(const MaterialApp(home: HealthTracker()));
    final steps = find.ancestor(
      of: find.text('Read today’s steps'),
      matching: find.byWidgetPredicate((widget) => widget is FilledButton),
    );
    final heart = find.ancestor(
      of: find.text('Read latest heart rate'),
      matching: find.byWidgetPredicate((widget) => widget is OutlinedButton),
    );
    final readSteps = tester.widget<FilledButton>(steps).onPressed!;
    final readHeart = tester.widget<OutlinedButton>(heart).onPressed!;
    // Simulate already-dispatched callbacks before a frame rebuilds the UI.
    readSteps();
    readHeart();
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsOneWidget);
    expect(find.text('Read your step count?'), findsOneWidget);
    expect(find.text('Read your heart rate?'), findsNothing);
    expect(tester.widget<FilledButton>(steps).onPressed, isNull);
    expect(tester.widget<OutlinedButton>(heart).onPressed, isNull);
    expect(find.byType(LinearProgressIndicator), findsNothing);

    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsNothing);
    expect(tester.widget<FilledButton>(steps).onPressed, isNotNull);
    expect(tester.widget<OutlinedButton>(heart).onPressed, isNotNull);

    await tester.tap(find.text('Read latest heart rate'));
    await tester.pumpAndSettle();
    expect(find.text('Read your heart rate?'), findsOneWidget);
    await tester.tap(find.text('Cancel'));
    await tester.pumpAndSettle();
    expect(find.byType(AlertDialog), findsNothing);
  });

  final start = DateTime.utc(2026, 12, 1);
  final end = DateTime.utc(2026, 12, 1, 12);
  final time = DateTime.utc(2026, 12, 1, 10);

  test('accepts positive finite readings in the requested day', () {
    expect(validHeartRateReading(72, time, time, start, end), isTrue);
    expect(validHeartRateReading(72.5, start, end, start, end), isTrue);
  });

  test('rejects invalid numeric readings', () {
    for (final value in [0, -1, double.nan, double.infinity, double.negativeInfinity]) {
      expect(validHeartRateReading(value, time, time, start, end), isFalse);
    }
  });

  test('rejects prior-day, future, reversed and invalid query intervals', () {
    final prior = start.subtract(const Duration(seconds: 1));
    final future = end.add(const Duration(seconds: 1));
    expect(validHeartRateReading(72, prior, prior, start, end), isFalse);
    expect(validHeartRateReading(72, prior, time, start, end), isFalse);
    expect(validHeartRateReading(72, time, future, start, end), isFalse);
    expect(validHeartRateReading(72, end, time, start, end), isFalse);
    expect(validHeartRateReading(72, time, time, end, start), isFalse);
  });
  test('backgrounded reads remain invalid after returning to foreground', () {
    final guard = HealthReadGuard();
    final oldRead = guard.begin();
    expect(guard.accepts(oldRead, AppLifecycleState.resumed), isTrue);
    guard.invalidate();
    expect(guard.accepts(oldRead, AppLifecycleState.resumed), isFalse);
    final newRead = guard.begin();
    expect(guard.accepts(newRead, AppLifecycleState.paused), isFalse);
    expect(guard.accepts(newRead, AppLifecycleState.hidden), isFalse);
    expect(guard.accepts(newRead, AppLifecycleState.inactive), isFalse);
    expect(guard.accepts(newRead, null), isFalse);
    expect(guard.accepts(newRead, AppLifecycleState.resumed), isTrue);
  });
  test('permission lifecycle changes before a fresh query do not block the new query', () {
    final guard = HealthReadGuard();
    guard.invalidate();
    final query = guard.begin();
    expect(guard.accepts(query, AppLifecycleState.resumed), isTrue);
    guard.invalidate();
    expect(guard.accepts(query, AppLifecycleState.resumed), isFalse);
  });
}
