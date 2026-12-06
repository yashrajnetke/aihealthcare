import 'dart:async';

import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'blood_coordination.dart';
import 'appointments.dart';

Future<Map<String, dynamic>> bloodService(
  String name,
  Map<String, dynamic> data,
) async {
  final response = await FirebaseFunctions.instanceFor(region: 'us-central1')
      .httpsCallable(name)
      .call<dynamic>(data);
  return Map<String, dynamic>.from(response.data as Map);
}

class BloodPush {
  static const deviceKey = 'aihc.bloodDeviceId.v1',
      ownerKey = 'aihc.bloodPushOwner.v1';
  static Future<void> enable(String uid) async {
    final status = await FirebaseMessaging.instance.requestPermission();
    if (status.authorizationStatus != AuthorizationStatus.authorized)
      throw StateError('Notifications disabled');
    final token = await FirebaseMessaging.instance.getToken();
    if (token == null) throw StateError('Missing token');
    final p = await SharedPreferences.getInstance();
    final device = p.getString(deviceKey) ?? newBloodRequestId();
    await p.setString(deviceKey, device);
    if (FirebaseAuth.instance.currentUser?.uid != uid)
      throw StateError('Session changed');
    await bloodService('setBloodPushV1', {
      'enabled': true,
      'consent': true,
      'installation': device,
      'token': token,
    });
    await p.setString(ownerKey, uid);
  }

  static Future<void> disable(String uid) async {
    if (FirebaseAuth.instance.currentUser?.uid != uid) return;
    await bloodService('setBloodPushV1', {'enabled': false});
    final p = await SharedPreferences.getInstance();
    if (p.getString(ownerKey) == uid) await p.remove(ownerKey);
    await FirebaseMessaging.instance.deleteToken();
  }

  static Future<void> detach(String uid) async {
    final p = await SharedPreferences.getInstance();
    if (p.getString(ownerKey) != uid) return;
    // Invalidate the installation even when the server cannot be reached.
    await p.remove(ownerKey);
    await FirebaseMessaging.instance.deleteToken().timeout(
      const Duration(seconds: 4),
    );
  }

  static Future<void> refresh(String token, String uid) async {
    final p = await SharedPreferences.getInstance();
    if (p.getString(ownerKey) != uid ||
        FirebaseAuth.instance.currentUser?.uid != uid)
      return;
    await bloodService('setBloodPushV1', {
      'refresh': true,
      'installation': p.getString(deviceKey),
      'token': token,
    });
  }
}

// Only mounted inside the signed-in navigator. A notification never carries
// patient details and navigating always uses the currently authenticated account.
class BloodPushSession extends StatefulWidget {
  const BloodPushSession({
    super.key,
    required this.child,
    required this.destination,
  });
  final Widget child;
  final Widget Function(bool inbox) destination;
  @override
  State<BloodPushSession> createState() => _BloodPushSessionState();
}

class _BloodPushSessionState extends State<BloodPushSession> {
  final subs = <StreamSubscription<dynamic>>[];
  late final uid = FirebaseAuth.instance.currentUser?.uid;
  @override
  void initState() {
    super.initState();
    start();
  }

  bool get active =>
      mounted && uid != null && FirebaseAuth.instance.currentUser?.uid == uid;
  Future<void> start() async {
    try {
      if (!active) return;
      subs.add(FirebaseMessaging.onMessageOpenedApp.listen(open));
      subs.add(
        FirebaseMessaging.onMessage.listen((m) {
          if (!active ||
              ![
                'bloodInbox',
                'bloodRequests',
                'donationAppointments',
              ].contains(m.data['screen']))
            return;
          ScaffoldMessenger.maybeOf(context)?.showSnackBar(
            SnackBar(
              content: const Text('Blood coordination update'),
              action: SnackBarAction(label: 'Open', onPressed: () => open(m)),
            ),
          );
        }),
      );
      subs.add(
        FirebaseMessaging.instance.onTokenRefresh.listen((t) async {
          try {
            if (active) await BloodPush.refresh(t, uid!);
          } catch (_) {}
        }, onError: (_) {}),
      );
      final initial = await FirebaseMessaging.instance.getInitialMessage();
      if (initial != null && active)
        WidgetsBinding.instance.addPostFrameCallback((_) => open(initial));
      final p = await SharedPreferences.getInstance();
      if (active && p.getString(BloodPush.ownerKey) == uid) {
        final t = await FirebaseMessaging.instance.getToken();
        if (active && t != null) await BloodPush.refresh(t, uid!);
      }
    } catch (_) {
      /* The inbox remains available without push. */
    }
  }

  void open(RemoteMessage m) {
    if (!active ||
        ![
          'bloodInbox',
          'bloodRequests',
          'donationAppointments',
        ].contains(m.data['screen']))
      return;
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => m.data['screen'] == 'donationAppointments'
            ? const Appointments(donation: true)
            : widget.destination(m.data['screen'] == 'bloodInbox'),
      ),
    );
  }

  @override
  void dispose() {
    for (final sub in subs) {
      sub.cancel();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
