import 'package:flutter_test/flutter_test.dart';
import 'package:aihealthcare/donor_city.dart';
void main() {
 test('City normalization and limits', () {
  expect(donorCityKey('  Chhatrapati   Sambhajinagar '), 'chhatrapati sambhajinagar');
  expect(validDonorCity('   '), isFalse);
  expect(validDonorCity('Pune'), isTrue);
  expect(validDonorCity(List.filled(101,'x').join()), isFalse);
 });
}
