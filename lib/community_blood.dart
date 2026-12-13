import 'dart:async';

import 'package:flutter/material.dart';
import 'care_screen_components.dart';
import 'dashboard_motion_icon.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:url_launcher/url_launcher.dart';

import 'blood_requests.dart' show bloodRequestSmsUri;
import 'blood_coordination.dart';
import 'blood_push.dart';
import 'donor_city.dart';
import 'location_field.dart';

String bloodRequestProgress(Map<String, dynamic> row, int now) {
  if (row['state'] == 'closed') return 'Closed by requester';
  if (now >= (row['expiresMs'] as int)) return 'Expired';
  if (row['matching'] == 'pending') return 'Finding volunteers…';
  if (row['invited'] == 0)
    return 'No matching volunteers were invited. Contact the blood bank directly.';
  return '${row['invited']} invited · ${row['accepted']} accepted · ${row['declined']} declined';
}

class CommunityBlood extends StatefulWidget {
  const CommunityBlood({super.key, this.inbox = false, this.draft});
  final Map<String, dynamic>? draft;
  final bool inbox;
  @override
  State<CommunityBlood> createState() => _CommunityBloodState();
}

class _CommunityBloodState extends State<CommunityBlood> {
  late final uid = FirebaseAuth.instance.currentUser?.uid;
  bool get active =>
      mounted && uid != null && FirebaseAuth.instance.currentUser?.uid == uid;
  final city = TextEditingController(),
      units = TextEditingController(text: '1');
  String? facility, group;
  String urgency = 'urgent', status = '';
  List<Map<String, dynamic>> facilities = [];
  bool busy = false, enabled = false, push = false, settingsLoaded = false;
  String? attemptId, attemptDetails;
  Timer? clock;
  late final feed = FirebaseFirestore.instance
      .collection('users')
      .doc(uid)
      .collection(widget.inbox ? 'bloodInvitationsV1' : 'communityRequestsV1')
      .orderBy('createdMs', descending: true)
      .limit(40)
      .snapshots(includeMetadataChanges: true);
  @override
  void initState() {
    super.initState();
    clock = Timer.periodic(const Duration(seconds: 20), (_) {
      if (active) setState(() {});
    });
    if (uid != null) loadSettings();
    final draft = widget.draft;
    if (draft != null) {
      city.text = draft['cityKey'] as String;
      group = draft['bloodGroup'] as String;
      units.text = draft['units'].toString();
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (active) search();
      });
    }
  }

  @override
  void dispose() {
    clock?.cancel();
    city.dispose();
    units.dispose();
    super.dispose();
  }

  Future<void> loadSettings() async {
    try {
      final x = await bloodService('getBloodAlertsV1', {});
      if (active)
        setState(() {
          enabled = x['enabled'] == true;
          push = x['push'] == true;
          settingsLoaded = true;
        });
    } catch (_) {
      if (active)
        setState(
          () => status =
              'Could not load alert settings. Verify your account and retry.',
        );
    }
  }

  Future<bool> confirm(String title, String body) async =>
      await showDialog<bool>(
        context: context,
        useRootNavigator: false,
        builder: (c) => AlertDialog(
          title: Text(title),
          content: Text(body),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(c, false),
              child: const Text('Back'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(c, true),
              child: const Text('Confirm'),
            ),
          ],
        ),
      ) ==
      true;
  Future<void> run(Future<String> Function() task) async {
    if (busy || !active) return;
    setState(() {
      busy = true;
      status = '';
    });
    try {
      final msg = await task();
      if (active) setState(() => status = msg);
    } catch (e) {
      if (active)
        setState(
          () => status = switch (e) {
            FirebaseFunctionsException(code: 'permission-denied') =>
              'Verify your email and sign in again.',
            FirebaseFunctionsException(code: 'resource-exhausted') =>
              'Please wait at least 30 minutes between blood requests.',
            FirebaseFunctionsException(code: 'failed-precondition') => 'Action unavailable. Check the request status, donor listing and donation history.',
            _ => 'Action could not be confirmed. Check your connection or device notification settings and try again.',
          },
        );
    } finally {
      if (active) setState(() => busy = false);
    }
  }

  Future<void> search() async {
    final key = resolvedDonorCityKey(city.text);
    if (key == null) {
      setState(
        () => status =
            'Enter the full city name. For Aurangabad, include the state.',
      );
      return;
    }
    await run(() async {
      final result = await bloodService('listBloodFacilitiesV1', {'city': key});
      final rows = (result['facilities'] as List)
          .map((r) => Map<String, dynamic>.from(r as Map))
          .toList();
      if (active)
        setState(() {
          facilities = rows;
          final name = (widget.draft?['hospital'] as String?)
              ?.trim()
              .toLowerCase();
          final matched = rows
              .where((r) => (r['name'] as String).trim().toLowerCase() == name)
              .toList();
          facility = matched.length == 1
              ? matched.single['id'] as String
              : null;
        });
      return rows.isEmpty
          ? 'No registered facility found in this city. Contact the blood bank directly.'
          : 'Select the treating facility.';
    });
  }

  Future<void> submit() async {
    final n = bloodUnits(units.text);
    if (n == null || facility == null || group == null) {
      setState(() => status = 'Select a facility, blood group and 1–20 units.');
      return;
    }
    final name = facilities.firstWhere((v) => v['id'] == facility)['name'];
    if (!await confirm(
          'Invite matching volunteers?',
          '$name · $group · $n unit(s) · $urgency. Share these details with matching volunteers for 24 hours? Do not wait for a response in an emergency.',
        ) ||
        !active)
      return;
    final fingerprint = '$facility/$group/$n/$urgency';
    if (attemptDetails != fingerprint) {
      attemptId = newBloodRequestId();
      attemptDetails = fingerprint;
    }
    await run(() async {
      final r = await bloodService('createCommunityBloodV1', {
        'requestId': attemptId,
        'facilityId': facility,
        'group': group,
        'units': n,
        'urgency': urgency,
        'consent': true,
      });
      if (r['id'] != attemptId) throw StateError('Unconfirmed');
      attemptId = null;
      attemptDetails = null;
      return 'Request recorded. Track invitations and responses below.';
    });
  }

  Future<void> toggle(bool device) async {
    final on = device ? push : enabled;
    if (!on &&
        !await confirm(
          device
              ? 'Enable device notifications?'
              : 'Receive volunteer invitations?',
          device
              ? 'A generic update may appear on this device’s lock screen. This device replaces the previous device for your account.'
              : 'Use your current donor directory city, group and recorded donation history to match requests. The requester sees response counts. You can turn invitations off anytime.',
        ))
      return;
    if (!active) return;
    await run(() async {
      if (device) {
        if (on) {
          await BloodPush.disable(uid!);
        } else {
          await BloodPush.enable(uid!);
        }
      } else {
        await bloodService('setBloodAlertsV1', {
          'enabled': !on,
          'consent': !on,
        });
      }
      await loadSettings();
      return 'Settings updated.';
    });
  }

  Future<void> respond(String id, String state) async {
    if (!await confirm(
          state == 'accepted'
              ? 'Offer to volunteer?'
              : 'Decline this invitation?',
          state == 'accepted'
              ? 'Contact the listed blood bank and confirm their requirement. Only their staff can assess eligibility or confirm a donation.'
              : 'The requester will see the updated response count.',
        ) ||
        !active)
      return;
    await run(() async {
      await bloodService('respondCommunityBloodV1', {
        'inviteId': id,
        'state': state,
      });
      return 'Response recorded.';
    });
  }

  Widget rowCard(String id, Map<String, dynamic> r) {
    final now = DateTime.now().millisecondsSinceEpoch;
    final open =
        r['closed'] != true &&
        r['state'] != 'closed' &&
        now < (r['expiresMs'] as int);
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '${r['hospital']} · ${r['cityKey']}',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            Text(
              '${r['group']} · ${r['units']} unit(s) · ${r['urgency']} · recipient-reported',
            ),
            if (widget.inbox) ...[
              Text(open ? 'Your response: ${r['state']}' : 'Closed or expired'),
              if (open && r['state'] != 'accepted')
                TextButton(
                  onPressed: busy ? null : () => respond(id, 'accepted'),
                  child: const Text('Accept invitation'),
                ),
              if (open && r['state'] != 'declined')
                TextButton(
                  onPressed: busy ? null : () => respond(id, 'declined'),
                  child: Text(
                    r['state'] == 'accepted' ? 'Withdraw offer' : 'Decline',
                  ),
                ),
            ] else ...[
              Text(bloodRequestProgress(r, now)),
              if (open)
                Text(
                  'Open for ${((now - (r['createdMs'] as int)) ~/ 60000).clamp(0, 1440)} minutes',
                ),
              if (r['matching'] == 'limited')
                const Text('A limited group of volunteers was checked.'),
              if (open &&
                  r['accepted'] == 0 &&
                  now - (r['createdMs'] as int) >= 180000)
                TextButton(
                  onPressed: busy
                      ? null
                      : () => run(() async {
                          final ok = await launchUrl(
                            bloodRequestSmsUri(
                              'Blood request (unverified): ${r['hospital']}, ${r['cityKey']}, ${r['group']}, ${r['units']} unit(s). Please confirm directly with the facility.',
                            ),
                            mode: LaunchMode.externalApplication,
                          );
                          return ok
                              ? 'Review the details and choose a trusted recipient in Messages.'
                              : 'Could not open Messages.';
                        }),
                  child: const Text('Prepare a text message'),
                ),
              if (open)
                TextButton(
                  onPressed: busy
                      ? null
                      : () async {
                          if (await confirm(
                                'Close this request?',
                                'Volunteers will no longer be able to accept.',
                              ) &&
                              active) {
                            await run(() async {
                              await bloodService('closeCommunityBloodV1', {
                                'requestId': id,
                              });
                              return 'Request closed.';
                            });
                          }
                        },
                  child: const Text('Close request'),
                ),
            ],
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: Text(widget.inbox ? 'Volunteer invitations' : 'Request blood'),
    ),
    body: SafeArea(
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          CareBanner(eyebrow:'BLOOD DONATION',title:widget.inbox?'Volunteer invitations':'Request blood',description:widget.inbox?'Review your invitations and availability.':'Prepare a request for matching volunteers.',icon:Icons.bloodtype_outlined),
          const SizedBox(height:14),
          const CareNotice(title:'Urgent blood needs',urgent:true,message:'For urgent blood needs contact your treating hospital immediately. Volunteers cannot confirm blood availability or dispatch an ambulance.'),
          const SizedBox(height:16),
          if (!widget.inbox) ...[
            LocationField(
              controller: city,
              enabled: !busy,
              premium:true,
              label: 'Treating facility city',
              onChanged: (_) => setState(() {
                facility = null;
                facilities = [];
              }),
            ),
            OutlinedButton(
              onPressed: busy ? null : search,
              child: const Text('Find registered facilities'),
            ),
            if (facilities.isNotEmpty)
              DropdownButtonFormField<String>(isDense: false, itemHeight: null, 
                key: ValueKey(facilities),
                initialValue: facility,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'Facility'),
                items: [
                  for (final f in facilities)
                    DropdownMenuItem(
                      value: f['id'] as String,
                      child: Text(f['name'] as String),
                    ),
                ],
                onChanged: busy ? null : (v) => setState(() => facility = v),
              ),
            const SizedBox(height:12),
            DropdownButtonFormField<String>(isDense: false, itemHeight: null, 
              isExpanded:true, initialValue: group,
              decoration: const InputDecoration(
                labelText: 'Blood group requested',
              ),
              items: [
                for (final g in bloodGroups)
                  DropdownMenuItem(value: g, child: Text(g)),
              ],
              onChanged: busy ? null : (v) => setState(() => group = v),
            ),
            const SizedBox(height:12),
            TextField(
              controller: units,
              enabled: !busy,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'Units requested by hospital',
              ),
            ),
            const SizedBox(height:12),
            DropdownButtonFormField<String>(isDense: false, itemHeight: null, 
              isExpanded:true, initialValue: urgency,
              decoration: const InputDecoration(labelText: 'Urgency'),
              items: const [
                DropdownMenuItem(value: 'urgent', child: Text('Urgent')),
                DropdownMenuItem(value: 'routine', child: Text('Routine')),
              ],
              onChanged: busy ? null : (v) => setState(() => urgency = v!),
            ),
            const SizedBox(height:14),
            FilledButton(
              onPressed: busy ? null : submit,
              child: const Row(mainAxisAlignment:MainAxisAlignment.center,children:[DashboardMotionIcon(Icons.send_outlined),SizedBox(width:8),Flexible(child:Text('Review and send request',textAlign:TextAlign.center))]),
            ),
          ] else
            const Text(
              'First publish or renew your donor listing. Invitations use your city, blood group and recent availability. The blood bank makes the final eligibility decision.',
            ),
          if (settingsLoaded) ...[
            if (widget.inbox)
              SwitchListTile(
                title: const Text('Receive volunteer invitations'),
                value: enabled,
                onChanged: busy ? null : (_) => toggle(false),
              ),
            SwitchListTile(
              title: const Text('Device notifications'),
              value: push,
              onChanged: busy ? null : (_) => toggle(true),
            ),
          ] else
            TextButton(
              onPressed: busy ? null : loadSettings,
              child: const Text('Reload notification settings'),
            ),
          if (busy) const LinearProgressIndicator(),
          if (status.isNotEmpty)
            Semantics(liveRegion: true, child: Text(status)),
          const SizedBox(height:16),
          const Divider(),
          Text(
            widget.inbox ? 'My invitations' : 'My requests',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          if (uid != null)
            StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
              stream: feed,
              builder: (c, s) {
                if (s.hasError)
                  return const Text(
                    'Cannot read the inbox. Verify your account and connection.',
                  );
                if (!s.hasData || s.data!.metadata.isFromCache)
                  return const Text('Waiting for current server data…');
                if (s.data!.docs.isEmpty) return const Text('No records yet.');
                return Column(
                  children: [
                    for (final d in s.data!.docs) rowCard(d.id, d.data()),
                  ],
                );
              },
            ),
        ],
      ),
    ),
  );
}
