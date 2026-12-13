import 'package:aihealthcare/auth_theme.dart';
import 'package:aihealthcare/care_screen_components.dart';
import 'package:aihealthcare/donors.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  for (final brightness in Brightness.values) {
    for (final scale in [1.0, 2.0]) {
      testWidgets('Care components support 320dp and $scale text in ${brightness.name}', (t) async {
        await t.binding.setSurfaceSize(const Size(320, 640));
        addTearDown(() => t.binding.setSurfaceSize(null));
        String? selected;
        var opened = 0;
        await t.pumpWidget(MaterialApp(
          theme: authTheme(ThemeData(brightness: brightness)),
          builder: (context, child) => MediaQuery(data: MediaQuery.of(context).copyWith(
            textScaler: TextScaler.linear(scale)), child: child!),
          home: Scaffold(body: ListView(padding: const EdgeInsets.all(20), children: [
            StatefulBuilder(builder: (context, update) => CareBloodGroups(
              label: 'Requested blood group', groups: donorGroups, value: selected,
              onChanged: (value) => update(() => selected = value))),
            const CareNotice(title: 'Urgent blood needs', urgent: true,
              message: 'Contact your hospital directly for urgent blood needs.'),
            AppointmentUnavailableContent(explanation: 'Live booking access is not verified.',
              onFindDoctors: () => opened++),
          ])),
        ));
        await t.pumpAndSettle();
        expect(find.byType(ChoiceChip), findsNWidgets(8));
        expect(t.widgetList<ChoiceChip>(find.byType(ChoiceChip)).any((c) => c.selected), isFalse);
        await t.ensureVisible(find.text('O-'));
        await t.pumpAndSettle();
        await t.tap(find.text('O-'));
        await t.pumpAndSettle();
        expect(selected, 'O-');
        expect(t.widgetList<ChoiceChip>(find.byType(ChoiceChip)).where((c) => c.selected), hasLength(1));
        await t.ensureVisible(find.text('Find doctors'));
        await t.pumpAndSettle();
        await t.tap(find.text('Find doctors'));
        await t.pumpAndSettle();
        expect(opened, 1);
        expect(find.text('Appointments unavailable'), findsOneWidget);
        expect(t.takeException(), isNull);
      });
    }
  }

  test('Donor permission denial remains a failure, without exposing internal details', () {
    final message = patientDonorFailure(FirebaseException(plugin: 'cloud_firestore',
      code: 'permission-denied', message: 'internal detail'), 'Registration check');
    expect(message, contains('unavailable'));
    expect(message, contains('No result is confirmed'));
    expect(message, isNot(contains('internal detail')));
  });
}
