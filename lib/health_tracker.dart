import 'dart:io';
import 'package:flutter/material.dart';
import 'package:health/health.dart';
import 'package:permission_handler/permission_handler.dart';

/// Accept only readings whose complete time interval belongs to this query.
/// This is data integrity validation, not a clinical heart-rate assessment.
bool validHeartRateReading(num value, DateTime from, DateTime to,
    DateTime start, DateTime end) =>
    value.isFinite && value > 0 && !end.isBefore(start) &&
    !from.isBefore(start) && !to.isBefore(from) && !to.isAfter(end);

/// A query may publish only while the same foreground read is current.
/// Authorization dialogs run before begin(), so granting permission does
/// not accidentally invalidate the subsequent foreground query.
class HealthReadGuard {
  int _generation = 0;
  int begin() => ++_generation;
  void invalidate() { _generation++; }
  bool accepts(int operation, AppLifecycleState? state) =>
      operation == _generation && state == AppLifecycleState.resumed;
}

class HealthTracker extends StatefulWidget {
  const HealthTracker({super.key});
  @override
  State<HealthTracker> createState() => _HealthTrackerState();
}

class _HealthTrackerState extends State<HealthTracker> with WidgetsBindingObserver {
  final health = Health();
  bool busy = false;
  bool _consentPending = false;
  int? steps;
  double? heartRate;
  DateTime? measuredAt;
  DateTime? refreshedAt;
  String? source;
  String status = '';
  final readGuard = HealthReadGuard();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    readGuard.invalidate();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  void clearReadings() {
    steps = null;
    heartRate = null;
    measuredAt = null;
    refreshedAt = null;
    source = null;
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused || state == AppLifecycleState.hidden) {
      setState(() {
        readGuard.invalidate();
        clearReadings();
        status = 'Readings cleared while the app was inactive. Refresh to view them.';
      });
    }
  }

  Future<void> read(bool readSteps) async {
    if (busy || _consentPending) return;
    // Lock synchronously before presenting the dialog: two button callbacks
    // may arrive before the next frame disables either button.
    setState(() => _consentPending = true);
    try {
      final agreed = await showDialog<bool>(
        context: context,
        useRootNavigator: false,
        builder: (context) => AlertDialog(
          title: Text(readSteps ? 'Read your step count?' : 'Read your heart rate?'),
          content: const Text('Read today’s data from Android Health Connect on this device. It may include data synced by your wearable or entered manually. No health data is uploaded to Firebase or sent to AI.'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
            FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Allow read')),
          ],
        ),
      );
      if (agreed != true || !mounted) return;
      setState(() {
        _consentPending = false;
        busy = true;
        clearReadings();
        status = '';
      });
      if (!Platform.isAndroid) {
        throw UnsupportedError('Android only');
      }
      await health.configure();
      if (readSteps && !await Permission.activityRecognition.request().isGranted) {
        if (mounted) setState(() => status = 'Activity permission was not granted.');
        return;
      }
      final types = [readSteps ? HealthDataType.STEPS : HealthDataType.HEART_RATE];
      final permissions = [HealthDataAccess.READ];
      var granted = await health.hasPermissions(types, permissions: permissions) == true;
      if (!granted) {
        await health.requestAuthorization(types, permissions: permissions);
        granted = await health.hasPermissions(types, permissions: permissions) == true;
      }
      if (!granted) {
        if (mounted) setState(() => status = 'Health Connect read permission was not granted. Review it in Android settings.');
        return;
      }
      if (!mounted) return;
      if (WidgetsBinding.instance.lifecycleState != AppLifecycleState.resumed) {
        setState(() => status = 'Return to the app and refresh to view readings.');
        return;
      }
      final operation = readGuard.begin();
      final now = DateTime.now();
      final start = DateTime(now.year, now.month, now.day);
      if (readSteps) {
        final count = await health.getTotalStepsInInterval(start, now);
        if (!mounted || !readGuard.accepts(operation, WidgetsBinding.instance.lifecycleState)) return;
        setState(() {
          steps = count != null && count >= 0 ? count : null;
          refreshedAt = now;
          status = steps == null ? 'No valid step total was returned by Health Connect.' : '';
        });
      } else {
        final records = await health.getHealthDataFromTypes(
          types: types, startTime: start, endTime: now);
        final valid = records.where((record) {
          final value = record.value;
          return record.type == HealthDataType.HEART_RATE &&
            value is NumericHealthValue &&
            validHeartRateReading(value.numericValue, record.dateFrom,
                record.dateTo, start, now);
        }).toList()..sort((a, b) => b.dateTo.compareTo(a.dateTo));
        if (!mounted || !readGuard.accepts(operation, WidgetsBinding.instance.lifecycleState)) return;
        setState(() {
          refreshedAt = now;
          if (valid.isEmpty) {
            status = 'No heart rate records for today. Sync your wearable or health app first.';
          } else {
            final latest = valid.first;
            heartRate = (latest.value as NumericHealthValue).numericValue.toDouble();
            measuredAt = latest.dateTo;
            source = latest.sourceName;
          }
        });
      }
    } on UnsupportedError {
      if (mounted) setState(() => status = 'Health Connect is unavailable on this device. Check Android settings or install/update Health Connect.');
    } catch (_) {
      if (mounted) setState(() => status = _consentPending
          ? 'Unable to open the consent dialog. Please retry.'
          : 'Unable to read Health Connect. Check installation, sync and permissions, then retry.');
    } finally {
      if (mounted) setState(() { busy = false; _consentPending = false; });
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Health tracker')),
    body: SafeArea(child: ListView(padding: const EdgeInsets.all(24), children: [
      const Text('Health Connect', style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold)),
      const Text('Sync your compatible smartwatch or fitness app with Android Health Connect first. This is a read-only wellness view, not live medical monitoring or a direct Bluetooth pairing service.'),
      const SizedBox(height: 16),
      FilledButton.icon(onPressed: busy || _consentPending ? null : () => read(true),
        icon: const Icon(Icons.directions_walk), label: const Text('Read today’s steps')),
      OutlinedButton.icon(onPressed: busy || _consentPending ? null : () => read(false),
        icon: const Icon(Icons.favorite_outline), label: const Text('Read latest heart rate')),
      if (busy) const LinearProgressIndicator(),
      if (steps != null) ListTile(title: Text('$steps steps'), subtitle: const Text('Today’s Health Connect aggregate; may include phone and wearable data')),
      if (heartRate != null) ListTile(title: Text('${heartRate!.toStringAsFixed(1)} bpm'),
        subtitle: Text('Recorded: $measuredAt\nSource: ${source?.isNotEmpty == true ? source : "Health Connect"}')),
      if (refreshedAt != null) Text('Read at: $refreshedAt'),
      if (status.isNotEmpty) Semantics(liveRegion: true, child: Text(status)),
      TextButton(onPressed: busy || _consentPending ? null : () => setState(() { clearReadings(); status = 'Readings cleared.'; }),
        child: const Text('Clear displayed data')),
      const Text('Permissions can be revoked in Android Health Connect settings. This screen does not store or upload readings. Seek medical care for concerning symptoms regardless of displayed readings.'),
    ])),
  );
}
