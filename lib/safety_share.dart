import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'care_screen_components.dart';
import 'dashboard_motion_icon.dart';
import 'package:flutter/services.dart';
import 'package:geolocator/geolocator.dart';
import 'package:url_launcher/url_launcher.dart';

import 'blood_coordination.dart' show bloodId;

class SafetyShare extends StatefulWidget {
  const SafetyShare({super.key});
  @override
  State<SafetyShare> createState() => _SafetyShareState();
}

class _SafetyShareState extends State<SafetyShare> with WidgetsBindingObserver {
  final input = TextEditingController();
  late final uid = FirebaseAuth.instance.currentUser?.uid;
  bool get active =>
      mounted && uid != null && FirebaseAuth.instance.currentUser?.uid == uid;
  late final shares = FirebaseFirestore.instance.collection('safetySharesV1');
  Timer? timer;
  bool sending = false, busy = false;
  int generation = 0;
  DateTime? expires;
  String status = '';
  Map<String, dynamic>? viewed;
  String? viewerQuery;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.detached) {
      if (sending || busy || viewerQuery != null) stop();
    }
  }

  void localStop() {
    timer?.cancel();
    generation++;
    sending = false;
    viewerQuery = null;
    viewed = null;
  }

  Future<void> stop() async {
    final wasSending = sending;
    localStop();
    if (active)
      setState(() {
        busy = false;
        status = 'Location updates stopped.';
      });
    try {
      if (wasSending && active)
        await shares.doc(uid).delete().timeout(const Duration(seconds: 5));
    } catch (_) {
      if (active)
        setState(
          () => status = 'Updates stopped. The last shared fix expires at the original end time.',
        );
    }
  }

  @override
  void dispose() {
    if (sending &&
        uid != null &&
        FirebaseAuth.instance.currentUser?.uid == uid) {
      unawaited(shares.doc(uid).delete().catchError((_) {}));
    }
    localStop();
    WidgetsBinding.instance.removeObserver(this);
    input.dispose();
    super.dispose();
  }

  Future<void> start() async {
    final viewer = input.text.trim();
    if (!bloodId(viewer) || viewer == uid) {
      setState(
        () => status = 'Paste the sharing ID of a different, trusted account.',
      );
      return;
    }
    final ok = await showDialog<bool>(
      context: context,
      useRootNavigator: false,
      builder: (c) => AlertDialog(
        title: const Text('Share your live location?'),
        content: Text(
          'Account $viewer can see your precise location for up to 15 minutes while this page is open. Share your own ID with this contact privately so they can view it.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: const Text('Back'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(c, true),
            child: const Text('Start sharing'),
          ),
        ],
      ),
    );
    if (ok != true || !active) return;
    final gen = ++generation;
    setState(() {
      busy = true;
      status = 'Getting location…';
    });
    try {
      var permit = await Geolocator.checkPermission();
      if (permit == LocationPermission.denied)
        permit = await Geolocator.requestPermission();
      if (![
        LocationPermission.always,
        LocationPermission.whileInUse,
      ].contains(permit))
        throw StateError('Location permission unavailable');
      final pos = await fix();
      if (!active || gen != generation) return;
      expires = DateTime.now().add(const Duration(minutes: 15));
      // Remove an expired or interrupted previous share before starting a new one.
      await shares.doc(uid).delete();
      if (!active || gen != generation) return;
      sending = true;
      await shares.doc(uid).set({
        'viewer': viewer,
        'lat': pos.latitude,
        'lng': pos.longitude,
        'startedAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
        'expiresAt': Timestamp.fromDate(expires!),
      });
      if (!active || gen != generation) return;
      setState(
        () => status =
            'Sharing until ${TimeOfDay.fromDateTime(expires!).format(context)}. Keep this page open.',
      );
      timer = Timer.periodic(const Duration(seconds: 12), (_) => tick());
    } catch (_) {
      if (active && gen == generation) {
        await stop();
        if (active)
          setState(
            () => status = 'Sharing could not start. Verify your account, GPS and connection.',
          );
      }
    } finally {
      if (active && gen == generation) setState(() => busy = false);
    }
  }

  Future<Position> fix() => Geolocator.getCurrentPosition(
    locationSettings: const LocationSettings(
      accuracy: LocationAccuracy.high,
      timeLimit: Duration(seconds: 10),
    ),
  );
  Future<void> tick() async {
    if (!active || busy) return;
    if (expires != null && !DateTime.now().isBefore(expires!)) {
      await stop();
      return;
    }
    final gen = generation;
    busy = true;
    try {
      if (sending) {
        final p = await fix();
        if (!active || gen != generation) return;
        await shares.doc(uid).update({
          'lat': p.latitude,
          'lng': p.longitude,
          'updatedAt': FieldValue.serverTimestamp(),
        });
      } else if (viewerQuery != null) {
        final s = await shares
            .doc(viewerQuery)
            .get(const GetOptions(source: Source.server));
        if (!active || gen != generation) return;
        final d = s.data();
        if (d == null || d['viewer'] != uid) throw StateError('Unavailable');
        final end = (d['expiresAt'] as Timestamp).toDate();
        if (!DateTime.now().isBefore(end)) throw StateError('Expired');
        setState(() {
          viewed = d;
          expires = end;
          status = 'Viewing the latest shared location.';
        });
      }
    } catch (_) {
      if (active && gen == generation) {
        await stop();
        if (active)
          setState(
            () => status = 'No current shared location. The session may have ended or the connection was lost.',
          );
      }
    } finally {
      if (active && gen == generation) setState(() => busy = false);
    }
  }

  Future<void> view() async {
    final id = input.text.trim();
    if (!bloodId(id) || id == uid) {
      setState(() => status = 'Enter the other person’s sharing ID.');
      return;
    }
    setState(() {
      viewerQuery = id;
      expires = null;
    });
    await tick();
    if (active && viewerQuery != null)
      timer = Timer.periodic(const Duration(seconds: 12), (_) => tick());
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Trusted contact location')),
    body: SafeArea(
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const CareBanner(eyebrow:'TRUSTED CONTACTS',title:'Share your location',description:'Share a time-limited location with someone you trust.',icon:Icons.share_location),
        const SizedBox(height:14),
        const CareNotice(title:'Private sharing',message:'This does not alert emergency services. Exchange sharing IDs privately with someone you trust.'),
        const SizedBox(height:14),
          const CareSectionTitle('Your sharing ID'),
          const SizedBox(height:8),
          SelectableText('My sharing ID: ${uid ?? 'Sign in required'}'),
          TextButton(
            onPressed: uid == null
                ? null
                : () async {
                    await Clipboard.setData(ClipboardData(text: uid!));
                    if (active) setState(() => status = 'Sharing ID copied.');
                  },
            child: const Text('Copy my sharing ID'),
          ),
          TextField(
            controller: input,
            enabled: !busy && !sending && viewerQuery == null,
            decoration: const InputDecoration(
              labelText: 'Trusted contact’s sharing ID',prefixIcon:DashboardMotionIcon(Icons.person_outline),
            ),
          ),
          const SizedBox(height:12),
          if (!sending && viewerQuery == null) ...[
            FilledButton(
              onPressed: busy ? null : start,
              child: const Text('Share my location for 15 minutes'),
            ),
            const SizedBox(height:10),
            OutlinedButton(
              onPressed: busy ? null : view,
              child: const Text('View location shared with me'),
            ),
          ] else
            FilledButton(onPressed: stop, child: const Text('Stop')),
          if (viewed != null) ...[
            Text(
              'Last fix: ${(viewed!['updatedAt'] as Timestamp).toDate().toLocal()}',
            ),
            OutlinedButton(
              onPressed: () async {
                final d = viewed;
                if (d == null ||
                    expires == null ||
                    !DateTime.now().isBefore(expires!))
                  return;
                try {
                  final ok = await launchUrl(
                    Uri.https('www.google.com', '/maps/search/', {
                      'api': '1',
                      'query': "${d['lat']},${d['lng']}",
                    }),
                    mode: LaunchMode.externalApplication,
                  );
                  if (!ok && active)
                    setState(() => status = 'Maps could not open.');
                } catch (_) {
                  if (active) setState(() => status = 'Maps could not open.');
                }
              },
              child: const Text('Open this fix in Google Maps'),
            ),
          ],
          if (status.isNotEmpty)
            Semantics(liveRegion: true, child: Text(status)),
        ],
      ),
    ),
  );
}
