import 'package:flutter/material.dart';
import 'care_screen_components.dart';
import 'dashboard_motion_icon.dart';
import 'action_feedback.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

bool validDonationDate(DateTime date, DateTime today) =>
    !DateUtils.dateOnly(date).isAfter(DateUtils.dateOnly(today)) &&
    !date.isBefore(DateTime(1900));

// Cached or locally pending records are not evidence of a confirmed server read.
bool confirmedDonationSnapshot({
  required bool isFromCache,
  required bool hasPendingWrites,
}) => !isFromCache && !hasPendingWrites;

/// Private log progress, never proof of donations or clinical eligibility.
int selfReportedDonationDays(Iterable<Map<String, dynamic>> records,
    DateTime today) {
  final days = <DateTime>{};
  for (final record in records) {
    if (!editableDonation(record, today)) continue;
    final date = (record['donationDate'] as Timestamp).toDate();
    days.add(DateUtils.dateOnly(date));
  }
  return days.length;
}

String? donationLogMilestone(int days) => days >= 5
    ? 'Five-day log milestone'
    : days >= 3
        ? 'Three-day log milestone'
        : days >= 1
            ? 'First log entry'
            : null;

const donationGroups = ['A+', 'A-', 'B+', 'B-', 'AB+', 'AB-', 'O+', 'O-'];

bool editableDonation(Map<String, dynamic> data, DateTime today) {
  final hospital = data['hospital'];
  final date = data['donationDate'];
  return data['source'] == 'self-reported' &&
      hospital is String && hospital.trim().isNotEmpty && hospital.trim().length <= 150 &&
      donationGroups.contains(data['bloodGroup']) &&
      date is Timestamp && validDonationDate(date.toDate(), today);
}

String donationBadge(int verified)=>verified>=10?'10 verified donations':verified>=5?'5 verified donations':verified>=1?'First verified donation':'No verified donation badge yet';
class DonationHistory extends StatefulWidget {
  const DonationHistory({super.key});
  @override State<DonationHistory> createState() => _DonationHistoryState();
}
class _DonationHistoryState extends State<DonationHistory> {
  final hospital = TextEditingController();
  final form = GlobalKey<FormState>();
  final groups = donationGroups;
  late final String? uid = FirebaseAuth.instance.currentUser?.uid;
  late final records = FirebaseFirestore.instance.collection('users').doc(uid!).collection('donations');
  late final stream = records.snapshots(includeMetadataChanges: true);
  DateTime date = DateUtils.dateOnly(DateTime.now());
  String? group;
  DocumentReference<Map<String,dynamic>>? editing;
  bool busy = false;
  String message = '';
  @override void dispose() { hospital.dispose(); super.dispose(); }
  bool get authorized => uid != null && FirebaseAuth.instance.currentUser?.uid == uid;

  void clearForm() {
    form.currentState?.reset();
    hospital.clear();
    setState(() {
      group = null;
      date = DateUtils.dateOnly(DateTime.now());
      editing = null;
    });
  }

  void editRecord(QueryDocumentSnapshot<Map<String,dynamic>> doc) {
    if (busy || !authorized) return;
    final data = doc.data();
    final location = data['hospital'];
    final bloodGroup = data['bloodGroup'];
    final recorded = data['donationDate'];
    if (!editableDonation(data, DateTime.now())) {
      setState(() => message = 'This record cannot be edited here.');
      return;
    }
    hospital.text = location as String;
    setState(() {
      editing = doc.reference;
      group = bloodGroup as String;
      date = DateUtils.dateOnly((recorded as Timestamp).toDate());
      message = 'Editing your self-reported donation. Use the form above.';
    });
  }

  Future<void> save() async {
    if (busy || !form.currentState!.validate() || !validDonationDate(date, DateTime.now())) return;
    if (uid == null || FirebaseAuth.instance.currentUser?.uid != uid) return;
    setState(() { busy = true; message = ''; });
    try {
      final updates = <String, dynamic>{
        'hospital': hospital.text.trim(),
        'bloodGroup': group,
        'donationDate': Timestamp.fromDate(date),
      };
      final target = editing;
      if (target == null) {
        await records.add({
          ...updates,
          'source': 'self-reported',
          'createdAt': FieldValue.serverTimestamp(),
        });
      } else {
        await FirebaseFirestore.instance.runTransaction((transaction) async {
          if (!authorized) throw StateError('Session changed');
          final existing = await transaction.get(target);
          if (!authorized || !existing.exists || existing.data()?['source'] != 'self-reported') {
            throw StateError('Record cannot be edited');
          }
          transaction.update(target, updates);
        });
      }
      if (!mounted || !authorized) return;
      clearForm();
      setState(() => message = target == null ? 'Donation recorded.' : 'Donation updated.');
    } catch (_) {
      if (mounted) setState(() => message = 'Unable to save donation. Check connection and permissions.');
    } finally { if (mounted) { setState(() => busy = false); showActionFeedback(context, message); } }
  }
  Future<void> removeOwnRecord(DocumentReference<Map<String,dynamic>> ref) async {
    if (busy || uid == null || FirebaseAuth.instance.currentUser?.uid != uid) return;
    final confirmed = await showDialog<bool>(context: context, useRootNavigator: false, builder: (dialogContext) => AlertDialog(
      title: const Text('Delete your donation record?'),
      content: const Text('This removes your self-reported record. Hospital records are not changed.'),
      actions: [
        TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('Cancel')),
        FilledButton(onPressed: () => Navigator.pop(dialogContext, true), child: const Text('Delete')),
      ],
    ));
    if (confirmed != true || !mounted || busy || FirebaseAuth.instance.currentUser?.uid != uid) return;
    setState(() { busy = true; message = ''; });
    try {
      await FirebaseFirestore.instance.runTransaction((transaction) async {
        final snapshot = await transaction.get(ref);
        if (!authorized || !snapshot.exists || snapshot.data()?['source'] != 'self-reported') {
          throw StateError('Only self-reported records can be removed here');
        }
        transaction.delete(ref);
      });
      if (mounted && authorized) {
        if (editing?.path == ref.path) clearForm();
        setState(() => message = 'Donation record deleted.');
      }
    } catch (_) {
      if (mounted) setState(() => message = 'Could not delete this donation record.');
    } finally { if (mounted) { setState(() => busy = false); showActionFeedback(context, message); } }
  }
  @override Widget build(BuildContext context) {
    if (uid == null || FirebaseAuth.instance.currentUser?.uid != uid) {
      return const Scaffold(body: Center(child: Text('Sign in required')));
    }
    return Scaffold(appBar: AppBar(title: const Text('Donation history')),
      body: ListView(padding: const EdgeInsets.all(20), children: [
        const CareBanner(eyebrow:'BLOOD DONATION',title:'Your donation history',description:'Manage your personal donation records.',icon:Icons.bloodtype_outlined),
        const SizedBox(height:14),
        const CareNotice(title:'Personal records',message:'Personal, self-reported records. These do not establish medical eligibility to donate.',urgent:false),
        const SizedBox(height:14),
        Form(key: form, child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          TextFormField(controller: hospital, enabled: !busy, maxLength: 150,
            decoration: const InputDecoration(labelText: 'Hospital or blood bank',prefixIcon:DashboardMotionIcon(Icons.local_hospital_outlined)),
            validator: (v) => v == null || v.trim().isEmpty || v.trim().length > 150 ? 'Enter a donation location of 1–150 characters' : null),
          const SizedBox(height:12),
          DropdownButtonFormField<String>(isDense: false, itemHeight: null, isExpanded:true,key: ValueKey(group), initialValue: group,
            decoration: const InputDecoration(labelText: 'Blood group'),
            items: groups.map((g) => DropdownMenuItem(value: g, child: Text(g))).toList(),
            onChanged: busy ? null : (v) => setState(() => group = v),
            validator: (v) => !groups.contains(v) ? 'Select blood group' : null),
          const SizedBox(height:12),
          OutlinedButton(onPressed: busy ? null : () async {
            final picked = await showDatePicker(context: context, useRootNavigator: false, initialDate: date,
              firstDate: DateTime(1900), lastDate: DateTime.now());
            if (picked != null && mounted) setState(() => date = picked);
          }, child: Text(MaterialLocalizations.of(context).formatMediumDate(date))),
          const SizedBox(height:12),
          FilledButton(onPressed: busy ? null : save, child: Text(editing == null ? 'Add donation' : 'Save changes')),
          if (editing != null) TextButton(onPressed: busy ? null : () { clearForm(); setState(() => message = ''); }, child: const Text('Cancel editing')),
          if (busy) const LinearProgressIndicator(),
          if (message.isNotEmpty) Text(message),
        ])),
        const SizedBox(height:20),
        const Divider(),
        const CareSectionTitle('My donation records'),
        const SizedBox(height:10),
        StreamBuilder<QuerySnapshot<Map<String,dynamic>>>(stream: stream, builder: (context, snapshot) {
          if (snapshot.hasError) return const Text('Unable to load donation history.');
          if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
          if (!authorized) return const Text('Sign in required');
          final data = snapshot.data!;
          if (!confirmedDonationSnapshot(
            isFromCache: data.metadata.isFromCache,
            hasPendingWrites: data.metadata.hasPendingWrites,
          )) {
            return const Text('Waiting for server confirmation. Check your connection.');
          }
          final docs = data.docs.toList();
          int stamp(QueryDocumentSnapshot<Map<String,dynamic>> d) {
            final value = d.data()['donationDate'];
            return value is Timestamp ? value.millisecondsSinceEpoch : 0;
          }
          docs.sort((a,b) => stamp(b).compareTo(stamp(a)));
          if (docs.isEmpty) return const Text('No donation records yet.');
          final days = selfReportedDonationDays(
            docs.map((doc) => doc.data()), DateTime.now(),
          );
          final milestone = donationLogMilestone(days);
          final verified=docs.where((d)=>d.data()['source']=='hospital-verified').length;
          return Column(children: [
            if (milestone != null)
              Card(child: ListTile(
                leading: const Icon(Icons.workspace_premium_outlined),
                title: Text(milestone),
                subtitle: Text(
                  '$days distinct dates in your private self-reported log. '
                  'This is not verified donation history or an eligibility check.',
                ),
              )),
            ListTile(leading:const Icon(Icons.verified_outlined),title:Text(donationBadge(verified)),subtitle:Text('$verified hospital-verified donations · $verified Blood Coins. Recognition only, with no cash value.')),
            for (final doc in docs) ListTile(
              leading: Icon(doc.data()['source']=='hospital-verified'?Icons.verified:Icons.bloodtype),
              title: Text(doc.data()['hospital'] is String ? doc.data()['hospital'] as String : 'Donation record'),
              subtitle: Text(doc.data()['donationDate'] is Timestamp
                ? MaterialLocalizations.of(context).formatMediumDate((doc.data()['donationDate'] as Timestamp).toDate())
                : 'Date unavailable'),
              trailing: Row(mainAxisSize: MainAxisSize.min, children: [
                Text(doc.data()['bloodGroup'] is String ? doc.data()['bloodGroup'] as String : ''),
                if (doc.data()['source'] == 'self-reported')
                  IconButton(tooltip: 'Edit self-reported donation', onPressed: busy ? null : () => editRecord(doc), icon: const Icon(Icons.edit_outlined)),
                if (doc.data()['source'] == 'self-reported')
                  IconButton(tooltip: 'Delete self-reported donation', onPressed: busy ? null : () => removeOwnRecord(doc.reference), icon: const Icon(Icons.delete_outline)),
              ]),
            ),
          ]);
        }),
      ]));
  }
}
