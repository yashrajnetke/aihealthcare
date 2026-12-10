import 'package:aihealthcare/health_reminders.dart';
import 'package:aihealthcare/reminder_backup.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class DeviceReminder extends ReminderService {
  DeviceReminder([this.when]);
  DateTime? when;
  int schedules = 0;
  int cancellations = 0;
  @override
  Future<DateTime?> pending() async => when;
  @override
  Future<void> schedule(DateTime at) async {
    schedules++;
    when = at;
  }

  @override
  Future<void> cancel() async {
    cancellations++;
    when = null;
  }
}

class AccountBackup implements ReminderBackup {
  AccountBackup([this.when]);
  DateTime? when;
  bool signedIn = true;
  int writes = 0;
  int removals = 0;

  @override
  bool get available => signedIn;
  @override
  Future<DateTime?> read() async => when;
  @override
  Future<void> save(DateTime at) async {
    writes++;
    when = at;
  }

  @override
  Future<void> remove() async {
    removals++;
    when = null;
  }
}

void main() {
  Future<void> open(
    WidgetTester tester,
    DeviceReminder device,
    AccountBackup account,
  ) async {
    await tester.binding.setSurfaceSize(const Size(800, 1200));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      MaterialApp(
        home: HealthReminders(service: device, backup: account),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> tap(WidgetTester tester, String label) async {
    final target = find.text(label);
    await tester.ensureVisible(target);
    await tester.tap(target);
    await tester.pumpAndSettle();
  }

  testWidgets(
    'existing reminder is backed up only after explicit confirmation',
    (tester) async {
      final current = DateTime.now().add(const Duration(hours: 2));
      final device = DeviceReminder(current);
      final account = AccountBackup();
      await open(tester, device, account);
      expect(account.writes, 0);
      await tap(tester, 'Back up reminder time');
      await tap(tester, 'Cancel');
      expect(account.writes, 0);
      await tap(tester, 'Back up reminder time');
      await tap(tester, 'Back up');
      expect(account.writes, 1);
      expect(account.when, current);
      expect(device.when, current);
      expect(device.schedules, 0);
    },
  );

  testWidgets(
    'loading a time does not arm a notification until the user chooses Schedule',
    (tester) async {
      final future = DateTime.now().add(const Duration(hours: 4));
      final device = DeviceReminder();
      final account = AccountBackup(future);
      await open(tester, device, account);
      await tap(tester, 'Load backed-up time');
      expect(device.schedules, 0);
      expect(
        find.text(
          'Time loaded. Tap Schedule or Replace to apply it on this device.',
        ),
        findsOneWidget,
      );
      await tap(tester, 'Schedule reminder');
      expect(device.schedules, 1);
      expect(device.when, future);
      expect(account.writes, 0);
    },
  );

  testWidgets('a past backup cannot schedule a reminder', (tester) async {
    final device = DeviceReminder();
    final account = AccountBackup(
      DateTime.now().subtract(const Duration(hours: 1)),
    );
    await open(tester, device, account);
    await tap(tester, 'Load backed-up time');
    expect(device.schedules, 0);
    expect(
      find.text('This backup is no longer schedulable. Choose a new time.'),
      findsOneWidget,
    );
    expect(
      tester
          .widget<FilledButton>(
            find.widgetWithText(FilledButton, 'Schedule reminder'),
          )
          .onPressed,
      isNull,
    );
  });

  testWidgets('account backup deletion leaves the local reminder scheduled', (
    tester,
  ) async {
    final current = DateTime.now().add(const Duration(hours: 1));
    final device = DeviceReminder(current);
    final account = AccountBackup(current);
    await open(tester, device, account);
    await tap(tester, 'Delete account backup');
    await tap(tester, 'Delete backup');
    expect(account.removals, 1);
    expect(account.when, isNull);
    expect(device.when, current);
    expect(device.cancellations, 0);
  });
}
