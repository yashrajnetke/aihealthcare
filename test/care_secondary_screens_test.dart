import 'package:aihealthcare/care_screen_components.dart';
import 'package:aihealthcare/blood_bank_finder.dart';
import 'package:aihealthcare/private_care_planner.dart';
import 'package:aihealthcare/prescription_records.dart';
import 'package:aihealthcare/health_reminders.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class TestReminder extends ReminderService {
  @override Future<DateTime?> pending() async => null;
}

void main() {
  for (final brightness in Brightness.values) {
    for (final scale in [1.0, 2.0]) {
      testWidgets('Five care screens at 320dp, ${brightness.name}, $scale text', (t) async {
        await t.binding.setSurfaceSize(const Size(320, 640));
        addTearDown(() => t.binding.setSurfaceSize(null));
        final cases = <(Widget, String)>[
          (const MedicalReportsUnavailable(), 'Reports unavailable'),
          (PrivateCarePlanner(callOverride: (name, args) async => {'plans': []}), 'Load my care plans'),
          (PrescriptionRecords(callOverride: (name, args) async => {'records': []}), 'Load my records'),
          (HealthReminders(service: TestReminder()), 'Refresh reminders'),
          (BloodBankFinder(cityLoader: (_) async => [], openExternal: (_) async => false), 'Nearby facilities map'),
        ];
        for (final entry in cases) {
          await t.pumpWidget(MaterialApp(
            key: ValueKey(entry.$2),
            theme: ThemeData(brightness: brightness),
            builder: (context, child) => MediaQuery(data: MediaQuery.of(context).copyWith(
              textScaler: TextScaler.linear(scale)), child: child!),
            home: entry.$1,
          ));
          await t.pumpAndSettle();
          await t.ensureVisible(find.text(entry.$2));
          await t.pumpAndSettle();
          expect(find.text(entry.$2).hitTestable(), findsOneWidget);
          expect(t.takeException(), isNull);
        }
      });
    }
  }
}
