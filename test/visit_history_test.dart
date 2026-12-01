import 'package:aihealthcare/visit_history.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('only valid past and current visit dates are accepted', () {
    final now = DateTime(2026,12,1,12);
    expect(validVisitDate(DateTime(2026,12,1),now), isTrue);
    expect(validVisitDate(DateTime(2026,11,30),now), isTrue);
    expect(validVisitDate(DateTime(2026,12,2),now), isFalse);
    expect(validVisitDate(DateTime(1899,12,31),now), isFalse);
  });
  test('facility and city require bounded nonblank text', () {
    expect(validVisitText('  Example clinic ',150), isTrue);
    expect(validVisitText('  ',100), isFalse);
    expect(validVisitText(List.filled(101,'a').join(),100), isFalse);
  });
}
