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
}
