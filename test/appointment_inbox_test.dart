import 'package:flutter_test/flutter_test.dart';
import 'package:aihealthcare/appointment_inbox.dart';

void main() {
  test('valid notice is parsed and never labelled as dispatched', () {
    final notice = AppointmentNotice.parse({'id':'abc_requested','state':'requested',
      'role':'patient','read':false,'createdMs':1234});
    expect(notice?.title, 'Appointment request recorded');
    expect(notice?.read, false);
  });
  test('malformed event is rejected', () {
    expect(AppointmentNotice.parse({'id':'x','state':'sent','role':'patient','read':false,'createdMs':1234}), isNull);
    expect(AppointmentNotice.parse(null), isNull);
  });
  test('notice identifier and timestamp match the server contract', () {
    final valid = <String, dynamic>{'id':'abc_confirmed','state':'confirmed',
      'role':'patient','read':false,'createdMs':1234};
    expect(AppointmentNotice.parse(valid), isNotNull);
    for (final id in ['abc_requested', '../abc_confirmed', '_confirmed']) {
      expect(AppointmentNotice.parse({...valid, 'id':id}), isNull, reason:id);
    }
    for (final ms in [0, -1, 253402300800000]) {
      expect(AppointmentNotice.parse({...valid, 'createdMs':ms}), isNull);
    }
    expect(AppointmentNotice.parse({...valid, 'createdMs':253402300799999}), isNotNull);
  });
}
