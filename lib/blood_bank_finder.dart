import 'package:flutter/material.dart';
import 'care_screen_components.dart';
import 'dashboard_motion_icon.dart';
import 'location_service.dart';
import 'care_backend_safety.dart';
import 'location_field.dart';
import 'nearby_facility_map.dart';
import 'package:flutter/services.dart';

Uri bloodBankMapUri(String city, {bool hospitals = false, String? country}) {
  final area = city.trim().replaceAll(RegExp(r'\s+'), ' ');
  final region = country?.trim() ?? '';
  final location = region.isEmpty || area.toLowerCase() == region.toLowerCase() || area.toLowerCase().endsWith(', ${region.toLowerCase()}') ? area : '$area, $region';
  final category = hospitals ? 'hospitals' : 'blood banks';
  return Uri.https('www.google.com', '/maps/search/', {
    'api': '1',
    'query': area.isEmpty ? category : '$category in $location',
  });
}

class BloodBankFinder extends StatefulWidget {
  const BloodBankFinder({super.key, this.openExternal,
    this.cityLoader = loadCityNames});

  final Future<List<String>> Function(String) cityLoader;

  final Future<bool> Function(Uri)? openExternal;

  @override
  State<BloodBankFinder> createState() => _BloodBankFinderState();
}

class _BloodBankFinderState extends State<BloodBankFinder> {
  final city = TextEditingController();
  final locationKey = GlobalKey<LocationFieldState>();
  Future<bool>? launchPending;
  bool busy = false;
  String? locationError;
  Uri? failedSearch;

  @override
  void dispose() {
    city.dispose();
    super.dispose();
  }

  Future<void> openMap(bool hospitals) async {
    if (busy) return;
    if (launchPending != null) {
      setState(() => locationError = 'Previous Maps request is still pending. Retry when it finishes.');
      return;
    }
    if (locationKey.currentState?.locating == true || locationKey.currentState?.choosingCountry == true) {
      setState(() => locationError = 'Finish the location lookup before searching.');
      return;
    }
    final area = city.text.trim();
    if (area.isEmpty) {
      setState(() => locationError = 'Enter a city or locality first.');
      return;
    }

    if (!validCareText(area, 100)) {
      setState(() { locationError = 'Enter a valid city or locality.'; failedSearch = null; });
      return;
    }
    final uri = bloodBankMapUri(area, hospitals: hospitals, country: locationKey.currentState?.countryName);
    FocusScope.of(context).unfocus();
    setState(() {
      busy = true;
      failedSearch = null;
      locationError = null;
    });
    var launched = false, active = true;
    late final Future<bool> pending;
    pending = Future<bool>.sync(() => widget.openExternal?.call(uri) ??
      launchDoctorMaps(uri, current: () => active && mounted && ModalRoute.of(context)?.isCurrent != false))
      .whenComplete(() { if (identical(launchPending, pending)) launchPending = null; });
    launchPending = pending;
    try {
      launched = await pending.timeout(const Duration(seconds: 10));
    } catch (_) {
      // Some platforms throw when no application can handle the Maps URL.
    } finally {
      active = false;
      if (mounted) {
        setState(() {
          busy = false;
          failedSearch = launched ? null : uri;
        });
      }
    }
  }

  Future<void> copySearch(Uri uri) async {
    String feedback;
    try {
      await Clipboard.setData(ClipboardData(text: uri.toString()));
      feedback = 'Maps search link copied.';
    } catch (_) {
      feedback = 'Could not copy the search link.';
    }
    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(feedback)));
    }
  }

  @override
  Widget build(BuildContext context) {
    final search = failedSearch;
    return CareScreen(title: 'Blood banks & hospitals', children: [
          const CareBanner(eyebrow: 'HEALTHCARE NEAR YOU', title: 'Find a facility', description: 'Explore blood banks and hospitals.', icon: Icons.local_hospital_outlined),
          const SizedBox(height:14),
          const CareNotice(title: 'Confirm directly', message: 'Search Google Maps by city or locality. Call the facility to confirm opening hours and blood availability.'),
          const SizedBox(height:20),
          const CareSectionTitle('Preferred location'),
          const SizedBox(height:10),
          LocationField(key: locationKey, controller: city, enabled: !busy, premium: true, maxLength: 100,
            label: 'City or locality', allowCountry: true, errorText: locationError,
            cityLoader: widget.cityLoader,
            onSubmitted: (_) => openMap(false),
            onChanged: (_) {
              if (locationError != null || failedSearch != null) {
                setState(() { locationError = null; failedSearch = null; });
              }
            }),
          const Text('Opening Maps shares the location you enter, including the selected country, with Google.'),
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: busy ? null : () => openMap(false),
            icon: const DashboardMotionIcon(Icons.bloodtype_outlined),
            label: const Text('Find blood banks'),
          ),
          const SizedBox(height:10),
          OutlinedButton.icon(
            onPressed: busy ? null : () => openMap(true),
            icon: const DashboardMotionIcon(Icons.local_hospital_outlined),
            label: const Text('Find hospitals'),
          ),
          const SizedBox(height:10),
          OutlinedButton.icon(onPressed: busy ? null : () => Navigator.of(context).push(
            MaterialPageRoute<void>(builder: (_) => const NearbyFacilityMap())),
            icon: const DashboardMotionIcon(Icons.near_me_outlined), label: const Text('Nearby facilities map')),
          if (busy) const LinearProgressIndicator(semanticsLabel: 'Opening Maps'),
          if (search != null) ...[
            const SizedBox(height: 16),
            Semantics(
              liveRegion: true,
              child: const Text('Could not open Google Maps. Copy the link and open it in a browser.'),
            ),
            TextButton.icon(
              onPressed: () => copySearch(search),
              icon: const Icon(Icons.copy_outlined),
              label: const Text('Copy search link'),
            ),
          ],
        ],
    );
  }
}
