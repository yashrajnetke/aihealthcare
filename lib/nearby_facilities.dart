import 'dart:convert';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';

enum FacilityKind { hospital, bloodBank }

class NearbyFacility {
  const NearbyFacility({required this.id, required this.name, required this.kind,
    required this.point, required this.distanceKm, this.phone, this.address});
  final String? phone, address;
  final String id, name;
  final FacilityKind kind;
  final LatLng point;
  final double distanceKm;
}

bool validPoint(double lat, double lon) =>
    lat.isFinite && lon.isFinite && lat.abs() <= 90 && lon.abs() <= 180;

LatLng approximatePoint(double lat, double lon) {
  if (!validPoint(lat, lon)) throw ArgumentError('Invalid location');
  return LatLng((lat * 100).round() / 100, (lon * 100).round() / 100);
}

String? facilityPhone(Object? value) {
  if (value is! String || value.length > 40) return null;
  final number = value.trim().replaceAll(RegExp(r'[\s().-]'), '');
  if (!RegExp(r'^\+?[0-9]{7,15}$').hasMatch(number)) return null;
  return number;
}

String? facilityAddress(Map tags) {
  final parts = <String>[];
  for (final key in ['addr:housenumber', 'addr:street', 'addr:suburb', 'addr:city', 'addr:postcode']) {
    final value = tags[key];
    if (value is String && value.trim().isNotEmpty && value.length <= 100) parts.add(value.trim());
  }
  return parts.isEmpty ? null : parts.join(', ');
}

List<NearbyFacility> parseNearbyFacilities(Object? data, LatLng origin) {
  if (!validPoint(origin.latitude, origin.longitude)) {
    throw ArgumentError('Invalid search origin');
  }
  if (data is! Map || data['elements'] is! List || data['remark'] != null) {
    throw const FormatException('Incomplete facility response');
  }
  final result = <NearbyFacility>[];
  final seen = <String>{};
  for (final item in data['elements'] as List) {
    if (item is! Map || item['tags'] is! Map) continue;
    final tags = item['tags'] as Map;
    final blood = tags['healthcare'] == 'blood_bank' || tags['amenity'] == 'blood_bank';
    final hospital = tags['amenity'] == 'hospital' || tags['healthcare'] == 'hospital';
    if (!blood && !hospital) continue;
    final center = item['center'] is Map ? item['center'] as Map : item;
    final lat = center['lat'], lon = center['lon'];
    if (lat is! num || lon is! num || !validPoint(lat.toDouble(), lon.toDouble())) continue;
    if (!['node', 'way', 'relation'].contains(item['type']) ||
        item['id'] is! int || (item['id'] as int) <= 0) continue;
    final id = "${item['type']}:${item['id']}";
    final distance = Geolocator.distanceBetween(origin.latitude, origin.longitude,
      lat.toDouble(), lon.toDouble()) / 1000;
    if (!distance.isFinite || distance > 5.1 || !seen.add(id)) continue;
    final rawName = tags['name'];
    final name = rawName is String && rawName.trim().isNotEmpty
      ? rawName.trim() : blood ? 'Unnamed blood bank' : 'Unnamed hospital';
    result.add(NearbyFacility(id: id, name: name.length > 150 ? name.substring(0, 150) : name,
      kind: blood ? FacilityKind.bloodBank : FacilityKind.hospital,
      point: LatLng(lat.toDouble(), lon.toDouble()), distanceKm: distance,
      phone: facilityPhone(tags['contact:phone']) ?? facilityPhone(tags['phone']),
      address: facilityAddress(tags)));
  }
  result.sort((a, b) => a.distanceKm.compareTo(b.distanceKm));
  return result;
}

Uri facilityDirections(NearbyFacility facility) => Uri.https(
  'www.google.com', '/maps/dir/', {'api': '1',
    'destination': '${facility.point.latitude},${facility.point.longitude}'});

class NearbyFacilityService {
  NearbyFacilityService({http.Client Function()? clientFactory,
    this.deadline = const Duration(seconds: 40)})
      : _clientFactory = clientFactory ?? http.Client.new;
  final http.Client Function() _clientFactory;
  final Duration deadline;

  Future<List<NearbyFacility>> search(LatLng origin) async {
    final approximate = approximatePoint(origin.latitude, origin.longitude);
    final at = '(around:5000,${approximate.latitude},${approximate.longitude})';
    final query = '[out:json][timeout:20];('
      'nwr$at["amenity"="hospital"];nwr$at["healthcare"="hospital"];'
      'nwr$at["amenity"="blood_bank"];nwr$at["healthcare"="blood_bank"];'
      ');out center;';
    final client = _clientFactory();
    try {
      return await (() async {
        final request = http.Request('POST', Uri.https('overpass-api.de', '/api/interpreter'))
          ..headers['User-Agent'] = 'AIHealthCare/0.1 (com.diems.aih)'
          ..bodyFields = {'data': query};
        final response = await client.send(request).timeout(const Duration(seconds: 25));
        if (response.statusCode != 200) throw StateError('Map service unavailable');
        final bytes = <int>[];
        await for (final chunk in response.stream.timeout(const Duration(seconds: 15))) {
          bytes.addAll(chunk);
          if (bytes.length > 4 * 1024 * 1024) throw StateError('Map response too large');
        }
        return parseNearbyFacilities(jsonDecode(utf8.decode(bytes)), approximate);
      })().timeout(deadline);
    } finally {
      client.close();
    }
  }
}
