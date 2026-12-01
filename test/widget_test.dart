import 'package:aihealthcare/blood_bank_finder.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:aihealthcare/main.dart';
import 'package:aihealthcare/auth_gate.dart';
void main(){
 testWidgets('Home opens facility search and returns to dashboard', (t) async {
  await t.pumpWidget(const MaterialApp(home: Shell()));
  expect(find.text('Every drop matters'), findsOneWidget);
  final facilities = find.text('Blood banks and hospitals');
  await t.drag(find.byType(ListView).first, const Offset(0, -350));
  await t.pumpAndSettle();
  await t.ensureVisible(facilities);
  await t.pumpAndSettle();
  await t.tap(facilities);
  await t.pumpAndSettle();
  expect(find.byType(BloodBankFinder), findsOneWidget);
  await t.pageBack();
  await t.pumpAndSettle();
  expect(find.byType(BloodBankFinder), findsNothing);
 });
 testWidgets('Login rejects missing credentials without contacting backend', (t) async {
  await t.pumpWidget(const MaterialApp(home:LoginScreen()));
  await t.tap(find.text('Sign in')); await t.pumpAndSettle();
  expect(find.text('Enter a valid email and password if required.'),findsOneWidget);
 });
 testWidgets('Registration rejects malformed email and weak password locally', (t) async {
  await t.pumpWidget(const MaterialApp(home:LoginScreen()));
  await t.binding.setSurfaceSize(const Size(800, 1000));
  addTearDown(() => t.binding.setSurfaceSize(null));
  await t.tap(find.text('Create account'));
  await t.pumpAndSettle();
  expect(find.text('Create your account'), findsOneWidget);
  final fields = find.byType(TextField);
  await t.enterText(fields.at(0), 'invalid@example');
  await t.enterText(fields.at(1), '123');
  await t.enterText(fields.at(2), '123');
  await t.ensureVisible(find.text('Register'));
  await t.pumpAndSettle();
  await t.tap(find.text('Register'));
  await t.pumpAndSettle();
  expect(find.text('Enter a valid email and password if required.'),findsOneWidget);
  await t.enterText(fields.at(0), 'test@example.com');
  await t.tap(find.text('Register'));
  await t.pumpAndSettle();
  expect(find.text('Choose a password of at least six characters.'),findsOneWidget);
 });
 testWidgets('Registration requires matching passwords on a small screen', (t) async {
  await t.binding.setSurfaceSize(const Size(360, 640));
  addTearDown(() => t.binding.setSurfaceSize(null));
  await t.pumpWidget(const MaterialApp(home: LoginScreen()));
  await t.ensureVisible(find.text('Create account'));
  await t.tap(find.text('Create account'));
  await t.pumpAndSettle();
  final confirmation = find.byKey(const ValueKey('registration-confirmation'));
  final fields = find.byType(TextField);
  await t.ensureVisible(fields.at(0));
  await t.enterText(fields.at(0), 'test@example.com');
  await t.ensureVisible(fields.at(1));
  await t.enterText(fields.at(1), 'ExamplePass123');
  await t.scrollUntilVisible(confirmation, 80, scrollable: find.byType(Scrollable).first);
  expect(find.text('Confirm password'), findsOneWidget);
  await t.enterText(confirmation, 'DifferentPass123');
  await t.ensureVisible(find.text('Register'));
  await t.pumpAndSettle();
  await t.tap(find.text('Register'));
  await t.pumpAndSettle();
  await t.scrollUntilVisible(find.text('Passwords do not match.'), 80, scrollable: find.byType(Scrollable).first);
  expect(find.text('Passwords do not match.'), findsOneWidget);
 });
 testWidgets('Password visibility can be toggled', (t) async {
  await t.pumpWidget(const MaterialApp(home:LoginScreen()));
  expect(t.widget<TextField>(find.byType(TextField).at(1)).obscureText,isTrue);
  await t.tap(find.byTooltip('Show password'));
  await t.pumpAndSettle();
  expect(t.widget<TextField>(find.byType(TextField).at(1)).obscureText,isFalse);
 });
}
