import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'care_screen_components.dart';
import 'dashboard_motion_icon.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';

import 'blood_coordination.dart';
import 'blood_push.dart';
import 'donor_city.dart';

class DonorAreaMap extends StatefulWidget {
  const DonorAreaMap({super.key});
  @override
  State<DonorAreaMap> createState() => _DonorAreaMapState();
}

class _DonorAreaMapState extends State<DonorAreaMap> {
  final city = TextEditingController();
  late final owner = FirebaseAuth.instance.currentUser?.uid;
  bool get active =>
      mounted &&
      owner != null &&
      FirebaseAuth.instance.currentUser?.uid == owner;
  String? group;
  String msg = '';
  bool busy = false;
  List<Map<String, dynamic>> areas = [];
  @override
  void dispose() {
    city.dispose();
    super.dispose();
  }

  Future<void> perform(Future<String> Function() task) async {
    if (!active || busy) return;
    setState(() {
      busy = true;
      msg = '';
    });
    try {
      final v = await task();
      if (active) setState(() => msg = v);
    } catch (_) {
      if (active)
        setState(
          () => msg = 'Could not complete this action. Verify your account, location permission and current donor listing.',
        );
    } finally {
      if (active) setState(() => busy = false);
    }
  }

  Future<void> search() => perform(() async {
    final k = resolvedDonorCityKey(city.text);
    if (k == null || group == null)
      return 'Enter a city and select a blood group. For Aurangabad include the state.';
    final r = await bloodService('listDonorAreasV1', {
      'city': k,
      'group': group,
    });
    if (active)
      setState(
        () => areas = (r['areas'] as List)
            .map((a) => Map<String, dynamic>.from(a as Map))
            .toList(),
      );
    return areas.isEmpty
        ? 'No current opt-in map listings found.'
        : r['limited'] == true
        ? 'Showing a limited search.'
        : 'Areas show approximate donor listings only.';
  });
  Future<void> publish() async {
    final ok = await showDialog<bool>(
      context: context,
      useRootNavigator: false,
      builder: (c) => AlertDialog(
        title: const Text('Share an approximate donor area?'),
        content: const Text(
          'Other verified users can see your approximate area, city and blood group for up to seven days. Your phone rounds your position to a 0.02-degree grid before sending it. No name or contact is shown.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: const Text('Back'),
          ),
          const SizedBox(height:12),
        FilledButton(
            onPressed: () => Navigator.pop(c, true),
            child: const Text('Share area'),
          ),
        ],
      ),
    );
    if (ok != true || !active) return;
    await perform(() async {
      var p = await Geolocator.checkPermission();
      if (p == LocationPermission.denied)
        p = await Geolocator.requestPermission();
      if (![
        LocationPermission.always,
        LocationPermission.whileInUse,
      ].contains(p))
        return 'Location permission was not granted.';
      final fix = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.low,
          timeLimit: Duration(seconds: 15),
        ),
      );
      if (!active) return '';
      await bloodService('setDonorAreaV1', {
        'enabled': true,
        'consent': true,
        'latCell': (fix.latitude * 50).round(),
        'lngCell': (fix.longitude * 50).round(),
      });
      return 'Approximate donor area shared.';
    });
  }

  @override
  Widget build(BuildContext c) => Scaffold(
    appBar: AppBar(title: const Text('Donor area map')),
    body: ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const CareBanner(eyebrow:'DONOR DIRECTORY',title:'Explore donor areas',description:'See approximate areas shared by volunteers.',icon:Icons.map_outlined),
        const SizedBox(height:14),
        const CareNotice(title:'Location information',message:'Markers represent approximate, voluntarily shared areas. Contact the treating blood bank to confirm any requirement.',urgent:false),
        const SizedBox(height:14),
        TextField(
          controller: city,
          enabled: !busy,
          onChanged: (_) => setState(() => areas = []),
          decoration: const InputDecoration(labelText: 'Donor city',prefixIcon:DashboardMotionIcon(Icons.location_on_outlined)),
        ),
        const SizedBox(height:12),
        DropdownButtonFormField<String>(isDense: false, itemHeight: null, isExpanded:true,
          decoration: const InputDecoration(labelText: 'Blood group'),
          items: [
            for (final g in bloodGroups)
              DropdownMenuItem(value: g, child: Text(g)),
          ],
          onChanged: busy
              ? null
              : (v) => setState(() {
                  group = v;
                  areas = [];
                }),
        ),
        FilledButton(
          onPressed: busy ? null : search,
          child: const Text('Show donor areas'),
        ),
        if (areas.isNotEmpty)
          SizedBox(
            height: 320,
            child: FlutterMap(
              key: ValueKey(areas),
              options: MapOptions(
                initialCenter: LatLng(
                  (areas.first['lat'] as num).toDouble(),
                  (areas.first['lng'] as num).toDouble(),
                ),
                initialZoom: 11,
              ),
              children: [
                TileLayer(
                  urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                  userAgentPackageName: 'com.diems.aih',
                ),
                MarkerLayer(
                  markers: [
                    for (final a in areas)
                      Marker(
                        point: LatLng(
                          (a['lat'] as num).toDouble(),
                          (a['lng'] as num).toDouble(),
                        ),
                        width: 44,
                        height: 44,
                        child: Tooltip(
                          message: '${a['count']} listings',
                          child: CircleAvatar(child: Text("${a['count']}")),
                        ),
                      ),
                  ],
                ),
                const SimpleAttributionWidget(
                  source: Text('© OpenStreetMap contributors'),
                ),
              ],
            ),
          ),
        if (msg.isNotEmpty) Semantics(liveRegion: true, child: Text(msg)),
        const SizedBox(height:16),
        const Divider(),
        const CareSectionTitle('Your shared area'),
        const SizedBox(height:8),
        const Text(
          'After publishing a donor directory listing, you can separately opt in to the map.',
        ),
        OutlinedButton(
          onPressed: busy ? null : publish,
          child: const Text('Share or renew my approximate area'),
        ),
        TextButton(
          onPressed: busy
              ? null
              : () => perform(() async {
                  await bloodService('setDonorAreaV1', {'enabled': false});
                  if (active) setState(() => areas = []);
                  return 'Area withdrawn.';
                }),
          child: const Text('Remove my area'),
        ),
      ],
    ),
  );
}
