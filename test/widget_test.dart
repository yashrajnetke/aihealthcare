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
 testWidgets('Registration rejects malformed email and weak password locally', (t) async {
  await t.pumpWidget(const MaterialApp(home:LoginScreen()));
  final fields = find.byType(TextField);
  await t.enterText(fields.at(0), 'invalid@example');
  await t.enterText(fields.at(1), '123');
  await t.tap(find.text('Create account'));
  await t.pumpAndSettle();
  expect(find.text('Enter a valid email and password if required.'),findsOneWidget);
  await t.enterText(fields.at(0), 'test@example.com');
  await t.tap(find.text('Create account'));
  await t.pumpAndSettle();
  expect(find.text('Choose a password of at least six characters.'),findsOneWidget);
 });
 testWidgets('Password visibility can be toggled', (t) async {
  await t.pumpWidget(const MaterialApp(home:LoginScreen()));
  expect(t.widget<TextField>(find.byType(TextField).at(1)).obscureText,isTrue);
  await t.tap(find.byTooltip('Show password'));
  await t.pumpAndSettle();
  expect(t.widget<TextField>(find.byType(TextField).at(1)).obscureText,isFalse);
 });
}
