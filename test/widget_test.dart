import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:aihealthcare/main.dart';
import 'package:aihealthcare/auth_gate.dart';
void main(){
 testWidgets('Welcome opens home', (t) async {
  await t.pumpWidget(const MaterialApp(home:Shell()));
  await t.tap(find.text('Get started')); await t.pumpAndSettle();
  expect(find.text('Donate blood, save lives'),findsOneWidget);
 });
 testWidgets('Login rejects missing credentials without contacting backend', (t) async {
  await t.pumpWidget(const MaterialApp(home:LoginScreen()));
  await t.tap(find.text('Sign in')); await t.pumpAndSettle();
  expect(find.text('Enter a valid email and password if required.'),findsOneWidget);
 });
}
