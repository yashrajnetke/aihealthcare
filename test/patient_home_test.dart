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

  testWidgets('Editorial dashboard prioritizes emergency and AI without losing care services', (t) async {
    await t.binding.setSurfaceSize(const Size(360, 640));
    addTearDown(() => t.binding.setSurfaceSize(null));
    await t.pumpWidget(MaterialApp(home: Scaffold(body: ListView(
      padding: const EdgeInsets.all(20), children: [
        PatientHome(onAction: (_) {}),
      ],
    ))));
    await t.pumpAndSettle();
    final emergency = find.byKey(const ValueKey('home-emergency'));
    final ai = find.byKey(const ValueKey('home-ai'));
    final doctors = find.byKey(const ValueKey('home-doctors'));
    expect(emergency.hitTestable(), findsOneWidget);
    expect(t.getTopLeft(emergency).dy, lessThan(t.getTopLeft(ai).dy));
    expect(t.getTopLeft(ai).dy, lessThan(t.getTopLeft(doctors).dy));
    for (final service in PatientHome.services) {
      expect(find.byKey(ValueKey('home-${service.$1.name}')), findsOneWidget);
    }
    expect(find.text('Save and share a private request; not a live dispatch'), findsOneWidget);
    expect(find.text('Find nearby facilities; confirm stock directly'), findsOneWidget);
    await t.ensureVisible(find.text('Medical reports'));
    await t.pumpAndSettle();
    expect(t.takeException(), isNull);
  });

  testWidgets('Compact service grid shows three columns and keeps reports accessible', (t) async {
    await t.binding.setSurfaceSize(const Size(390, 780));
    addTearDown(() => t.binding.setSurfaceSize(null));
    final actions = <HomeAction>[];
    await t.pumpWidget(MaterialApp(home: Scaffold(body: ListView(
      padding: const EdgeInsets.all(20), children: [
        PatientHome(onAction: actions.add),
      ],
    ))));
    await t.pumpAndSettle();
    final doctors = find.byKey(const ValueKey('home-doctors'));
    final appointments = find.byKey(const ValueKey('home-appointments'));
    final blood = find.byKey(const ValueKey('home-blood'));
    expect(t.getTopLeft(doctors).dy, closeTo(t.getTopLeft(appointments).dy, 1));
    expect(t.getTopLeft(doctors).dy, closeTo(t.getTopLeft(blood).dy, 1));
    expect(t.getTopLeft(doctors).dx, lessThan(t.getTopLeft(appointments).dx));
    expect(t.getTopLeft(appointments).dx, lessThan(t.getTopLeft(blood).dx));
    expect(find.textContaining('Call 112'), findsOneWidget);
    expect(find.textContaining('Not a diagnosis'), findsOneWidget);
    final reports = find.byKey(const ValueKey('home-reports'));
    await t.ensureVisible(reports);
    await t.pumpAndSettle();
    await t.tap(reports);
    expect(actions.last, HomeAction.reports);
    expect(t.takeException(), isNull);
  });
}
