import 'package:flutter/material.dart';
import 'care_screen_components.dart';
import 'dashboard_motion_icon.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';
import 'package:url_launcher/url_launcher.dart';
import 'nearby_facilities.dart';

enum _Filter { all, hospitals, bloodBanks }

class NearbyFacilityMap extends StatefulWidget {
  const NearbyFacilityMap({super.key});
  @override State<NearbyFacilityMap> createState() => _NearbyFacilityMapState();
}

class _NearbyFacilityMapState extends State<NearbyFacilityMap> {
  final service = NearbyFacilityService();
  LatLng? origin;
  List<NearbyFacility> facilities = [];
  _Filter filter = _Filter.all;
  bool busy = false;
  String message = '';
  DateTime? lastRequest;
  int generation = 0;

  @override void dispose() { generation++; super.dispose(); }

  Future<void> locate() async {
    if (busy) return;
    if (lastRequest != null && DateTime.now().difference(lastRequest!) < const Duration(seconds: 30)) {
      setState(() => message = 'Allow 30 seconds between nearby searches.');
      return;
    }
    final agreed = await showDialog<bool>(context: context, useRootNavigator: false,
      builder: (context) => AlertDialog(
        title: const Text('Find nearby facilities?'),
        content: const Text('Use your location once. An approximate area (rounded coordinates) is sent to OpenStreetMap/Overpass to find mapped facilities. Map tile requests reveal the viewed area. No location is saved to your Firebase account. Listings are not verified for current hours or blood availability.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Find nearby')),
        ],
      ));
    if (!mounted || agreed != true || busy) return;
    final run = ++generation;
    setState(() { busy = true; message = ''; origin = null; facilities = []; });
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        throw StateError('Enable device location services or return to city search.');
      }
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) permission = await Geolocator.requestPermission();
      if (permission != LocationPermission.whileInUse && permission != LocationPermission.always) {
        throw StateError('Location permission denied. Use manual city search instead.');
      }
      final position = await Geolocator.getCurrentPosition(locationSettings:
        const LocationSettings(accuracy: LocationAccuracy.low, timeLimit: Duration(seconds: 20)));
      if (!mounted || run != generation) return;
      final area = approximatePoint(position.latitude, position.longitude);
      lastRequest = DateTime.now();
      final results = await service.search(area).timeout(const Duration(seconds: 45));
      if (!mounted || run != generation) return;
      setState(() {
        origin = area; facilities = results;
        message = results.isEmpty ? 'No mapped facilities returned within about 5 km. This does not mean none exist. Try city search.' : '';
      });
    } on StateError catch (error) {
      if (mounted && run == generation) setState(() => message = error.message.toString());
    } catch (_) {
      if (mounted && run == generation) setState(() => message = 'Nearby map search failed. Check connection or use manual city search.');
    } finally {
      if (mounted && run == generation) setState(() => busy = false);
    }
  }

  Future<void> directions(NearbyFacility facility) async {
    try {
      if (await launchUrl(facilityDirections(facility), mode: LaunchMode.externalApplication)) return;
    } catch (_) {}
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Unable to open directions. Try searching the facility name in Maps.')));
  }

  Future<void> openFacilityDialer(NearbyFacility facility) async {
    final number = facility.phone;
    if (number == null) return;
    final confirmed = await showDialog<bool>(context: context, useRootNavigator: false,
      builder: (context) => AlertDialog(
        title: const Text('Open facility phone number?'),
        content: Text('$number is listed on OpenStreetMap and may be outdated. Confirm the facility before sharing any personal information.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Open dialer')),
        ],
      ));
    if (!mounted || confirmed != true) return;
    try {
      if (await launchUrl(Uri(scheme: 'tel', path: number), mode: LaunchMode.externalApplication)) return;
    } catch (_) {}
    if (mounted) ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Unable to open dialer. Listed number: $number')));
  }

  void detail(NearbyFacility facility) {
    showModalBottomSheet<void>(context: context, builder: (context) => SafeArea(
      child: Padding(padding: const EdgeInsets.all(20), child: Column(mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Text(facility.name, style: Theme.of(context).textTheme.titleLarge),
        Text('${facility.kind == FacilityKind.bloodBank ? "Blood bank" : "Hospital"} · ${facility.distanceKm.toStringAsFixed(1)} km straight-line, approximate'),
        const Text('OpenStreetMap listing. Confirm location, hours and blood availability directly before visiting.'),
        if (facility.address != null) Text('Listed address: ${facility.address}'),
        if (facility.phone != null) OutlinedButton.icon(onPressed: () => openFacilityDialer(facility),
          icon: const Icon(Icons.phone_outlined), label: const Text('Contact facility')),
        if (facility.phone == null) const Text('No phone number listed.'),
        FilledButton.icon(onPressed: () => directions(facility),
          icon: const Icon(Icons.directions), label: const Text('Get directions')),
      ]))));
  }

  List<NearbyFacility> get visible => facilities.where((f) =>
    filter == _Filter.all || (filter == _Filter.hospitals && f.kind == FacilityKind.hospital) ||
    (filter == _Filter.bloodBanks && f.kind == FacilityKind.bloodBank)).toList();

  @override Widget build(BuildContext context) {
    final area = origin;
    final results = visible;
    return Scaffold(appBar: AppBar(title: const Text('Nearby blood banks & hospitals')),
      body: SafeArea(child: ListView(padding: const EdgeInsets.all(20), children: [
        const CareBanner(eyebrow:'HEALTHCARE NEAR YOU',title:'Explore nearby facilities',description:'Find mapped blood banks and hospitals.',icon:Icons.map_outlined),
        const SizedBox(height:14),
        const CareNotice(title:'Before searching',message:'Find mapped facilities within approximately 5 km. For urgent medical needs, contact your treating hospital or local emergency services directly.',urgent:true),
        const SizedBox(height:14),
        FilledButton.icon(onPressed: busy ? null : locate, icon: const DashboardMotionIcon(Icons.my_location),
          label: const Text('Find near my location')),
        TextButton(onPressed: busy ? null : () => Navigator.of(context).pop(),
          child: const Text('Return to manual city search')),
        if (busy) const LinearProgressIndicator(),
        if (message.isNotEmpty) Semantics(liveRegion: true, child: Text(message)),
        if (area != null) ...[
          Wrap(spacing: 8, runSpacing:8, children: [
            for (final option in _Filter.values)
              ChoiceChip(label: Text(switch (option) {
                _Filter.all => 'All', _Filter.hospitals => 'Hospitals', _Filter.bloodBanks => 'Blood banks',
              }), selected: filter == option, onSelected: (_) => setState(() => filter = option)),
          ]),
          const SizedBox(height:12),
          SizedBox(height: 330, child: FlutterMap(
            key: ValueKey('${area.latitude},${area.longitude}'),
            options: MapOptions(initialCenter: area, initialZoom: 12, minZoom: 4, maxZoom: 18),
            children: [
              TileLayer(urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                userAgentPackageName: 'com.diems.aih', maxNativeZoom: 19),
              MarkerLayer(markers: [
                Marker(point: area, width: 38, height: 38,
                  child: const Tooltip(message: 'Approximate search area',
                    child: Icon(Icons.my_location, color: Colors.blue, size: 30))),
                for (final facility in results) Marker(point: facility.point, width: 44, height: 44,
                  child: IconButton(tooltip: facility.name, onPressed: () => detail(facility),
                    icon: Icon(facility.kind == FacilityKind.bloodBank ? Icons.bloodtype : Icons.local_hospital,
                      color: facility.kind == FacilityKind.bloodBank ? Colors.red.shade800 : Colors.teal.shade800))),
              ]),
              const SimpleAttributionWidget(source: Text('© OpenStreetMap contributors')),
            ],
          )),
          TextButton(onPressed: () async {
            try {
              if (await launchUrl(Uri.https('www.openstreetmap.org', '/copyright'),
                mode: LaunchMode.externalApplication)) return;
            } catch (_) {}
            if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Unable to open map licence.')));
          }, child: const Text('Map data & licence: OpenStreetMap')),
          Text('${results.length} mapped facilities · distances are straight-line estimates'),
          if (results.isEmpty) const Text('No results for this filter. Try another filter or city search.'),
          for (final facility in results)
            ListTile(leading: Icon(facility.kind == FacilityKind.bloodBank ? Icons.bloodtype : Icons.local_hospital),
              title: Text(facility.name), subtitle: Text('${facility.distanceKm.toStringAsFixed(1)} km approx.'),
              trailing: const Icon(Icons.directions), onTap: () => detail(facility)),
        ],
      ])));
  }
}
