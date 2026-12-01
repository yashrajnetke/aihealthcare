import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'donors.dart';

bool validRequestUnits(int? units) => units != null && units >= 1 && units <= 20;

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
  bool consent = false, busy = false;
  String message = '';
  late final String? uid = FirebaseAuth.instance.currentUser?.uid;
  late final requests = FirebaseFirestore.instance.collection('users').doc(uid!).collection('bloodRequestDraftsV1');
  late final stream = requests.snapshots();
  bool get authorized => uid != null && FirebaseAuth.instance.currentUser?.uid == uid;
  @override void dispose() { hospital.dispose(); city.dispose(); units.dispose(); super.dispose(); }

  Future<void> save() async {
    if (busy || !authorized || !form.currentState!.validate() || !consent) return;
    setState(() { busy = true; message = ''; });
    try {
      await requests.add({
        'hospital': hospital.text.trim(),
        'cityKey': donorCityKey(city.text),
        'bloodGroup': group,
        'units': int.parse(units.text.trim()),
        'state': 'notSent',
        'createdAt': FieldValue.serverTimestamp(),
      });
      if (!mounted) return;
      hospital.clear(); city.clear(); units.text = '1';
      setState(() { consent = false; message = 'Request details saved privately. No alert was sent.'; });
    } catch (_) {
      if (mounted) setState(() => message = 'Could not save request details. Check connection and permissions.');
    } finally { if (mounted) setState(() => busy = false); }
  }

  Future<void> copyRequest(Map<String,dynamic> data) async {
    if (!authorized || busy) return;
    final hospitalName = data['hospital'];
    final location = data['cityKey'];
    final bloodGroup = data['bloodGroup'];
    final quantity = data['units'];
    if (hospitalName is! String || location is! String ||
        !donorGroups.contains(bloodGroup) || quantity is! int ||
        !validRequestUnits(quantity)) {
      setState(() => message = 'Invalid saved request details.');
      return;
    }
    final confirmed = await showDialog<bool>(context: context, builder: (dialogContext) => AlertDialog(
      title: const Text('Copy blood request?'),
      content: const Text('This copies hospital, city, blood group and units to your clipboard. You can paste them into a message to a trusted recipient. No alert will be sent automatically.'),
      actions: [
        TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('Cancel')),
        FilledButton(onPressed: () => Navigator.pop(dialogContext, true), child: const Text('Copy')),
      ],
    ));
    if (confirmed != true || !mounted || !authorized || busy) return;
    try {
      await Clipboard.setData(ClipboardData(text:
        'Blood request details (unverified)\nHospital: $hospitalName\nCity: $location\nBlood group: $bloodGroup\nUnits: $quantity\nPlease confirm directly with the treating hospital or blood bank.'));
      if (mounted) setState(() => message = 'Copied. Paste into your chosen message. No alert was sent.');
    } catch (_) {
      if (mounted) setState(() => message = 'Could not copy details.');
    }
  }

  Future<void> remove(DocumentReference<Map<String,dynamic>> reference) async {
    if (busy || !authorized) return;
    final confirmed = await showDialog<bool>(context: context, builder: (dialogContext) => AlertDialog(
      title: const Text('Delete saved request?'),
      content: const Text('This removes your private saved record. No external request was sent.'),
      actions: [
        TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('Cancel')),
        FilledButton(onPressed: () => Navigator.pop(dialogContext, true), child: const Text('Delete')),
      ],
    ));
    if (confirmed != true || !mounted || !authorized || busy) return;
    setState(() { busy = true; message = ''; });
    try {
      await reference.delete();
      if (mounted) setState(() => message = 'Saved request deleted.');
    } catch (_) {
      if (mounted) setState(() => message = 'Could not delete the saved request.');
    } finally { if (mounted) setState(() => busy = false); }
  }

  @override Widget build(BuildContext context) {
    if (!authorized) return const Text('Sign in required.');
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      const Text('Blood request preparation', style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold)),
      const Text('For urgent blood needs, contact the treating hospital or blood bank immediately. This feature saves private request details only. It does not contact donors, reserve blood, or send emergency alerts.'),
      const SizedBox(height: 12),
      Form(key: form, child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        TextFormField(controller: hospital, enabled: !busy, maxLength: 150,
          decoration: const InputDecoration(labelText: 'Hospital or blood bank'),
          validator: (v) => v == null || v.trim().isEmpty ? 'Enter the hospital' : null),
        TextFormField(controller: city, enabled: !busy, maxLength: 100,
          decoration: const InputDecoration(labelText: 'City'),
          validator: (v) => validDonorCity(v ?? '') ? null : 'Enter the city'),
        DropdownButtonFormField<String>(initialValue: group,
          decoration: const InputDecoration(labelText: 'Requested blood group'),
          items: donorGroups.map((g) => DropdownMenuItem(value: g, child: Text(g))).toList(),
          onChanged: busy ? null : (v) => setState(() => group = v),
          validator: (v) => donorGroups.contains(v) ? null : 'Select the requested blood group'),
        TextFormField(controller: units, enabled: !busy, keyboardType: TextInputType.number,
          decoration: const InputDecoration(labelText: 'Units requested by hospital'),
          validator: (v) => validRequestUnits(int.tryParse(v?.trim() ?? '')) ? null : 'Enter a whole number from 1 to 20'),
        CheckboxListTile(value: consent, onChanged: busy ? null : (v) => setState(() => consent = v ?? false),
          title: const Text('Save these details privately in my account. Do not include patient names or medical documents.')),
        FilledButton(onPressed: busy || !consent ? null : save, child: const Text('Save request details')),
      ])),
      if (busy) const LinearProgressIndicator(),
      if (message.isNotEmpty) Text(message),
      const Divider(),
      const Text('Saved requests', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
      StreamBuilder<QuerySnapshot<Map<String,dynamic>>>(stream: stream, builder: (context, snapshot) {
        if (snapshot.hasError) return const Text('Unable to load saved requests.');
        if (!snapshot.hasData) return const Center(child: CircularProgressIndicator());
        final docs = snapshot.data!.docs;
        if (docs.isEmpty) return const Text('No saved requests.');
        return Column(children: [
          for (final doc in docs) ListTile(
            title: Text(doc.data()['hospital'] is String ? doc.data()['hospital'] as String : 'Saved request'),
            subtitle: Text('${doc.data()['bloodGroup'] ?? ''} · ${doc.data()['units'] ?? ''} units · Not sent'),
            trailing: Row(mainAxisSize: MainAxisSize.min, children: [
              IconButton(tooltip: 'Copy request details', onPressed: busy ? null : () => copyRequest(doc.data()), icon: const Icon(Icons.copy_outlined)),
              IconButton(tooltip: 'Delete saved request', onPressed: busy ? null : () => remove(doc.reference), icon: const Icon(Icons.delete_outline)),
            ]),
          )
        ]);
      }),
    ]);
  }
}
