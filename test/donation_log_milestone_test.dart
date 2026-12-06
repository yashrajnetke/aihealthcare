import 'package:aihealthcare/donation_history.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('milestones are based on valid self-reported dates, counted once', () {
    final today = DateTime(2026, 12, 6);
    Map<String, dynamic> entry(DateTime date, {String source = 'self-reported'}) => {
      'source': source, 'hospital': 'Example centre', 'bloodGroup': 'B-',
      'donationDate': Timestamp.fromDate(date),
    };
    final days = selfReportedDonationDays([
      entry(DateTime(2026, 10, 1, 8)),
      entry(DateTime(2026, 10, 1, 17)),
      entry(DateTime(2026, 11, 1)),
      entry(DateTime(2026, 11, 2), source: 'unknown'),
      entry(DateTime(2026, 12, 7)),
      {...entry(DateTime(2026, 12, 2)), 'bloodGroup': 'unknown'},
    ], today);
    expect(days, 2);
    expect(donationLogMilestone(days), 'First log entry');
  });

  test('private log labels change only at the stated thresholds', () {
    expect(donationLogMilestone(0), isNull);
    expect(donationLogMilestone(3), 'Three-day log milestone');
    expect(donationLogMilestone(8), 'Five-day log milestone');
  });
}
