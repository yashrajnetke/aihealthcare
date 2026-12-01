import 'package:aihealthcare/nearby_facilities.dart';
import 'package:flutter_test/flutter_test.dart';
void main() {
  test('accepts simple listed phone numbers and rejects control codes or links', () {
    expect(facilityPhone('+91 20 1234-5678'), '+912012345678');
    for (final value in [null, 'tel:1234567890', '*1234567#', '12345678;12345678', '123']) {
      expect(facilityPhone(value), isNull);
    }
  });
  test('address is optional and assembled from listing tags', () {
    expect(facilityAddress({}), isNull);
    expect(facilityAddress({'addr:street':'Example Road','addr:city':'Example City'}), 'Example Road, Example City');
  });
}
