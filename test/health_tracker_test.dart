import 'package:flutter_test/flutter_test.dart';
import 'package:aihealthcare/health_tracker.dart';

void main() {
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
}
