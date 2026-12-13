import 'package:flutter/material.dart';
import 'action_feedback.dart';
import 'account_verification.dart';
import 'care_backend_safety.dart';
import 'care_screen_components.dart';
import 'dashboard_motion_icon.dart';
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
  bool busy = true, loaded = false, reviewing = false, loading = false;
  late final String? owner = user?.uid;
  String savedName = '', savedCity = '';
  String? savedGroup;
  bool get authorized => owner != null && user?.uid == owner;
  bool get locationBusy => location.currentState?.locating == true || location.currentState?.choosingCountry == true;
  String? loadedUid;
  String message = '';
  User? get user => FirebaseAuth.instance.currentUser;
  DocumentReference<Map<String,dynamic>> document(String uid) =>
      FirebaseFirestore.instance.collection('users').doc(uid);
  @override void initState() { super.initState(); load(); }
  @override void dispose() { name.dispose(); city.dispose(); super.dispose(); }
  Future<void> load() async {
    if (loading || !authorized) return;
    loading = true;
    setState(() { busy = true; loaded = false; loadedUid = null; message = ''; });
    try {
      final uid = owner!;
      final data = await readOwnProfile(uid).timeout(const Duration(seconds: 20));
      if (!mounted || user?.uid != uid) return;
      name.text = validProfileText(data['displayName']) ?? '';
      city.text = validProfileText(data['city']) ?? '';
      group = groups.contains(data['bloodGroup']) ? data['bloodGroup'] as String : null;
      setState(() { loaded = true; loadedUid = uid; savedName = name.text; savedCity = city.text; savedGroup = group; });
    } catch (_) {
      if (mounted) setState(() => message = 'Unable to load profile. Check connection and permissions.');
    } finally { loading = false; if (mounted) setState(() => busy = false); }
  }
  Future<void> autofill() async {
    if (busy || reviewing || locationBusy || !loaded || !authorized || user?.uid != loadedUid) return;
    final account = user;
    final before = name.text;
    name.text = fillBlankProfileText(before, account?.displayName);
    setState(() => message = name.text != before
      ? 'Account name filled. Review your information before saving.'
      : 'Existing information preserved. Missing details can be entered manually.');
    if (city.text.trim().isEmpty) {
      setState(() => reviewing = true);
      bool? agreed;
      try { agreed = await showDialog<bool>(context: context, useRootNavigator: false,
        builder: (context) => AlertDialog(
          title: const Text('Fill city from this device?'),
          content: const Text('Use current location once to estimate your city. Device geocoding may use an online service. No coordinates will be saved.'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Not now')),
            FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Use location')),
          ],
        )); } finally { if (mounted) setState(() => reviewing = false); }
      if (agreed == true && mounted && !busy && user?.uid == loadedUid && city.text.trim().isEmpty) {
        await location.currentState?.useCurrentLocation();
      }
    }
  }

  Future<void> importDocument() async {
    final owner = loadedUid;
    if (busy || reviewing || locationBusy || !loaded || owner == null || user?.uid != owner) return;
    setState(() => reviewing = true);
    bool? agreed;
    try { agreed = await showDialog<bool>(context: context, useRootNavigator: false,
      builder: (context) => AlertDialog(
        title: const Text('Import your profile document'),
        content: const Text('Select your own JPG, PNG or PDF (up to 15 MB, maximum 3 PDF pages). English text is processed on your device to find labelled name and city. Avoid unnecessary sensitive documents; use a redacted copy if possible. No document image or raw text is uploaded or saved to Firebase. Blood group is never inferred.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Select document')),
        ],
      )); } finally { if (mounted) setState(() => reviewing = false); }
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
    if (busy || reviewing || !loaded || !authorized || form.currentState?.validate() != true) return;
    if (locationBusy) { setState(() => message = 'Finish the location lookup before saving.'); return; }
    setState(() { busy = true; message = ''; });
    try {
      final uid = user?.uid;
      if (uid == null || uid != loadedUid) throw StateError('Profile session changed');
      final submittedName = name.text.trim(), submittedCity = city.text.trim();
      final submittedGroup = group;
      await awaitCareWrite(() => document(uid).set({
        'displayName': submittedName,
        'city': submittedCity,
        'bloodGroup': submittedGroup,
        'profileUpdatedAt': FieldValue.serverTimestamp(),
      }, SetOptions(merge: true)), onSlow: () {
        if (mounted && authorized) setState(() => message = 'Waiting for server confirmation. Profile is not confirmed saved. Do not submit again.');
      });
      if (mounted && user?.uid == uid) setState(() { savedName = submittedName; savedCity = submittedCity; savedGroup = submittedGroup; message = 'Profile saved.'; });
    } catch (_) {
      if (mounted) setState(() => message = 'Profile could not be saved. Check connection and permissions.');
    } finally { if (mounted) { setState(() => busy = false); showActionFeedback(context, message); } }
  }
  @override Widget build(BuildContext context) {
    if (!authorized) return const Text('Sign in again to access your profile.');
    final theme = Theme.of(context);
    final editable = loaded && !busy && !reviewing;
    final accountName = validProfileText(savedName) ?? validProfileText(user?.displayName) ?? 'My account';
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      ProfileSummary(name: accountName, city: savedCity, bloodGroup: savedGroup),
      const SizedBox(height:12),
      AccountVerification(showEmail: !loaded),
      const SizedBox(height:12),
      if (busy) const LinearProgressIndicator(semanticsLabel: 'Updating profile'),
      if (loaded) Form(key: form, child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        OutlinedButton.icon(onPressed: editable ? autofill : null,
          icon: const DashboardMotionIcon(Icons.auto_fix_high), label: const Text('Autofill my details')),
        const SizedBox(height:10),
        OutlinedButton.icon(onPressed: editable ? importDocument : null,
          icon: const DashboardMotionIcon(Icons.upload_file), label: const Text('Import profile from document')),
        const SizedBox(height:22),
        const CareSectionTitle('Personal information'),
        const SizedBox(height:10),
        if (user?.email?.isNotEmpty == true)
          ProfileReadOnly(icon: Icons.email_outlined, label: 'Account email', value: user!.email!),
        if (user?.phoneNumber?.isNotEmpty == true)
          ProfileReadOnly(icon: Icons.phone_outlined, label: 'Account phone', value: user!.phoneNumber!),
        const SizedBox(height:12),
        TextFormField(controller: name, enabled: editable, maxLength: 100,
          style: theme.textTheme.bodyMedium?.copyWith(fontSize:16),
          autofillHints: const [AutofillHints.name], textCapitalization: TextCapitalization.words,
          decoration: const InputDecoration(labelText: 'Full name', prefixIcon: DashboardMotionIcon(Icons.person_outline)),
          validator: (v) => validProfileText(v) == null ? 'Enter a valid name of 1–100 characters' : null),
        const SizedBox(height:10),
        LocationField(key: location, controller: city, enabled: editable, maxLength:100,
          label:'City', premium:true,
          validator: (v) => validProfileText(v) == null ? 'Enter a valid city of 1–100 characters' : null),
        const SizedBox(height:18),
        DropdownButtonFormField<String>(initialValue: group, isExpanded:true,
          decoration: const InputDecoration(labelText:'Blood group', prefixIcon:DashboardMotionIcon(Icons.bloodtype_outlined)),
          items: groups.map((g)=>DropdownMenuItem(value:g,child:Text(g))).toList(),
          onChanged: editable ? (v)=>setState(()=>group=v) : null,
          validator: (v)=>groups.contains(v)?null:'Select your blood group'),
        const SizedBox(height:14),
        const CareNotice(title:'Private profile',message:'Your profile is private. Account email and phone are displayed only if available. Blood group must be selected by you; review before saving.'),
        const SizedBox(height:14),
        FilledButton(onPressed: editable ? save : null,
          child: const Row(mainAxisAlignment:MainAxisAlignment.center,children:[
            DashboardMotionIcon(Icons.check_circle_outline), SizedBox(width:10),
            Flexible(child:Text('Save profile',textAlign:TextAlign.center)),
          ])),
      ])),
      if (!loaded && !busy) OutlinedButton(onPressed:load,child:const Text('Retry profile')),
      if (message.isNotEmpty) ...[const SizedBox(height:10), Semantics(liveRegion:true,child:Text(message))],
    ]);
  }
}

String profileInitials(String name) {
  final parts = name.trim().split(RegExp(r'\s+')).where((p)=>p.isNotEmpty).toList();
  if(parts.isEmpty) return '?';
  return [parts.first, if(parts.length>1) parts.last].map((p)=>String.fromCharCode(p.runes.first)).join().toUpperCase();
}

class ProfileSummary extends StatelessWidget {
  const ProfileSummary({super.key,required this.name,required this.city,this.bloodGroup});
  final String name,city;
  final String? bloodGroup;
  @override Widget build(BuildContext context) {
    final t=Theme.of(context), c=t.colorScheme;
    return DecoratedBox(decoration:BoxDecoration(color:c.primaryContainer,borderRadius:BorderRadius.circular(20)),
      child:Padding(padding:const EdgeInsets.all(20),child:Column(children:[
        CircleAvatar(radius:42,backgroundColor:c.primary,foregroundColor:c.onPrimary,
          child:Text(profileInitials(name),style:t.textTheme.titleLarge?.copyWith(color:c.onPrimary))),
        const SizedBox(height:12),
        Text(name,textAlign:TextAlign.center,style:t.textTheme.headlineSmall?.copyWith(color:c.onPrimaryContainer)),
        if(city.isNotEmpty) ...[const SizedBox(height:4),Text(city,textAlign:TextAlign.center,style:t.textTheme.bodyMedium?.copyWith(color:c.onPrimaryContainer))],
        if(bloodGroup!=null) ...[const SizedBox(height:10),
          DecoratedBox(decoration:BoxDecoration(color:c.surface,borderRadius:BorderRadius.circular(12)),
            child:Padding(padding:const EdgeInsets.symmetric(horizontal:12,vertical:8),
              child:Text('Blood group: $bloodGroup (self-reported)',textAlign:TextAlign.center,style:t.textTheme.labelLarge?.copyWith(color:c.onSurface))))],
      ])));
  }
}

class ProfileReadOnly extends StatelessWidget {
  const ProfileReadOnly({super.key,required this.icon,required this.label,required this.value});
  final IconData icon;
  final String label,value;
  @override Widget build(BuildContext context) {
    final c=Theme.of(context).colorScheme;
    return Padding(padding:const EdgeInsets.only(bottom:8),child:DecoratedBox(
      decoration:BoxDecoration(color:c.surface,borderRadius:BorderRadius.circular(14),border:Border.all(color:c.outlineVariant)),
      child:ListTile(leading:DashboardMotionIcon(icon,color:c.primary),
        title:Text(label),subtitle:Text(value),trailing:const Icon(Icons.lock_outline,size:18))));
  }
}
