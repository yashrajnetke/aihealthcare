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
}
