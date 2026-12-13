import 'dart:async';
import 'package:flutter/material.dart';
import 'care_backend_safety.dart';
import 'package:firebase_core/firebase_core.dart' show FirebaseException;
import 'action_feedback.dart';
import 'care_screen_components.dart';
import 'dashboard_motion_icon.dart';
import 'location_field.dart';
import 'profile_autofill.dart';
import 'package:flutter/services.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:url_launcher/url_launcher.dart';
import 'donors.dart';
import 'community_blood.dart';

bool validRequestUnits(int? units) => units != null && units >= 1 && units <= 20;

// Keep user-supplied text on a single labelled line when preparing a share.
bool validBloodRequestField(String value, int max) => validCareText(value, max);

typedef BloodRequestDraft = ({String hospital, String city, String? group, String units});
bool bloodRequestConsentMatches(BloodRequestDraft? accepted, BloodRequestDraft current) =>
    accepted != null && accepted == current;

String? bloodRequestMessage(Map<String, dynamic> data) {
  final hospital = data['hospital'];
  final city = data['cityKey'];
  final group = data['bloodGroup'];
  final units = data['units'];
  if (hospital is! String || !validBloodRequestField(hospital, 150) ||
      city is! String || !validBloodRequestField(city, 100) || !validDonorCity(city) ||
      !donorGroups.contains(group) || units is! int || !validRequestUnits(units)) {
    return null;
  }
  return 'Blood request details (unverified)\nHospital: ${hospital.trim()}'
      '\nCity: ${city.trim()}\nBlood group: $group\nUnits: $units'
      '\nPlease confirm directly with the treating hospital or blood bank.';
}

Uri bloodRequestSmsUri(String message) =>
    Uri.parse('sms:?body=${Uri.encodeComponent(message)}');

class BloodRequestReview extends StatelessWidget {
  const BloodRequestReview({super.key, required this.details});
  final String details;

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('Review blood request'),
    content: SingleChildScrollView(child: Text(
      '$details\n\nThis saves a private draft. No one is notified.',
    )),
    actions: [
      TextButton(onPressed: () => Navigator.pop(context, false),
        child: const Text('Keep editing')),
      FilledButton(onPressed: () => Navigator.pop(context, true),
        child: const Text('Save private draft')),
    ],
  );
}

enum _ShareAction { copy, sms }

class BloodRequests extends StatefulWidget {
  const BloodRequests({super.key});
  @override State<BloodRequests> createState() => _BloodRequestsState();
}

class _BloodRequestsState extends State<BloodRequests> {
  final form = GlobalKey<FormState>();
  final hospital = TextEditingController();
  final city = TextEditingController();
  final units = TextEditingController(text: '1');
  String? group;
  bool busy = false, reviewing = false;
  final locationKey = GlobalKey<LocationFieldState>();
  BloodRequestDraft? consentedDraft;
  BloodRequestDraft get currentDraft =>
      (hospital: hospital.text, city: city.text, group: group, units: units.text);
  bool get consent => bloodRequestConsentMatches(consentedDraft, currentDraft);
  void invalidateConsent() {
    if (consentedDraft != null) setState(() => consentedDraft = null);
  }
  String message = '';
  late final String? uid = FirebaseAuth.instance.currentUser?.uid;
  late final requests = FirebaseFirestore.instance.collection('users').doc(uid!).collection('bloodRequestDraftsV1');
  late var stream = requests.snapshots(includeMetadataChanges: true);
  void retryRecords() {
    if (!authorized || busy || reviewing) return;
    setState(() => stream = requests.snapshots(includeMetadataChanges: true));
  }
  bool get authorized => uid != null && FirebaseAuth.instance.currentUser?.uid == uid;
  @override void dispose() { hospital.dispose(); city.dispose(); units.dispose(); super.dispose(); }

  Future<void> useProfileCity() async {
    final owner = uid;
    if (busy || owner == null || !authorized) return;
    setState(() { busy = true; message = ''; });
    try {
      final data = await readOwnProfile(owner).timeout(const Duration(seconds: 20));
      if (!mounted || !authorized) return;
      final before = city.text;
      city.text = fillBlankProfileText(before, data['city']);
      setState(() {
        consentedDraft = null;
        message = city.text != before
          ? 'Profile city filled. Confirm that this is the hospital’s city.'
          : 'Existing city preserved. Enter the hospital city manually if needed.';
      });
    } catch (_) {
      if (mounted) setState(() => message = 'Could not read profile city. Enter it manually.');
    } finally {
      if (mounted) { setState(() => busy = false); showActionFeedback(context, message); }
    }
  }

  Future<void> save() async {
    if (busy || reviewing || !authorized || form.currentState?.validate() != true || !consent) return;
    if (locationKey.currentState?.locating == true || locationKey.currentState?.choosingCountry == true) {
      setState(() => message = 'Finish the location lookup before reviewing.');
      return;
    }
    final draft = currentDraft;
    final record = <String, dynamic>{
      'hospital': draft.hospital.trim(),
      'cityKey': donorCityKey(draft.city),
      'bloodGroup': draft.group,
      'units': int.tryParse(draft.units.trim()),
    };
    final details = bloodRequestMessage(record);
    if (details == null) return;
    setState(() => reviewing = true);
    bool? confirmed;
    try {
      confirmed = await showDialog<bool>(context: context, useRootNavigator: false,
        builder: (_) => BloodRequestReview(details: details));
    } finally {
      if (mounted) setState(() => reviewing = false);
    }
    if (confirmed != true || !mounted || !authorized || busy ||
        !consent || draft != currentDraft) return;

    setState(() { busy = true; message = ''; });
    try {
      final ref = requests.doc();
      await awaitCareWrite(() => ref.set({
        ...record,
        'state': 'notSent',
        'createdAt': FieldValue.serverTimestamp(),
      }), onSlow: () {
        if (mounted && authorized) setState(() => message =
          'Waiting for server confirmation. The request is not confirmed saved. Do not submit again.');
      });
      if (!mounted || !authorized) return;
      form.currentState?.reset();
      hospital.clear(); city.clear(); units.text = '1';
      setState(() { group = null; consentedDraft = null; message = 'Request details saved privately. No alert was sent.'; });
    } on FirebaseException catch (error) {
      if (mounted && authorized) setState(() => message = error.code == 'permission-denied'
        ? 'Saving is not authorized for this account or app configuration. Contact support.'
        : 'Save not confirmed. Check your saved requests before retrying.');
    } catch (_) {
      if (mounted && authorized) setState(() => message = 'Save not confirmed. Check your saved requests before retrying.');
    } finally { if (mounted) { setState(() => busy = false); showActionFeedback(context, message); } }
  }

  Future<void> shareRequest(Map<String, dynamic> data, _ShareAction action) async {
    if (!authorized || busy) return;
    final details = bloodRequestMessage(data);
    if (details == null) {
      setState(() => message = 'Invalid saved request details.');
      return;
    }
    final copy = action == _ShareAction.copy;
    final confirmed = await showDialog<bool>(
      context: context,
      useRootNavigator: false,
      builder: (dialogContext) => AlertDialog(
        title: Text(copy ? 'Copy blood request?' : 'Prepare a text message?'),
        content: SingleChildScrollView(child: Text(
          '$details\n\n${copy ? 'Copy these details to your clipboard?' : 'Your messaging app will open. Choose a trusted recipient and review the message before sending.'}',
        )),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(dialogContext, true),
            child: Text(copy ? 'Copy' : 'Open messages')),
        ],
      ),
    );
    if (confirmed != true || !mounted || !authorized || busy) return;
    setState(() { busy = true; message = ''; });
    try {
      if (copy) {
        await Clipboard.setData(ClipboardData(text: details));
        if (mounted) setState(() => message = 'Request details copied.');
      } else {
        final opened = await launchUrl(bloodRequestSmsUri(details),
          mode: LaunchMode.externalApplication);
        if (mounted) setState(() => message = opened
            ? 'Messaging app opened. Delivery is managed by your messaging app.'
            : 'Unable to open messages. Use Copy request details instead.');
      }
    } catch (_) {
      if (mounted) setState(() => message = copy
          ? 'Could not copy details.'
          : 'Unable to open messages. Use Copy request details instead.');
    } finally {
      if (mounted) { setState(() => busy = false); showActionFeedback(context, message); }
    }
  }

  Future<void> remove(DocumentReference<Map<String,dynamic>> reference) async {
    if (busy || !authorized) return;
    final confirmed = await showDialog<bool>(context: context, useRootNavigator: false, builder: (dialogContext) => AlertDialog(
      title: const Text('Delete saved request?'),
      content: const Text('This removes your private saved record. Messages already shared are unaffected.'),
      actions: [
        TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('Cancel')),
        FilledButton(onPressed: () => Navigator.pop(dialogContext, true), child: const Text('Delete')),
      ],
    ));
    if (confirmed != true || !mounted || !authorized || busy) return;
    setState(() { busy = true; message = ''; });
    try {
      await awaitCareWrite(reference.delete, onSlow: () {
        if (mounted && authorized) setState(() => message = 'Waiting for server confirmation of deletion.');
      });
      if (mounted) setState(() => message = 'Saved request deleted.');
    } catch (_) {
      if (mounted) setState(() => message = 'Could not delete the saved request.');
    } finally { if (mounted) { setState(() => busy = false); showActionFeedback(context, message); } }
  }

  @override Widget build(BuildContext context) {
    if (!authorized) return const Text('Sign in required.');
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      const CareBanner(eyebrow: 'PRIVATE BLOOD REQUEST', title: 'Prepare a request',
        description: 'Review details before saving.', icon: Icons.bloodtype_outlined),
      const SizedBox(height: 14),
      const CareNotice(title: 'Urgent blood requirement?', urgent: true,
        message: 'For urgent blood needs, contact the treating hospital or blood bank immediately. This feature saves private request details only. It does not contact donors, reserve blood, or send emergency alerts.'),
      const SizedBox(height: 20),
      Form(key: form, child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const CareSectionTitle('Hospital details'),
        const SizedBox(height: 10),
        TextFormField(controller: hospital, enabled: !busy, maxLength: 150,
          decoration: const InputDecoration(labelText: 'Hospital or blood bank',
            prefixIcon: DashboardMotionIcon(Icons.local_hospital_outlined)),
          onChanged: (_) => invalidateConsent(),
          validator: (v) => validBloodRequestField(v ?? '', 150) ? null : 'Enter a valid hospital name'),
        OutlinedButton.icon(onPressed: busy ? null : useProfileCity,
          icon: const DashboardMotionIcon(Icons.person_outline), label: const Text('Use my saved city')),
        const SizedBox(height: 12),
        LocationField(key: locationKey, controller: city, enabled: !busy, maxLength: 100, premium: true,
          label: 'City',
          onChanged: (_) => invalidateConsent(),
          validator: (v) => validBloodRequestField(v ?? '', 100) && validDonorCity(v ?? '')
            ? null : 'Enter a valid city'),
        const SizedBox(height: 20),
        const CareSectionTitle('Blood requirement'),
        const SizedBox(height: 10),
        FormField<String>(key: ValueKey(group), initialValue: group,
          validator: (v) => donorGroups.contains(v) ? null : 'Select the requested blood group',
          builder: (field) => CareBloodGroups(label: 'Requested blood group',
            groups: donorGroups, value: group, error: field.errorText,
            onChanged: busy ? null : (v) {
              field.didChange(v);
              setState(() { group = v; consentedDraft = null; });
            })),
        const SizedBox(height: 16),
        TextFormField(controller: units, enabled: !busy, keyboardType: TextInputType.number,
          decoration: const InputDecoration(labelText: 'Units requested by hospital'),
          onChanged: (_) => invalidateConsent(),
          validator: (v) => validRequestUnits(int.tryParse(v?.trim() ?? '')) ? null : 'Enter a whole number from 1 to 20'),
        const SizedBox(height: 16),
        CheckboxListTile(contentPadding: EdgeInsets.zero, controlAffinity: ListTileControlAffinity.leading, value: consent, onChanged: busy ? null : (v) => setState(() {
          consentedDraft = v == true ? currentDraft : null;
        }),
          title: const Text('Save these details privately in my account. Do not include patient names or medical documents.')),
        if (!consent) const Padding(padding: EdgeInsets.only(bottom: 10),
          child: Text('Confirm private saving to enable review.')),
        const SizedBox(height: 8),
        FilledButton(onPressed: busy || reviewing || !consent ? null : save, child: const Text('Review request details')),
      ])),
      if (busy) const LinearProgressIndicator(),
      if (message.isNotEmpty) Semantics(liveRegion: true, child: Text(message)),
      const SizedBox(height: 20),
      const Divider(),
      const SizedBox(height: 12),
      const CareSectionTitle('Saved requests'),
      const SizedBox(height: 10),
      StreamBuilder<QuerySnapshot<Map<String,dynamic>>>(stream: stream, builder: (context, snapshot) {
        if (snapshot.hasError) return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          const CareNotice(title: 'Saved requests unavailable',
            message: 'Unable to load saved requests. Check your connection or contact support.'),
          OutlinedButton(onPressed: busy ? null : retryRecords, child: const Text('Retry')),
        ]);
        if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
        final docs = snapshot.data!.docs;
        if (docs.isEmpty && snapshot.data!.metadata.isFromCache) return const CareNotice(
          title: 'Saved requests not verified', message: 'Connect to the internet to confirm your saved records.');
        if (docs.isEmpty) return const CareNotice(title: 'No saved requests',
          message: 'Privately saved blood request details will appear here.');
        return Column(children: [
          if (snapshot.data!.metadata.isFromCache) const Text('Offline records — latest server status not verified.'),
          for (final doc in docs) ListTile(
            title: Text(doc.data()['hospital'] is String ? doc.data()['hospital'] as String : 'Saved request'),
            subtitle: Text('${doc.data()['bloodGroup'] ?? ''} · ${doc.data()['units'] ?? ''} units · ${doc.metadata.hasPendingWrites ? 'Pending server confirmation' : 'Private draft'}'),
            trailing: PopupMenuButton<String>(
              tooltip: 'Saved request actions',
              enabled: !busy && !doc.metadata.hasPendingWrites,
              onSelected: (choice) {
                if (choice == 'invite') {
                  final row=doc.data();
                  if(authorized&&bloodRequestMessage(row)!=null){
                    Navigator.of(context).push(MaterialPageRoute<void>(builder:(_)=>CommunityBlood(draft:row)));
                  }
                } else if (choice == 'delete') {
                  remove(doc.reference);
                } else {
                  shareRequest(doc.data(), choice == 'sms' ? _ShareAction.sms : _ShareAction.copy);
                }
              },
              itemBuilder: (_) => const [
                PopupMenuItem(value: 'invite', child: Text('Review and invite volunteers')),
                PopupMenuItem(value: 'sms', child: Text('Prepare text message')),
                PopupMenuItem(value: 'copy', child: Text('Copy request details')),
                PopupMenuItem(value: 'delete', child: Text('Delete saved request')),
              ],
            ),
          )
        ]);
      }),
    ]);
  }
}
