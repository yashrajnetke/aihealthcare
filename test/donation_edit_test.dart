import 'package:aihealthcare/donation_history.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final today = DateTime(2026, 12, 1);
  final valid = <String, dynamic>{
    'hospital': 'Blood bank',
    'bloodGroup': 'O+',
    'source': 'self-reported',
    'donationDate': Timestamp.fromDate(DateTime(2026, 11, 1)),
  };

  test('only valid self-reported donation records may be edited', () {
    expect(editableDonation(valid, today), isTrue);
    for (final source in [null, 'hospital', 'verified', 'unknown']) {
      expect(editableDonation({...valid, 'source': source}, today), isFalse);
    }
  });

  test('invalid location, blood group and date are rejected', () {
    expect(editableDonation({...valid, 'hospital': '   '}, today), isFalse);
    expect(editableDonation({...valid, 'bloodGroup': 'unknown'}, today), isFalse);
    expect(editableDonation({...valid, 'donationDate': null}, today), isFalse);
    expect(editableDonation({...valid, 'donationDate': Timestamp.fromDate(DateTime(2026, 12, 2))}, today), isFalse);
  });
}
