import 'package:flutter/material.dart';
import 'location_field.dart';
import 'profile_autofill.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

const donorGroups = ['A+', 'A-', 'B+', 'B-', 'AB+', 'AB-', 'O+', 'O-'];
String donorCityKey(String value) => value.trim().toLowerCase().replaceAll(RegExp(r'\s+'), ' ');
bool validDonorCity(String value) => donorCityKey(value).isNotEmpty && donorCityKey(value).length <= 100;

class DonorDirectory extends StatefulWidget {
  const DonorDirectory({super.key});
  @override State<DonorDirectory> createState() => _DonorDirectoryState();
}

class _DonorDirectoryState extends State<DonorDirectory> {
  final searchCity = TextEditingController();
  final ownCity = TextEditingController();
  String? searchGroup, ownGroup;
  bool consent = false, busy = false, loading = true, listed = false, loaded = false;
  String status = '';
  int? matchCount;
  String? get uid => FirebaseAuth.instance.currentUser?.uid;
  CollectionReference<Map<String,dynamic>> get directory =>
      FirebaseFirestore.instance.collection('donorAvailabilityV1');
  @override void initState() { super.initState(); load(); }
  @override void dispose() { searchCity.dispose(); ownCity.dispose(); super.dispose(); }

  Future<void> load() async {
    setState(() { loading = true; loaded = false; status = ''; });
    try {
      final owner = uid;
      if (owner == null) throw StateError('Sign in required');
      final snapshot = await directory.doc(owner).get(const GetOptions(source: Source.server));
      if (!mounted || uid != owner) return;
      final data = snapshot.data();
      ownCity.text = data?['cityKey'] is String ? data!['cityKey'] as String : '';
      ownGroup = donorGroups.contains(data?['bloodGroup']) ? data!['bloodGroup'] as String : null;
      setState(() { listed = snapshot.exists; consent = listed; loaded = true; });
    } catch (_) {
      if (mounted) setState(() => status = 'Could not check your registration. Check connection and permissions.');
    } finally { if (mounted) setState(() => loading = false); }
  }

  Future<void> useSavedProfile() async {
    final owner = uid;
    if (owner == null || busy || !loaded) return;
    setState(() { busy = true; status = ''; });
    try {
      final data = await readOwnProfile(owner);
      if (!mounted || uid != owner) return;
      ownCity.text = fillBlankProfileText(ownCity.text, data['city']);
      setState(() {
        if (ownGroup == null && donorGroups.contains(data['bloodGroup'])) {
          ownGroup = data['bloodGroup'] as String;
        }
        consent = false;
        status = 'Review your city and self-reported blood group before publishing. Nothing has been published.';
      });
    } catch (_) {
      if (mounted) setState(() => status = 'Could not read saved profile. Enter details manually.');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> publish(bool remove) async {
    final owner = uid;
    if (owner == null || busy || !loaded) return;
    if (!remove && (!consent || !validDonorCity(ownCity.text) || !donorGroups.contains(ownGroup))) {
      setState(() => status = 'Enter your city and blood group and provide consent.');
      return;
    }
    setState(() { busy = true; status = ''; matchCount = null; });
    try {
      if (remove) {
        await directory.doc(owner).delete();
      } else {
        await directory.doc(owner).set({
          'cityKey': donorCityKey(ownCity.text),
          'bloodGroup': ownGroup,
          'updatedAt': FieldValue.serverTimestamp(),
        });
      }
      if (mounted && uid == owner) setState(() {
        listed = !remove; consent = !remove;
        status = remove ? 'Availability withdrawn.' : 'Availability published.';
      });
    } catch (_) {
      if (mounted) setState(() => status = 'Unable to change availability. Check connection and permissions.');
    } finally { if (mounted) setState(() => busy = false); }
  }

  Future<void> search() async {
    if (uid == null || busy) return;
    if (!validDonorCity(searchCity.text) || !donorGroups.contains(searchGroup)) {
      setState(() { status = 'Enter a city and select the requested blood group.'; matchCount = null; });
      return;
    }
    setState(() { busy = true; status = ''; matchCount = null; });
    try {
      final owner = uid;
      final result = await directory.where('cityKey', isEqualTo: donorCityKey(searchCity.text))
          .where('bloodGroup', isEqualTo: searchGroup).limit(50)
          .count().get();
      final count = result.count;
      if (count == null) throw StateError('Missing donor count');
      if (mounted && uid == owner) setState(() => matchCount = count);
    } catch (_) {
      if (mounted) setState(() => status = 'Donor search unavailable. Check connection and permissions.');
    } finally { if (mounted) setState(() => busy = false); }
  }

  Widget groupField(String label, String? value, ValueChanged<String?> change) =>
      DropdownButtonFormField<String>(key: ValueKey('$label:$value'), initialValue: value, decoration: InputDecoration(labelText: label),
          items: donorGroups.map((g) => DropdownMenuItem(value: g, child: Text(g))).toList(),
          onChanged: busy ? null : change);

  @override Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      const Text('Find potential donors', style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold)),
      const Text('Exact city and blood group only. Search returns an aggregate count, not individual donor details. Availability and blood group are self-reported; a hospital must verify eligibility and compatibility. Contact your hospital directly for urgent blood needs.'),
      LocationField(controller: searchCity, enabled: !busy, maxLength: 100,
        onChanged: (_) { if (matchCount != null) setState(() => matchCount = null); }, label: 'City'),
      groupField('Requested blood group', searchGroup, (v) => setState(() { searchGroup = v; matchCount = null; })),
      FilledButton(onPressed: busy ? null : search, child: const Text('Search availability')),
      if (matchCount != null) Text(matchCount == 50 ? '50 or more listings returned (limited search).' : '$matchCount matching availability listings.'),
      const Divider(),
      const Text('Volunteer as a potential donor', style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
      if (loading || busy) const LinearProgressIndicator(),
      if (!loading && !loaded) OutlinedButton(onPressed: busy ? null : load, child: const Text('Retry registration check')),
      if (loaded) ...[
        Text(listed ? 'Your availability is listed.' : 'You are not listed.'),
        OutlinedButton.icon(onPressed: busy ? null : useSavedProfile,
          icon: const Icon(Icons.person_outline), label: const Text('Use saved profile')),
        LocationField(controller: ownCity, enabled: !busy, maxLength: 100, label: 'Your city',
          onChanged: (_) { if (consent) setState(() => consent = false); }),
        groupField('Your blood group', ownGroup, (v) => setState(() { ownGroup = v; consent = false; })),
        CheckboxListTile(value: consent, onChanged: busy ? null : (v) => setState(() => consent = v ?? false),
          title: const Text('I agree to publish my city, self-reported blood group, account identifier and availability update time to the donor directory. The app search displays only a count. No contact details are published.')),
        FilledButton(onPressed: busy || !consent ? null : () => publish(false), child: Text(listed ? 'Update availability' : 'Publish availability')),
        if (listed) OutlinedButton(onPressed: busy ? null : () => publish(true), child: const Text('Withdraw availability')),
      ],
      if (status.isNotEmpty) Text(status),
    ]);
}
