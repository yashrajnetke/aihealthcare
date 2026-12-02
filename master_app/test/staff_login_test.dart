import 'package:aihmaster/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
void main(){
  testWidgets('staff sign-in has no public registration', (tester) async{
    await tester.pumpWidget(const MaterialApp(home:StaffLogin()));
    expect(find.text('Staff sign in'),findsOneWidget);
    expect(find.text('Work email'),findsOneWidget);
    expect(find.text('Password'),findsOneWidget);
    expect(find.text('Register'),findsNothing);
  });
}
