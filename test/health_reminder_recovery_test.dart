import 'package:aihealthcare/health_reminders.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

class UnreadableReminder extends ReminderService {
  bool unreadable = true;
  bool failCancellation = false;
  bool remainUnreadable = false;
  int cancelCalls = 0;

  @override
  Future<DateTime?> pending() async {
    if (unreadable) throw StateError('Invalid reminder data');
    return null;
  }

  @override
  Future<void> cancel() async {
    cancelCalls++;
    if (failCancellation) throw StateError('Cancellation unavailable');
    if (!remainUnreadable) unreadable = false;
  }
}

void main() {
  Future<void> show(WidgetTester tester, UnreadableReminder service) async {
    await tester.pumpWidget(MaterialApp(home: HealthReminders(service: service)));
    await tester.pumpAndSettle();
  }

  testWidgets('unreadable reminder is never canceled automatically and can be recovered explicitly', (tester) async {
    final service = UnreadableReminder();
    await show(tester, service);
    expect(service.cancelCalls, 0);
    expect(find.text('Choose date and time'), findsNothing);
    final recover = find.text('Cancel local reminder (if any)');
    expect(recover, findsOneWidget);
    await tester.ensureVisible(recover);
    await tester.tap(recover);
    await tester.pumpAndSettle();
    expect(service.cancelCalls, 1);
    expect(find.text('No pending reminder.'), findsOneWidget);
    expect(find.text('No pending reminder remains on this device.'), findsOneWidget);
    expect(find.text('Choose date and time'), findsOneWidget);
  });

  testWidgets('failed cancellation leaves recovery available without claiming success', (tester) async {
    final service = UnreadableReminder()..failCancellation = true;
    await show(tester, service);
    final recover = find.text('Cancel local reminder (if any)');
    await tester.ensureVisible(recover);
    await tester.tap(recover);
    await tester.pumpAndSettle();
    expect(service.cancelCalls, 1);
    expect(find.text('Cancellation could not be confirmed. Refresh to check.'), findsOneWidget);
    expect(find.text('No pending reminder remains on this device.'), findsNothing);
    expect(recover, findsOneWidget);
  });

  testWidgets('unreadable state after cancellation is not treated as confirmation', (tester) async {
    final service = UnreadableReminder()..remainUnreadable = true;
    await show(tester, service);
    final recover = find.text('Cancel local reminder (if any)');
    await tester.ensureVisible(recover);
    await tester.tap(recover);
    await tester.pumpAndSettle();
    expect(service.cancelCalls, 1);
    expect(find.text('Cancellation could not be confirmed. Refresh to check.'), findsOneWidget);
    expect(find.text('No pending reminder remains on this device.'), findsNothing);
  });
}
