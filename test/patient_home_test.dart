import 'package:aihealthcare/patient_home.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  for (final width in [320.0, 360.0, 390.0, 412.0]) {
    for (final brightness in Brightness.values) {
      testWidgets('Homepage at $width, ${brightness.name}, normal and large text', (t) async {
        await t.binding.setSurfaceSize(Size(width, 780));
        addTearDown(() => t.binding.setSurfaceSize(null));
        for (final scale in [1.0, 2.0]) {
          await t.pumpWidget(MaterialApp(
            theme: ThemeData(brightness: brightness, useMaterial3: true),
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(scale)),
              child: child!,
            ),
            home: Scaffold(body: ListView(padding: const EdgeInsets.all(20),
              children: [PatientHome(name: 'Test patient with a long name',
                city: 'Test city with a long name', onAction: (_) {})])),
          ));
          await t.pumpAndSettle();
          expect(t.takeException(), isNull);
          expect(find.text('Hello, Test patient with a long name'), findsOneWidget);
          expect(find.byKey(const ValueKey('home-emergency')), findsOneWidget);
          expect(find.byTooltip('Appointment updates; unread count unavailable'), findsOneWidget);
          await t.ensureVisible(find.text('Your health dashboard'));
          await t.pumpAndSettle();
          expect(t.takeException(), isNull);
        }
      });
    }
  }

  testWidgets('Homepage actions dispatch their real destination identifiers', (t) async {
    final actions = <HomeAction>[];
    await t.pumpWidget(MaterialApp(home: Scaffold(body: ListView(children: [
      PatientHome(onAction: actions.add, unreadCount: 3),
    ]))));
    expect(find.byTooltip('Appointment updates, 3 unread'), findsOneWidget);
    await t.tap(find.byTooltip('Appointment updates, 3 unread'));
    expect(actions.last, HomeAction.notifications);
    for (final item in PatientHome.services) {
      final target = find.byKey(ValueKey('home-${item.$1.name}'));
      await t.ensureVisible(target);
      await t.pumpAndSettle();
      await t.tap(target);
      expect(actions.last, item.$1);
    }
    final emergency = find.byKey(const ValueKey('home-emergency'));
    await t.ensureVisible(emergency);
    await t.pumpAndSettle();
    await t.tap(emergency);
    expect(actions.last, HomeAction.emergency);
    final search = find.byKey(const ValueKey('home-search'));
    await t.ensureVisible(search);
    await t.pumpAndSettle();
    await t.tap(search);
    expect(actions.last, HomeAction.search);
  });
}
