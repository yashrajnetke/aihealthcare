import 'package:aihealthcare/hospital_booking_ticket.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('pending bed request is not labeled confirmed', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: Scaffold(body: HospitalBookingTicket(
      reference:'ref1', facility:'Test hospital', service:'ICU', status:'requested', isBed:true))));
    expect(find.text('Awaiting confirmation'), findsOneWidget);
    expect(find.text('This is not a confirmed booking.'), findsOneWidget);
    expect(find.textContaining('call 112'), findsOneWidget);
  });
  testWidgets('appointment ticket shows only provider confirmed status', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: Scaffold(body: HospitalBookingTicket(
      reference:'ref2', facility:'Test clinic', service:'Consultation', status:'confirmed'))));
    expect(find.text('Provider confirmed'), findsOneWidget);
    expect(find.text('This is not a confirmed booking.'), findsNothing);
  });
}
