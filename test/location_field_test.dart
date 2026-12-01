import 'package:flutter_test/flutter_test.dart';
import 'package:aihealthcare/location_field.dart';

void main() {
  test('prefix suggestions are case-insensitive, unique and bounded', () {
    expect(matchPlaceNames(['Pune', 'Panvel', 'Pune', 'Mumbai'], ' p '), ['Panvel', 'Pune']);
    expect(matchPlaceNames(['Pune'], ''), isEmpty);
    expect(matchPlaceNames(['Pune'], 'x'), isEmpty);
    expect(matchPlaceNames(List.generate(20, (i) => 'City $i'), 'c').length, 8);
  });
}
