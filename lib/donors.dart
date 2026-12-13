import 'dart:async';
import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart' show FirebaseException;
import 'donor_error.dart';
import 'care_backend_safety.dart';
import 'care_screen_components.dart';
import 'dashboard_motion_icon.dart';
import 'donor_city.dart';
import 'location_field.dart';
import 'profile_autofill.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';

export 'donor_city.dart' show donorCityKey, validDonorCity;

String patientDonorFailure(Object error, String operation) {
  if (error is FirebaseException && error.code == 'permission-denied') {
    return '$operation unavailable for this account or app configuration. Retry or contact support. No result is confirmed.';
  }
  return donorFailure(error, operation);
}

const donorGroups = ['A+', 'A-', 'B+', 'B-', 'AB+', 'AB-', 'O+', 'O-'];
class DonorDirectory extends StatefulWidget {
  const DonorDirectory({super.key});
  @override State<DonorDirectory> createState() => _DonorDirectoryState();
}

class _DonorDirectoryState extends State<DonorDirectory> {
  final searchCity = TextEditingController();
  final searchLocation = GlobalKey<LocationFieldState>();
  final ownLocation = GlobalKey<LocationFieldState>();
  final ownCity = TextEditingController();
  String? searchGroup, ownGroup;
  DonorCityState? searchState, ownState;
  bool consent = false, busy = false, loading = false, listed = false, loaded = false;
  String status = '', registrationError = '', searchError = '';
  int? matchCount;
  late final String? accountUid = FirebaseAuth.instance.currentUser?.uid;
  String? get uid => FirebaseAuth.instance.currentUser?.uid;
  bool get authorized => accountUid != null && uid == accountUid;
  CollectionReference<Map<String,dynamic>> get directory =>
      FirebaseFirestore.instance.collection('donorAvailabilityV1');
  @override void initState() { super.initState(); load(); }
  @override void dispose() { searchCity.dispose(); ownCity.dispose(); super.dispose(); }

  Future<void> load() async {
    if (busy || loading) return;
    final owner = accountUid;
    setState(() { loading = true; loaded = false; registrationError = ''; });
    try {
      if (owner == null || !authorized) throw FirebaseException(plugin: 'cloud_firestore', code: 'unauthenticated');
      final snapshot = await directory.doc(owner).get(const GetOptions(source: Source.server)).timeout(const Duration(seconds: 20));
      if (!mounted || uid != owner) return;
      final data = snapshot.data();
      ownCity.text = data?['cityKey'] is String ? data!['cityKey'] as String : '';
      ownGroup = donorGroups.contains(data?['bloodGroup']) ? data!['bloodGroup'] as String : null;
      setState(() {
        listed = snapshot.exists;
        ownState = null;
        consent = false; // Require fresh explicit consent before republishing.
        loaded = true;
      });
    } catch (e) {
      if (mounted && uid == owner) setState(() => registrationError = patientDonorFailure(e, 'Registration check'));
    } finally { if (mounted) setState(() => loading = false); }
  }

  Future<void> useSavedProfile() async {
    final owner = uid;
    if (owner == null || !authorized || busy || !loaded) return;
    setState(() { busy = true; status = ''; });
    try {
      final data = await readOwnProfile(owner).timeout(const Duration(seconds: 20));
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
      if (mounted && authorized) setState(() => status = 'Could not read saved profile. Enter details manually.');
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  Future<void> publish(bool remove) async {
    final owner = uid;
    if (owner == null || busy || !loaded) return;
    if (!remove && (ownLocation.currentState?.locating == true || ownLocation.currentState?.choosingCountry == true)) {
      setState(() => status = 'Finish the location lookup before publishing.');
      return;
    }
    final cityKey = resolvedDonorCityKey(ownCity.text, ownState);
    if (!remove && requiresDonorCityState(ownCity.text) && cityKey == null) {
      setState(() => status = 'Choose Maharashtra or Bihar before updating your listing.');
      return;
    }
    if (!remove && (!consent || cityKey == null || !donorGroups.contains(ownGroup))) {
      setState(() => status = 'Enter your city and blood group and provide consent.');
      return;
    }
    setState(() { busy = true; status = ''; matchCount = null; });
    try {
      final ref = directory.doc(owner);
      await awaitCareWrite(() => remove ? ref.delete() : ref.set({
        'cityKey': cityKey,
        'bloodGroup': ownGroup,
        'updatedAt': FieldValue.serverTimestamp(),
      }), onSlow: () {
        if (mounted && authorized) setState(() => status =
          'Waiting for server confirmation. Availability has not been confirmed. Do not submit again.');
      });
      if (mounted && uid == owner) setState(() {
        listed = !remove; consent = false;
        status = remove ? 'Availability withdrawn.' : 'Availability published.';
      });
    } catch (e) {
      if (mounted && uid == owner) setState(() => status = patientDonorFailure(e, remove ? 'Withdraw availability' : 'Publish availability'));
    } finally { if (mounted) setState(() => busy = false); }
  }

  Future<void> search() async {
    if (busy) return;
    final owner = uid;
    if (owner == null || !authorized) {
      setState(() { searchError = 'Sign in again to search donors.'; matchCount = null; });
      return;
    }
    if (searchLocation.currentState?.locating == true || searchLocation.currentState?.choosingCountry == true) {
      setState(() { searchError = 'Finish the location lookup before searching.'; matchCount = null; });
      return;
    }
    final cityKey = resolvedDonorCityKey(searchCity.text, searchState);
    if (requiresDonorCityState(searchCity.text) && cityKey == null) {
      setState(() { searchError = 'Choose the state for Aurangabad.'; matchCount = null; });
      return;
    }
    if (cityKey == null || !donorGroups.contains(searchGroup)) {
      setState(() { searchError = 'Enter a city and select the requested blood group.'; matchCount = null; });
      return;
    }
    setState(() { busy = true; searchError = ''; matchCount = null; });
    try {
      final result = await directory.where('cityKey', isEqualTo: cityKey)
          .where('bloodGroup', isEqualTo: searchGroup).limit(50)
          .count().get().timeout(const Duration(seconds: 20));
      final count = result.count;
      if (count == null || count < 0 || count > 50) throw StateError('Invalid donor count');
      if (mounted && uid == owner) setState(() => matchCount = count);
    } catch (e) {
      if (mounted && uid == owner) setState(() => searchError = patientDonorFailure(e, 'Donor search'));
    } finally { if (mounted) setState(() => busy = false); }
  }

  Widget cityStateField(String label, DonorCityState? value,
      ValueChanged<DonorCityState?> change) =>
      DropdownButtonFormField<DonorCityState>(isDense: false, itemHeight: null, 
        key: ValueKey('$label:$value'),
        initialValue: value,
        decoration: InputDecoration(labelText: label),
        items: const [
          DropdownMenuItem(value: DonorCityState.maharashtra,
            child: Text('Maharashtra (Chhatrapati Sambhajinagar)')),
          DropdownMenuItem(value: DonorCityState.bihar, child: Text('Bihar')),
        ],
        isExpanded: true,
        onChanged: busy ? null : change,
      );

  Widget groupField(String label, String? value, ValueChanged<String?> change) =>
    CareBloodGroups(label: label, groups: donorGroups, value: value,
      onChanged: busy ? null : change);

  @override Widget build(BuildContext context) => !authorized
    ? const Text('Sign in again to access the donor directory.') : Column(
    crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      const CareBanner(eyebrow: 'EVERY DROP MATTERS', title: 'Give hope. Save lives.',
        description: 'Explore potential donor availability.', icon: Icons.bloodtype_outlined),
      const SizedBox(height: 14),
      const CareNotice(title: 'Urgent blood needs', urgent: true,
        message: 'Contact your hospital directly for urgent blood needs. Availability and blood group are self-reported; a hospital must verify eligibility and compatibility.'),
      const SizedBox(height: 20),
      const CareSectionTitle('Find potential donors'),
      const SizedBox(height: 10),
      const Text('City and blood group only. The app search shows an aggregate count, not individual donor details.'),
      const SizedBox(height: 12),
      LocationField(key: searchLocation, controller: searchCity, enabled: !busy, maxLength: 100, premium: true,
        onChanged: (_) => setState(() {
          searchState = null; searchError = ''; matchCount = null;
        }), label: 'City'),
      if (requiresDonorCityState(searchCity.text))
        cityStateField('State for search city', searchState, (v) => setState(() {
          searchState = v; searchError = ''; matchCount = null;
        })),
      const SizedBox(height: 16),
      groupField('Requested blood group', searchGroup, (v) => setState(() { searchGroup = v; matchCount = null; searchError = ''; })),
      const SizedBox(height: 14),
      FilledButton(onPressed: busy ? null : search, child: const Text('Search availability')),
      if (searchError.isNotEmpty) ...[const SizedBox(height: 10), Semantics(liveRegion: true,
        child: CareNotice(title: 'Search unavailable', message: searchError))],
      if (matchCount != null) Text(matchCount == 50 ? '50 or more listings returned (limited search).' : '$matchCount matching availability listings.'),
      const SizedBox(height: 20),
      const Divider(),
      const SizedBox(height: 12),
      const CareSectionTitle('Volunteer as a potential donor'),
      const SizedBox(height: 10),
      if (loading || busy) const LinearProgressIndicator(),
      if (registrationError.isNotEmpty) ...[Semantics(liveRegion: true, child: CareNotice(
        title: 'Registration unavailable', message: registrationError)), const SizedBox(height: 10)],
      if (!loading && !loaded) OutlinedButton(onPressed: busy ? null : load, child: const Text('Retry registration check')),
      if (loaded) ...[
        Text(listed ? 'Your availability is listed.' : 'You are not listed.'),
        OutlinedButton.icon(onPressed: busy ? null : useSavedProfile,
          icon: const DashboardMotionIcon(Icons.person_outline), label: const Text('Use saved profile')),
        const SizedBox(height: 12),
        LocationField(key: ownLocation, controller: ownCity, enabled: !busy, maxLength: 100, premium: true, label: 'Your city',
          onChanged: (_) => setState(() {
            ownState = null; consent = false; status = '';
          })),
        if (requiresDonorCityState(ownCity.text)) ...[
          const Text('Choose the state for Aurangabad. Unconfirmed older listings are not included in either city’s count.'),
          cityStateField('State for your city', ownState, (v) => setState(() {
            ownState = v; consent = false; status = '';
          })),
        ],
        const SizedBox(height: 12),
        groupField('Your blood group', ownGroup, (v) => setState(() { ownGroup = v; consent = false; })),
        const SizedBox(height: 12),
        CheckboxListTile(contentPadding: EdgeInsets.zero, controlAffinity: ListTileControlAffinity.leading, value: consent, onChanged: busy || resolvedDonorCityKey(ownCity.text, ownState) == null
            ? null : (v) => setState(() => consent = v ?? false),
          title: const Text('I agree to publish my city, self-reported blood group, account identifier and availability update time to the donor directory. The app search displays only a count. No contact details are published.')),
        FilledButton(onPressed: busy || !consent ? null : () => publish(false), child: Text(listed ? 'Update availability' : 'Publish availability')),
        if (listed) OutlinedButton(onPressed: busy ? null : () => publish(true), child: const Text('Withdraw availability')),
      ],
      if (status.isNotEmpty) ...[const SizedBox(height: 10), Semantics(liveRegion: true, child: Text(status))],
    ]);
}
