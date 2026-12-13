import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'action_feedback.dart';
import 'care_screen_components.dart';
import 'dashboard_motion_icon.dart';

import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import 'reminder_backup.dart';

const reminderId = 8101;

bool validReminderTime(DateTime chosen, DateTime now) =>
    !chosen.isBefore(now.add(const Duration(minutes: 1))) &&
    !chosen.isAfter(now.add(const Duration(days: 365)));

DateTime? parseReminderPayload(String? payload) {
  if (payload == null || !payload.startsWith('local-reminder-v1:')) return null;
  final encoded = payload.substring('local-reminder-v1:'.length);
  final parsed = DateTime.tryParse(encoded);
  // The scheduler writes canonical UTC ISO-8601. Reject ambiguous local times
  // and overflow dates that DateTime.tryParse would silently normalize.
  if (parsed == null || !parsed.isUtc || parsed.toIso8601String() != encoded) {
    return null;
  }
  return parsed.toLocal();
}

// Generic device-level reminders contain no medicine, diagnosis, UID or patient information.
class ReminderService {
  final FlutterLocalNotificationsPlugin plugin = FlutterLocalNotificationsPlugin();
  Future<void>? initialization;

  Future<void> initialize() async {
    if (kIsWeb || defaultTargetPlatform != TargetPlatform.android) {
      throw UnsupportedError('Android reminders only');
    }
    try {
      await (initialization ??= setup());
    } catch (_) {
      initialization = null;
      rethrow;
    }
  }

  Future<void> setup() async {
    tzdata.initializeTimeZones();
    final result = await plugin.initialize(
      const InitializationSettings(android: AndroidInitializationSettings('ic_health_reminder')),
    );
    if (result != true) throw StateError('Notification initialization failed');
  }

  Future<DateTime?> pending() async {
    await initialize();
    final requests = await plugin.pendingNotificationRequests();
    for (final request in requests) {
      if (request.id == reminderId) {
        final at = parseReminderPayload(request.payload);
        if (at == null) throw StateError('Invalid reminder data');
        return at;
      }
    }
    return null;
  }

  Future<void> schedule(DateTime at) async {
    await initialize();
    if (!validReminderTime(at, DateTime.now())) throw ArgumentError('Invalid reminder time');
    final android = plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
    if (android == null) throw UnsupportedError('Android notification service unavailable');
    if (await android.areNotificationsEnabled() != true) {
      if (await android.requestNotificationsPermission() != true ||
          await android.areNotificationsEnabled() != true) {
        throw StateError('Notifications not allowed');
      }
    }
    if (!validReminderTime(at, DateTime.now())) throw ArgumentError('Time changed during permission request');
    await plugin.zonedSchedule(
      reminderId, 'Health reminder', 'You set a personal reminder. Check your plans.',
      tz.TZDateTime.from(at, tz.UTC),
      const NotificationDetails(android: AndroidNotificationDetails(
        'personal_reminders_v1', 'Personal reminders',
        channelDescription: 'User-requested reminders without medical details',
        visibility: NotificationVisibility.private,
      )),
      androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      payload: 'local-reminder-v1:${at.toUtc().toIso8601String()}',
    );
  }

  Future<void> cancel() async {
    await initialize();
    await plugin.cancel(reminderId);
  }
}

class HealthReminders extends StatefulWidget {
  const HealthReminders({super.key, this.service, this.backup});
  final ReminderService? service;
  final ReminderBackup? backup;
  @override
  State<HealthReminders> createState() => _HealthRemindersState();
}

class _HealthRemindersState extends State<HealthReminders> with WidgetsBindingObserver {
  late final ReminderService service = widget.service ?? ReminderService();
  DateTime? selected;
  DateTime? scheduled;
  bool selectedFromBackup = false;
  bool busy = false;
  bool loaded = false;
  String message = '';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    refresh();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && !busy) refresh();
  }

  Future<void> refresh() async {
    if (busy) return;
    setState(() { busy = true; loaded = false; message = ''; });
    try {
      final at = await service.pending();
      if (mounted) setState(() { scheduled = at; loaded = true; });
    } catch (_) {
      if (mounted) setState(() => message = 'Unable to read Android reminders. Retry or review device notification settings.');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> chooseTime() async {
    final now = DateTime.now();
    final day = await showDatePicker(context: context, useRootNavigator: false,
      initialDate: selected != null && !selected!.isBefore(now) ? selected! : now,
      firstDate: DateUtils.dateOnly(now),
      lastDate: DateUtils.dateOnly(now.add(const Duration(days: 365))));
    if (day == null || !mounted) return;
    final time = await showTimePicker(context: context, useRootNavigator: false,
      initialTime: TimeOfDay.fromDateTime(selected ?? now.add(const Duration(minutes: 5))));
    if (time == null || !mounted || busy) return;
    final at = DateTime(day.year, day.month, day.day, time.hour, time.minute);
    if (at.hour != time.hour || at.minute != time.minute) {
      setState(() => message = 'This local time is unavailable. Choose a different time.');
      return;
    }
    if (!validReminderTime(at, DateTime.now())) {
      setState(() => message = 'Choose a time at least one minute ahead and within one year.');
      return;
    }
    setState(() { selected = at; selectedFromBackup = false; message = ''; });
  }

  Future<void> save() async {
    final at = selected;
    if (busy || !loaded || at == null) return;
    if (selectedFromBackup && widget.backup?.available != true) {
      setState(() { selected = null; selectedFromBackup = false; message = 'The backup account changed. Choose a new time.'; });
      return;
    }
    if (!validReminderTime(at, DateTime.now())) {
      setState(() => message = 'Choose a new future time.'); return;
    }
    setState(() { busy = true; message = ''; });
    try {
      await service.schedule(at);
      final pending = await service.pending();
      if (pending == null || pending.toUtc() != at.toUtc()) {
        throw StateError('Schedule not confirmed');
      }
      if (mounted) setState(() { scheduled = pending; selected = null; selectedFromBackup = false; message = 'Reminder scheduled on this device. Delivery time is approximate.'; });
    } catch (_) {
      if (mounted) setState(() { loaded = false; message = 'Scheduling could not be confirmed. Check notification permissions and refresh.'; });
    } finally {
      if (mounted) { setState(() => busy = false); showActionFeedback(context, message); }
    }
  }

  Future<void> remove() async {
    if (busy) return;
    final recovering = !loaded;
    setState(() { busy = true; message = ''; });
    try {
      await service.cancel();
      if (await service.pending() != null) throw StateError('Cancellation not confirmed');
      if (mounted) setState(() { scheduled = null; loaded = true; message = recovering ? 'No pending reminder remains on this device.' : 'Reminder canceled.'; });
    } catch (_) {
      if (mounted) setState(() { loaded = false; message = 'Cancellation could not be confirmed. Refresh to check.'; });
    } finally {
      if (mounted) { setState(() => busy = false); showActionFeedback(context, message); }
    }
  }

  Future<void> saveBackup() async {
    final backup = widget.backup;
    final when = scheduled;
    if (busy || !loaded || when == null || backup == null ||
        !backup.available || !validReminderTime(when, DateTime.now())) return;
    final confirm = await showDialog<bool>(
      context: context,
      useRootNavigator: false,
      builder: (context) => AlertDialog(
        title: const Text('Back up this reminder time?'),
        content: const Text('Only the date and time go to your Firebase account. This replaces any previous backup and will not send or schedule any notification on another device.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Back up')),
        ],
      ),
    );
    if (!mounted || confirm != true || busy || !backup.available ||
        scheduled != when || !validReminderTime(when, DateTime.now())) return;
    setState(() { busy = true; message = ''; });
    try {
      await backup.save(when);
      if (mounted && backup.available) setState(() => message = 'Account backup saved. The device reminder is unchanged.');
    } catch (_) {
      if (mounted) setState(() => message = 'Account backup not confirmed. Check your connection and verified account.');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> loadBackup() async {
    final backup = widget.backup;
    if (busy || !loaded || backup == null || !backup.available) return;
    setState(() { busy = true; message = ''; });
    try {
      final at = await backup.read();
      if (!mounted || !backup.available) return;
      setState(() {
        if (at == null) {
          message = 'No account backup found.';
        } else if (!validReminderTime(at, DateTime.now())) {
          message = 'This backup is no longer schedulable. Choose a new time.';
        } else {
          selected = at;
          selectedFromBackup = true;
          message = 'Time loaded. Tap Schedule or Replace to apply it on this device.';
        }
      });
    } catch (_) {
      if (mounted) setState(() => message = 'Could not load the account backup. Local reminders are unchanged.');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> deleteBackup() async {
    final backup = widget.backup;
    if (busy || backup == null || !backup.available) return;
    final confirm = await showDialog<bool>(
      context: context,
      useRootNavigator: false,
      builder: (context) => AlertDialog(
        title: const Text('Delete account reminder backup?'),
        content: const Text('Notifications already scheduled on your devices are not affected.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Back')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Delete backup')),
        ],
      ),
    );
    if (!mounted || confirm != true || busy || !backup.available) return;
    setState(() { busy = true; message = ''; });
    try {
      await backup.remove();
      if (mounted && backup.available) setState(() {
        if (selectedFromBackup) { selected = null; selectedFromBackup = false; }
        message = 'Account backup removed. Local reminders are unchanged.';
      });
    } catch (_) {
      if (mounted) setState(() => message = 'Backup deletion could not be confirmed.');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  String format(DateTime value) => '${MaterialLocalizations.of(context).formatMediumDate(value)} · ${TimeOfDay.fromDateTime(value).format(context)}';

  @override
  Widget build(BuildContext context) => CareScreen(title: 'Health reminders', children: [
      const CareBanner(eyebrow: 'EVERYDAY WELLNESS', title: 'Stay on track', description: 'Manage your personal reminder.', icon: Icons.notifications_active_outlined),
      const SizedBox(height:14),
      const CareNotice(title: 'Reminder information', message: 'Set one optional general reminder on this device. It may remain scheduled after sign-out. Notifications and backups include no medicine names or clinical details. Android may delay delivery; do not rely on this for essential medicines or emergencies.'),
      const SizedBox(height: 16),
      if (loaded) Card(child: Padding(padding: const EdgeInsets.all(20), child: Column(children: [
        DashboardMotionIcon(scheduled == null ? Icons.notifications_none : Icons.notifications_active_outlined, size:38),
        const SizedBox(height:10),
        Text(scheduled == null ? 'No pending reminder.' : 'Pending: ${format(scheduled!)}', textAlign: TextAlign.center),
        if(scheduled == null) const Text('Choose a date and time to get started.', textAlign: TextAlign.center),
      ]))),
      if (loaded && scheduled != null) OutlinedButton(onPressed: busy ? null : remove, child: const Text('Cancel reminder')),
      if (!loaded && !busy) ...[
        const Text('If an existing reminder cannot be read, you can explicitly cancel this app’s local reminder. This will not cancel other apps’ notifications.'),
        OutlinedButton(onPressed: remove, child: const Text('Cancel local reminder (if any)')),
      ],
      if (loaded) ...[
        const SizedBox(height:16),
        const CareSectionTitle('Schedule your reminder'),
        const SizedBox(height:10),
        OutlinedButton.icon(onPressed: busy ? null : chooseTime, icon: const DashboardMotionIcon(Icons.schedule),
          label: Text(selected == null || (selectedFromBackup && widget.backup?.available != true)
              ? 'Choose date and time' : format(selected!))),
        const SizedBox(height:10),
        FilledButton(onPressed: busy || selected == null ||
            (selectedFromBackup && widget.backup?.available != true) ? null : save,
          child: Text(scheduled == null ? 'Schedule reminder' : 'Replace reminder')),
      ],
      if (widget.backup?.available == true) ...[
        const Divider(),
        const Text('Optional account backup'),
        const Text('Back up only a date and time. Loading it on another phone does not schedule a notification.'),
        OutlinedButton(onPressed: busy || !loaded || scheduled == null ? null : saveBackup,
          child: const Text('Back up reminder time')),
        OutlinedButton(onPressed: busy || !loaded ? null : loadBackup,
          child: const Text('Load backed-up time')),
        TextButton(onPressed: busy ? null : deleteBackup, child: const Text('Delete account backup')),
      ],
      if (busy) const LinearProgressIndicator(),
      if (message.isNotEmpty) Semantics(liveRegion: true, child: Text(message)),
      TextButton(onPressed: busy ? null : refresh, child: const Text('Refresh reminders')),
      const CareNotice(title: 'Notification settings', message: 'To stop notifications completely, use Android application notification settings. No emergency alerts are sent by this feature.'),
    ],
  );
}
