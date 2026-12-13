import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'care_screen_components.dart';
import 'dashboard_motion_icon.dart';
import 'location_field.dart';

bool validVisitDate(DateTime date, DateTime now) =>
    !DateUtils.dateOnly(date).isAfter(DateUtils.dateOnly(now)) &&
    !date.isBefore(DateTime(1900));

bool validVisitText(String value, int max) =>
    value.trim().isNotEmpty && value.trim().length <= max;

typedef VisitConsentSnapshot = ({
  String facility, String city, DateTime date, String type
});

bool visitConsentMatches(VisitConsentSnapshot? approved, VisitConsentSnapshot current) =>
    approved != null && approved == current;

const visitTypes = ['Consultation', 'Follow-up', 'Check-up', 'Other'];

class VisitHistory extends StatefulWidget {
  const VisitHistory({super.key});
  @override State<VisitHistory> createState() => _VisitHistoryState();
}

class _VisitHistoryState extends State<VisitHistory> {
  final hospital = TextEditingController();
  final city = TextEditingController();
  final form = GlobalKey<FormState>();
  final dateToday = DateUtils.dateOnly(DateTime.now());
  late DateTime date = dateToday;
  String type = visitTypes.first;
  bool busy = false;
  VisitConsentSnapshot? approvedVisit;
  VisitConsentSnapshot get visitSnapshot => (
    facility: hospital.text, city: city.text, date: date, type: type,
  );
  bool get consent => visitConsentMatches(approvedVisit, visitSnapshot);

  void invalidateEditedConsent() {
    if (approvedVisit != null && !consent && mounted) {
      setState(() => approvedVisit = null);
    }
  }

  @override
  void initState() {
    super.initState();
    hospital.addListener(invalidateEditedConsent);
    city.addListener(invalidateEditedConsent);
  }
  String message = '';
  DocumentReference<Map<String,dynamic>>? editing;
  late final String? uid = FirebaseAuth.instance.currentUser?.uid;
  bool get authorized => uid != null && FirebaseAuth.instance.currentUser?.uid == uid;
  late final records = FirebaseFirestore.instance.collection('users').doc(uid!).collection('visitHistoryV1');
  late final stream = records.orderBy('visitedOn', descending: true).limit(100)
    .snapshots(includeMetadataChanges: true);

  @override void dispose() {
    hospital.removeListener(invalidateEditedConsent);
    city.removeListener(invalidateEditedConsent);
    hospital.dispose(); city.dispose(); super.dispose();
  }

  void resetFields() {
    hospital.clear(); city.clear();
    date = DateUtils.dateOnly(DateTime.now());
    type = visitTypes.first; approvedVisit = null; editing = null;
  }

  Future<void> save() async {
    if (busy || !authorized || !consent || !form.currentState!.validate() ||
        !validVisitDate(date, DateTime.now()) || !visitTypes.contains(type)) return;
    final target = editing;
    final details = <String,dynamic>{
      'facility': hospital.text.trim(),
      'city': city.text.trim(),
      'visitType': type,
      'visitedOn': Timestamp.fromDate(date),
      'source': 'self-reported',
      'updatedAt': FieldValue.serverTimestamp(),
    };
    setState(() { busy = true; message = ''; });
    try {
      if (target == null) {
        await records.add({...details, 'createdAt': FieldValue.serverTimestamp()});
      } else {
        await FirebaseFirestore.instance.runTransaction((tx) async {
          if (!authorized) throw StateError('Session changed');
          final old = await tx.get(target);
          if (!authorized || !old.exists || old.data()?['source'] != 'self-reported') {
            throw StateError('Cannot edit this record');
          }
          tx.update(target, details);
        });
      }
      if (!mounted || !authorized) return;
      setState(() { resetFields(); message = target == null ? 'Visit saved.' : 'Visit updated.'; });
    } catch (_) {
      if (mounted) setState(() => message = 'Visit could not be saved. Check connection and access permissions.');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  void edit(QueryDocumentSnapshot<Map<String,dynamic>> record) {
    if (!authorized || busy) return;
    final data = record.data();
    final name = data['facility'], place = data['city'], visit = data['visitedOn'], kind = data['visitType'];
    if (data['source'] != 'self-reported' || name is! String || place is! String ||
        visit is! Timestamp || !visitTypes.contains(kind) ||
        !validVisitText(name,150) || !validVisitText(place,100) ||
        !validVisitDate(visit.toDate(), DateTime.now())) return;
    setState(() {
      hospital.text = name; city.text = place;
      date = DateUtils.dateOnly(visit.toDate()); type = kind as String;
      approvedVisit = null; editing = record.reference; message = 'Review and save your changes.';
    });
  }

  Future<void> remove(DocumentReference<Map<String,dynamic>> ref) async {
    if (!authorized || busy) return;
    final agreed = await showDialog<bool>(context: context, useRootNavigator: false,
      builder: (context) => AlertDialog(
        title: const Text('Delete personal visit record?'),
        content: const Text('This only removes your self-reported record. It does not change any hospital record.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context,false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(context,true), child: const Text('Delete')),
        ],
      ));
    if (!mounted || agreed != true || busy || !authorized) return;
    setState(() { busy = true; message = ''; });
    try {
      await FirebaseFirestore.instance.runTransaction((tx) async {
        if (!authorized) throw StateError('Session changed');
        final old = await tx.get(ref);
        if (!authorized || !old.exists || old.data()?['source'] != 'self-reported') {
          throw StateError('Cannot remove this record');
        }
        tx.delete(ref);
      });
      if (mounted && authorized) setState(() {
        if (editing?.path == ref.path) resetFields();
        message = 'Visit deleted.';
      });
    } catch (_) {
      if (mounted) setState(() => message = 'Visit could not be deleted.');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override Widget build(BuildContext context) {
    if (!authorized) return const Scaffold(body: Center(child: Text('Sign in required.')));
    final enabled = !busy;
    return Scaffold(appBar: AppBar(title: const Text('Hospital visit history')),
      body: SafeArea(child: ListView(padding: const EdgeInsets.all(20), children: [
        const CareBanner(eyebrow:'PERSONAL HEALTH RECORDS',title:'Your hospital visits',description:'Keep your own record of past visits.',icon:Icons.calendar_month_outlined),
        const SizedBox(height:14),
        const CareNotice(title:'Private records',message:'Keep your own private record of past visits. These are self-reported, not verified medical records or appointment bookings. Do not include diagnoses, prescriptions or patient identifiers.'),
        const SizedBox(height:14),
        Form(key: form, child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          TextFormField(controller: hospital, enabled: enabled, maxLength: 150,
            decoration: const InputDecoration(labelText: 'Hospital or clinic',prefixIcon:DashboardMotionIcon(Icons.local_hospital_outlined)),
            validator: (v) => validVisitText(v ?? '',150) ? null : 'Enter a facility name'),
          const SizedBox(height:12),
          LocationField(controller: city, enabled: enabled,premium:true, label: 'City',
            validator: (v) => validVisitText(v ?? '',100) ? null : 'Enter the facility city'),
          const SizedBox(height:12),
          DropdownButtonFormField<String>(isDense: false, isExpanded:true,itemHeight:null,key: ValueKey(type), initialValue: type,
            decoration: const InputDecoration(labelText: 'Visit type'),
            items: visitTypes.map((v) => DropdownMenuItem(value: v, child: Text(v))).toList(),
            onChanged: enabled ? (v) { if (v != null) setState(() { type = v; approvedVisit = null; }); } : null),
          const SizedBox(height:12),
          OutlinedButton(onPressed: enabled ? () async {
            final picked = await showDatePicker(context: context, useRootNavigator: false,
              initialDate: date, firstDate: DateTime(1900), lastDate: DateTime.now());
            if (picked != null && mounted) setState(() { date = picked; approvedVisit = null; });
          } : null, child: Text('Visit date: ${MaterialLocalizations.of(context).formatMediumDate(date)}')),
          CheckboxListTile(contentPadding:EdgeInsets.zero,controlAffinity:ListTileControlAffinity.leading,value: consent, onChanged: enabled ? (v) => setState(() => approvedVisit = v == true ? visitSnapshot : null) : null,
            title: const Text('Save this self-reported visit privately in my account.')),
          FilledButton(onPressed: enabled && consent ? save : null,
            child: Text(editing == null ? 'Save visit' : 'Save visit changes')),
          if (editing != null) TextButton(onPressed: enabled ? () => setState(resetFields) : null,
            child: const Text('Cancel editing')),
        ])),
        if (busy) const LinearProgressIndicator(),
        if (message.isNotEmpty) Semantics(liveRegion: true, child: Text(message)),
        const Divider(),
        const CareSectionTitle('Past visits'),
        const SizedBox(height:10),
        StreamBuilder<QuerySnapshot<Map<String,dynamic>>>(stream: stream, builder: (context, snapshot) {
          if (snapshot.hasError) return const Text('Visit history unavailable. The server may not yet permit this feature.');
          if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
          final data = snapshot.data!;
          if (data.metadata.isFromCache || data.metadata.hasPendingWrites) {
            return const Text('Waiting for server confirmation. Check your connection.');
          }
          if (data.docs.isEmpty) return const Text('No saved visits.');
          return Column(children: [
            for (final record in data.docs)
              ListTile(
                title: Text(record.data()['facility'] is String ? record.data()['facility'] as String : 'Visit'),
                subtitle: Text(record.data()['visitedOn'] is Timestamp
                  ? MaterialLocalizations.of(context).formatMediumDate((record.data()['visitedOn'] as Timestamp).toDate())
                  : 'Date unavailable'),
                trailing: record.data()['source'] != 'self-reported' ? null : Row(mainAxisSize: MainAxisSize.min, children: [
                  IconButton(onPressed: enabled ? () => edit(record) : null,
                    tooltip: 'Edit visit', icon: const Icon(Icons.edit_outlined)),
                  IconButton(onPressed: enabled ? () => remove(record.reference) : null,
                    tooltip: 'Delete visit', icon: const Icon(Icons.delete_outline)),
                ]),
              ),
          ]);
        }),
        const Text('Showing up to 100 recent server-confirmed records.'),
      ])));
  }
}
