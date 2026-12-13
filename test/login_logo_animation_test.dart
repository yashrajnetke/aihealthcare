import 'package:aihealthcare/aihc_brand.dart';
import 'package:aihealthcare/auth_gate.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('Login reveal repeats with a fixed logo size', (t) async {
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await t.pumpWidget(const MaterialApp(home: LoginScreen()));
    final logo = find.descendant(of: find.byType(LoginAihcLogo), matching: find.byType(AihcLogo));
    expect(logo, findsOneWidget);
    final size = t.getSize(logo);
    expect(t.widget<AihcLogo>(logo).loginReveal, 0);
    await t.pump(const Duration(milliseconds: 400));
    expect(t.widget<AihcLogo>(logo).loginReveal, inExclusiveRange(0, 1));
    expect(t.getSize(logo), size);
    await t.pumpAndSettle();
    expect(t.widget<AihcLogo>(logo).loginReveal, 1);
    expect(t.getSize(logo), size);
    await t.pump(const Duration(seconds: 3));
    await t.pump(const Duration(milliseconds: 400));
    expect(t.widget<AihcLogo>(logo).loginReveal, inExclusiveRange(0, 1));
    expect(t.getSize(logo), size);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    await t.pump();
    expect(t.widget<AihcLogo>(logo).loginReveal, 1);
    await t.pump(const Duration(seconds: 4));
    expect(t.widget<AihcLogo>(logo).loginReveal, 1);
    expect(t.takeException(), isNull);
    await t.pumpWidget(const SizedBox.shrink());
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
  });
  testWidgets('Reduced motion displays the completed white-hand login mark', (t) async {
    await t.pumpWidget(MaterialApp(
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(disableAnimations: true), child: child!),
      home: const LoginScreen(),
    ));
    final logo = find.descendant(of: find.byType(LoginAihcLogo), matching: find.byType(AihcLogo));
    expect(t.widget<AihcLogo>(logo).loginReveal, 1);
    await t.pumpAndSettle();
    expect(t.takeException(), isNull);
  });
}
