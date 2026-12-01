import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

class ProfileEditor extends StatefulWidget {
  const ProfileEditor({super.key});
  @override State<ProfileEditor> createState() => _ProfileEditorState();
}
class _ProfileEditorState extends State<ProfileEditor> {
  final name = TextEditingController();
  final city = TextEditingController();
  final form = GlobalKey<FormState>();
  static const groups = ['A+', 'A-', 'B+', 'B-', 'AB+', 'AB-', 'O+', 'O-'];
  String? group;
  bool busy = true, loaded = false;
  String? loadedUid;
  String message = '';
  User? get user => FirebaseAuth.instance.currentUser;
  DocumentReference<Map<String,dynamic>> document(String uid) =>
      FirebaseFirestore.instance.collection('users').doc(uid);
  @override void initState() { super.initState(); load(); }
  @override void dispose() { name.dispose(); city.dispose(); super.dispose(); }
  Future<void> load() async {
    setState(() { busy = true; loaded = false; loadedUid = null; message = ''; });
    try {
      final uid = user?.uid;
      if (uid == null) throw StateError('Sign in required');
      final data = (await document(uid).get(const GetOptions(source: Source.server))).data() ?? {};
      if (!mounted || user?.uid != uid) return;
      name.text = data['displayName'] is String ? data['displayName'] as String : '';
      city.text = data['city'] is String ? data['city'] as String : '';
      group = groups.contains(data['bloodGroup']) ? data['bloodGroup'] as String : null;
      setState(() { loaded = true; loadedUid = uid; });
    } catch (_) {
      if (mounted) setState(() => message = 'Unable to load profile. Check connection and permissions.');
    } finally { if (mounted) setState(() => busy = false); }
  }
  Future<void> save() async {
    if (busy || !loaded || !form.currentState!.validate()) return;
    setState(() { busy = true; message = ''; });
    try {
      final uid = user?.uid;
      if (uid == null || uid != loadedUid) throw StateError('Profile session changed');
      await document(uid).set({
        'displayName': name.text.trim(),
        'city': city.text.trim(),
        'bloodGroup': group,
        'profileUpdatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true));
      if (mounted && user?.uid == uid) setState(() => message = 'Profile saved.');
    } catch (_) {
      if (mounted) setState(() => message = 'Profile could not be saved. Check connection and permissions.');
    } finally { if (mounted) setState(() => busy = false); }
  }
  @override Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      if (busy) const LinearProgressIndicator(),
      if (loaded) Form(key: form, child: Column(children: [
        TextFormField(controller: name, enabled: !busy, maxLength: 100,
          decoration: const InputDecoration(labelText: 'Full name'),
          validator: (v) => v == null || v.trim().isEmpty || v.trim().length > 100 ? 'Enter a name of 1–100 characters' : null),
        TextFormField(controller: city, enabled: !busy, maxLength: 100,
          decoration: const InputDecoration(labelText: 'City'),
          validator: (v) => v == null || v.trim().isEmpty || v.trim().length > 100 ? 'Enter a city of 1–100 characters' : null),
        DropdownButtonFormField<String>(initialValue: group,
          decoration: const InputDecoration(labelText: 'Blood group'),
          items: groups.map((g) => DropdownMenuItem(value: g, child: Text(g))).toList(),
          onChanged: busy ? null : (v) => setState(() => group = v),
          validator: (v) => groups.contains(v) ? null : 'Select your blood group'),
        const SizedBox(height: 16),
        const Text('Your profile is private. Blood group is self-reported, not medically verified.'),
        FilledButton(onPressed: busy ? null : save, child: const Text('Save profile')),
      ])),
      if (!loaded && !busy) OutlinedButton(onPressed: load, child: const Text('Retry profile')),
      if (message.isNotEmpty) Text(message),
    ],
  );
}
