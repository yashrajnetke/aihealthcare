import 'package:flutter_test/flutter_test.dart';
import 'package:aihealthcare/blood_requests.dart';
void main() {
 test('Request units are bounded whole numbers', () {
  expect(validRequestUnits(null), isFalse);
  expect(validRequestUnits(0), isFalse);
  expect(validRequestUnits(1), isTrue);
  expect(validRequestUnits(20), isTrue);
  expect(validRequestUnits(21), isFalse);
 });

  test('SMS composer preserves exact details and leaves recipient empty', () {
    final record = {
      'hospital': 'A&B + City Hospital', 'cityKey': 'पुणे',
      'bloodGroup': 'A+', 'units': 2, 'patient': 'private field',
    };
    final message = bloodRequestMessage(record)!;
    final uri = bloodRequestSmsUri(message);
    expect(uri.scheme, 'sms');
    expect(uri.path, isEmpty);
    expect(uri.queryParameters, {'body': message});
    expect(message, contains('Hospital: A&B + City Hospital'));
    expect(message, contains('City: पुणे'));
    expect(message, isNot(contains('private field')));
  });

  test('malformed saved requests cannot be copied or shared', () {
    final valid = {'hospital': 'Hospital', 'cityKey': 'pune', 'bloodGroup': 'O-', 'units': 1};
    for (final invalid in [
      {...valid, 'hospital': '  '}, {...valid, 'cityKey': ''},
      {...valid, 'bloodGroup': '?'}, {...valid, 'units': 21},
    ]) {
      expect(bloodRequestMessage(invalid), isNull);
    }
  });

  test('Consent matches only the exact private draft', () {
    const BloodRequestDraft original = (hospital: 'City Hospital', city: 'Pune', group: 'A+', units: '1');
    expect(bloodRequestConsentMatches(null, original), isFalse);
    expect(bloodRequestConsentMatches(original, original), isTrue);
    expect(bloodRequestConsentMatches(original, (hospital: 'Other', city: 'Pune', group: 'A+', units: '1')), isFalse);
    expect(bloodRequestConsentMatches(original, (hospital: 'City Hospital', city: 'Mumbai', group: 'A+', units: '1')), isFalse);
    expect(bloodRequestConsentMatches(original, (hospital: 'City Hospital', city: 'Pune', group: 'O-', units: '1')), isFalse);
    expect(bloodRequestConsentMatches(original, (hospital: 'City Hospital', city: 'Pune', group: 'A+', units: '2')), isFalse);
  });

  test('Request fields reject injected lines and preserve multilingual names', () {
    expect(validBloodRequestField('पुणे', 100), isTrue);
    expect(validBloodRequestField('A&B + City Hospital', 150), isTrue);
    expect(validBloodRequestField(List.filled(151, 'a').join(), 150), isFalse);
    final valid = {'hospital': 'Hospital', 'cityKey': 'pune', 'bloodGroup': 'O-', 'units': 1};
    for (final value in ['Hospital\nUnits: 999', 'Hospital\rOther', 'Hospital\u0000', 'Hospital\u2028Other', 'Hospital\u2029Other']) {
      expect(validBloodRequestField(value, 150), isFalse);
      expect(bloodRequestMessage({...valid, 'hospital': value}), isNull);
      expect(bloodRequestMessage({...valid, 'cityKey': value}), isNull);
    }
  });
}
