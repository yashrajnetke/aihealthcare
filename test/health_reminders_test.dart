import 'package:aihealthcare/health_reminders.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('reminder accepts only a future time within a year', () {
    final now = DateTime.utc(2026, 12, 1, 13);
    expect(validReminderTime(now, now), isFalse);
    expect(validReminderTime(now.add(const Duration(seconds: 59)), now), isFalse);
    expect(validReminderTime(now.add(const Duration(minutes: 1)), now), isTrue);
    expect(validReminderTime(now.add(const Duration(days: 365)), now), isTrue);
    expect(validReminderTime(now.add(const Duration(days: 366)), now), isFalse);
  });
  test('reminder payload accepts only expected format and preserves the instant', () {
    final expected = DateTime.utc(2026, 12, 1, 13, 30);
    expect(parseReminderPayload('local-reminder-v1:${expected.toIso8601String()}')?.toUtc(), expected);
    expect(parseReminderPayload('invalid'), isNull);
    expect(parseReminderPayload('local-reminder-v1:bad'), isNull);
    expect(parseReminderPayload(null), isNull);
    for (final invalid in [
      '2026-02-30T13:30:00.000Z',
      '2026-12-01T25:30:00.000Z',
      '2026-12-01T13:30:00.000',
      '2026-12-01T19:00:00.000+05:30',
      '2026-12-01T13:30:00.000Z ',
    ]) {
      expect(parseReminderPayload('local-reminder-v1:$invalid'), isNull);
    }
    final fractional = DateTime.utc(2026, 12, 1, 13, 30, 0, 123, 456);
    expect(parseReminderPayload('local-reminder-v1:${fractional.toIso8601String()}')?.toUtc(), fractional);
  });
}
