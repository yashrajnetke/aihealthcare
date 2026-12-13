import 'package:aihealthcare/auth_gate.dart';
import 'package:aihealthcare/aihc_brand.dart';
import 'package:aihealthcare/auth_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  for (final brightness in Brightness.values) {
    for (final scale in [1.0, 2.0]) {
      testWidgets('Login layout at 320dp, ${brightness.name}, scale $scale', (t) async {
        await t.binding.setSurfaceSize(const Size(320, 640));
        addTearDown(() => t.binding.setSurfaceSize(null));
        await t.pumpWidget(MaterialApp(
          theme: ThemeData(brightness: brightness),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(scale)),
            child: child!,
          ),
          home: LoginScreen(googleLogin: () async => false),
        ));
        await t.pumpAndSettle();
        expect(find.byType(AihcLogo), findsOneWidget);
        expect(find.text('Welcome back'), findsOneWidget);
        expect(find.byKey(const ValueKey('public-emergency-entry')).hitTestable(), findsOneWidget);
        expect(find.byType(AuthGoogleMark), findsOneWidget);
        for (final label in ['Sign in', 'Continue with Google', 'Continue with phone', 'Create account']) {
          await t.ensureVisible(find.text(label));
          await t.pumpAndSettle();
          expect(find.text(label).hitTestable(), findsOneWidget);
          expect(t.takeException(), isNull);
        }
        await t.tap(find.text('Create account'));
        await t.pumpAndSettle();
        expect(find.text('Create your account'), findsOneWidget);
        expect(find.byKey(const ValueKey('registration-confirmation')), findsOneWidget);
        await t.ensureVisible(find.text('Return to sign in'));
        await t.pumpAndSettle();
        await t.tap(find.text('Return to sign in'));
        await t.pumpAndSettle();
        await t.ensureVisible(find.text('Forgot password?'));
        await t.pumpAndSettle();
        await t.tap(find.text('Forgot password?'));
        await t.pumpAndSettle();
        expect(find.text('Reset password'), findsOneWidget);
        expect(find.byType(TextField), findsOneWidget);
        expect(t.takeException(), isNull);
      });
    }
  }
}
