import 'package:flutter/material.dart';
import 'action_feedback.dart';
import 'location_field.dart';
import 'profile_autofill.dart';
import 'document_profile_import.dart';
import 'document_profile_parser.dart';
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
  final location = GlobalKey<LocationFieldState>();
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
      name.text = validProfileText(data['displayName']) ?? '';
      city.text = data['city'] is String ? data['city'] as String : '';
      group = groups.contains(data['bloodGroup']) ? data['bloodGroup'] as String : null;
      setState(() { loaded = true; loadedUid = uid; });
    } catch (_) {
      if (mounted) setState(() => message = 'Unable to load profile. Check connection and permissions.');
    } finally { if (mounted) setState(() => busy = false); }
  }
  Future<void> autofill() async {
    if (busy || !loaded || user?.uid != loadedUid) return;
    final account = user;
    final before = name.text;
    name.text = fillBlankProfileText(before, account?.displayName);
    setState(() => message = name.text != before
      ? 'Account name filled. Review your information before saving.'
      : 'Existing information preserved. Missing details can be entered manually.');
    if (city.text.trim().isEmpty) {
      final agreed = await showDialog<bool>(context: context, useRootNavigator: false,
        builder: (context) => AlertDialog(
          title: const Text('Fill city from this device?'),
          content: const Text('Use current location once to estimate your city. Device geocoding may use an online service. No coordinates will be saved.'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Not now')),
            FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Use location')),
          ],
        ));
      if (agreed == true && mounted && !busy && user?.uid == loadedUid && city.text.trim().isEmpty) {
        await location.currentState?.useCurrentLocation();
      }
    }
  }

  Future<void> importDocument() async {
    final owner = loadedUid;
    if (busy || !loaded || owner == null || user?.uid != owner) return;
    final agreed = await showDialog<bool>(context: context, useRootNavigator: false,
      builder: (context) => AlertDialog(
        title: const Text('Import your profile document'),
        content: const Text('Select your own JPG, PNG or PDF (up to 15 MB, maximum 3 PDF pages). English text is processed on your device to find labelled name and city. Avoid unnecessary sensitive documents; use a redacted copy if possible. No document image or raw text is uploaded or saved to Firebase. Blood group is never inferred.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Select document')),
        ],
      ));
    if (agreed != true || !mounted || busy || user?.uid != owner) return;
    setState(() { busy = true; message = ''; });
    try {
      final fields = await pickProfileDocument();
      if (!mounted || user?.uid != owner || fields == null) return;
      if (fields.isEmpty) {
        setState(() => message = 'No unambiguous labelled name or city was found. Try a clearer document or enter details manually.');
        return;
      }
      final reviewed = await showDialog<DocumentProfileFields>(context: context,
        useRootNavigator: false, builder: (_) => DocumentProfileReview(fields: fields));
      if (!mounted || user?.uid != owner || reviewed == null) return;
      name.text = fillBlankProfileText(name.text, reviewed.name);
      city.text = fillBlankProfileText(city.text, reviewed.city);
      setState(() => message = 'Reviewed details filled into blank fields. Check your profile and tap Save profile.');
    } on FormatException {
      if (mounted) setState(() => message = 'Use a readable JPG, PNG or PDF of 1–3 pages and up to 15 MB.');
    } catch (_) {
      if (mounted) setState(() => message = 'Document could not be read. Try a clear supported file or enter details manually.');
    } finally {
      if (mounted) { setState(() => busy = false); showActionFeedback(context, message); }
    }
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
    } finally { if (mounted) { setState(() => busy = false); showActionFeedback(context, message); } }
  }
  @override Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      if (busy) const LinearProgressIndicator(),
      if (loaded) Form(key: form, child: Column(children: [
        OutlinedButton.icon(onPressed: busy ? null : autofill,
          icon: const Icon(Icons.auto_fix_high), label: const Text('Autofill my details')),
        OutlinedButton.icon(onPressed: busy ? null : importDocument,
          icon: const Icon(Icons.upload_file), label: const Text('Import profile from document')),
        if (user?.email?.isNotEmpty == true)
          ListTile(dense: true, leading: const Icon(Icons.email_outlined),
            title: const Text('Account email'), subtitle: Text(user!.email!)),
        if (user?.phoneNumber?.isNotEmpty == true)
          ListTile(dense: true, leading: const Icon(Icons.phone_outlined),
            title: const Text('Account phone'), subtitle: Text(user!.phoneNumber!)),
        const SizedBox(height: 16),
        TextFormField(controller: name, enabled: !busy, maxLength: 100,
          autofillHints: const [AutofillHints.name], textCapitalization: TextCapitalization.words,
          decoration: const InputDecoration(labelText: 'Full name'),
          validator: (v) => v == null || v.trim().isEmpty || v.trim().length > 100 ? 'Enter a name of 1–100 characters' : null),
        const SizedBox(height: 12),
        LocationField(key: location, controller: city, enabled: !busy, maxLength: 100,
          label: 'City',
          validator: (v) => v == null || v.trim().isEmpty || v.trim().length > 100 ? 'Enter a city of 1–100 characters' : null),
        const SizedBox(height: 16),
        DropdownButtonFormField<String>(initialValue: group, isExpanded: true,
          decoration: const InputDecoration(labelText: 'Blood group'),
          items: groups.map((g) => DropdownMenuItem(value: g, child: Text(g))).toList(),
          onChanged: busy ? null : (v) => setState(() => group = v),
          validator: (v) => groups.contains(v) ? null : 'Select your blood group'),
        const SizedBox(height: 16),
        const Text('Your profile is private. Account email and phone are displayed only if available. Blood group must be selected by you; review before saving.'),
        FilledButton(onPressed: busy ? null : save, child: const Text('Save profile')),
      ])),
      if (!loaded && !busy) OutlinedButton(onPressed: load, child: const Text('Retry profile')),
      if (message.isNotEmpty) Text(message),
    ],
  );
}
