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
}
