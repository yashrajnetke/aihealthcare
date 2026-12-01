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

  test('visit consent matches only the reviewed snapshot', () {
    final reviewed = (
      facility: 'Example clinic', city: 'Pune',
      date: DateTime(2026, 12, 1), type: 'Consultation',
    );
    expect(visitConsentMatches(null, reviewed), isFalse);
    expect(visitConsentMatches(reviewed, reviewed), isTrue);
    expect(visitConsentMatches(reviewed, (
      facility: 'Different clinic', city: reviewed.city,
      date: reviewed.date, type: reviewed.type,
    )), isFalse);
    expect(visitConsentMatches(reviewed, (
      facility: reviewed.facility, city: 'Nashik',
      date: reviewed.date, type: reviewed.type,
    )), isFalse);
    expect(visitConsentMatches(reviewed, (
      facility: reviewed.facility, city: reviewed.city,
      date: DateTime(2026, 11, 30), type: reviewed.type,
    )), isFalse);
    expect(visitConsentMatches(reviewed, (
      facility: reviewed.facility, city: reviewed.city,
      date: reviewed.date, type: 'Follow-up',
    )), isFalse);
  });
}
