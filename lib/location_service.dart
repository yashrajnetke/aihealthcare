import 'dart:async';
import 'package:geocoding/geocoding.dart';
import 'package:geolocator/geolocator.dart';
import 'package:url_launcher/url_launcher.dart';

/// Bounded in-memory cache of successful local directory reads. Timeouts
/// retire the shared request, not just an individual widget's waiter.
class LocationCache<K, V> {
  LocationCache({required this.capacity, this.timeout = const Duration(seconds: 10)})
    : assert(capacity > 0);
  final int capacity;
  final Duration timeout;
  final _values = <K, V>{};
  final _pending = <K, Future<V>>{};

  int get cachedCount => _values.length;

  Future<V> load(K key, Future<V> Function() loader) {
    if (_values.containsKey(key)) {
      final value = _values.remove(key) as V;
      _values[key] = value;
      return Future.value(value);
    }
    final pending = _pending[key];
    if (pending != null) return pending;
    if (_pending.length >= capacity) {
      return Future.error(StateError('Directory is busy. Please retry.'));
    }
    final next = Future<V>.sync(loader).timeout(timeout).then((value) {
      _values[key] = value;
      while (_values.length > capacity) {
        _values.remove(_values.keys.first);
      }
      return value;
    }).whenComplete(() { _pending.remove(key); });
    _pending[key] = next;
    return next;
  }
}

/// Sort and normalize once per country load; binary-search the prefix on
/// each keystroke instead of repeatedly scanning and sorting the full list.
class CityPrefixIndex {
  CityPrefixIndex(Iterable<String> names) {
    final unique = <String, String>{};
    for (final name in names) {
      final clean = name.trim();
      if (clean.isNotEmpty) unique.putIfAbsent(clean.toLowerCase(), () => clean);
    }
    _keys = unique.keys.toList()..sort();
    _names = [for (final key in _keys) unique[key]!];
  }
  late final List<String> _keys;
  late final List<String> _names;

  List<String> match(String query) {
    final term = query.trim().toLowerCase();
    if (term.isEmpty) return const [];
    var lo = 0, hi = _keys.length;
    while (lo < hi) {
      final mid = (lo + hi) ~/ 2;
      if (_keys[mid].compareTo(term) < 0) {
        lo = mid + 1;
      } else {
        hi = mid;
      }
    }
    final result = <String>[];
    for (var i = lo; i < _keys.length && result.length < 8; i++) {
      if (!_keys[i].startsWith(term)) break;
      result.add(_names[i]);
    }
    return result;
  }
}

class ResolvedLocality {
  const ResolvedLocality(this.name, this.countryCode, this.countryName, {this.district = false});
  final String name, countryCode, countryName;
  final bool district;
}

/// Prefer a real locality across all geocoder candidates. A district is an
/// explicitly labelled fallback for discovery only, never a street address.
ResolvedLocality? resolveLocality(List<Placemark> places, int maxLength,
    {bool allowDistrict = false}) {
  for (final district in [false, if (allowDistrict) true]) {
    for (final place in places) {
      final value = (district ? place.subAdministrativeArea : place.locality)?.trim() ?? '';
      final code = (place.isoCountryCode ?? '').trim().toUpperCase();
      final country = (place.country ?? '').trim();
      if (value.isEmpty || value.length > maxLength) continue;
      if (!RegExp(r'^[A-Z]{2}$').hasMatch(code) || country.isEmpty) continue;
      return ResolvedLocality(value, code, country, district: district);
    }
  }
  return null;
}

class LocationLookupFailure implements Exception {
  const LocationLookupFailure(this.message);
  final String message;
}

/// Device-only lookup. Never retains coordinates, street addresses, or a
/// location stream. Permissions are interactive and must not be timed out
/// artificially while the native dialog is open.
class DeviceLocalityService {
  const DeviceLocalityService();
  Future<ResolvedLocality?> lookup({required int maxLength,
      required bool allowDistrict, required bool Function() current}) async {
    const checkTimeout = Duration(seconds: 5);
    if (!await Geolocator.isLocationServiceEnabled().timeout(checkTimeout)) {
      throw const LocationLookupFailure('Turn on device location services, then retry.');
    }
    if (!current()) return null;
    var permission = await Geolocator.checkPermission().timeout(checkTimeout);
    if (!current()) return null;
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (!current()) return null;
    if (permission == LocationPermission.deniedForever) {
      throw const LocationLookupFailure('Location permission is blocked. Enable it in Android settings or enter the city manually.');
    }
    if (permission != LocationPermission.whileInUse && permission != LocationPermission.always) {
      throw const LocationLookupFailure('Location permission was not granted. You can enter the city manually.');
    }
    final position = await Geolocator.getCurrentPosition(locationSettings:
      const LocationSettings(accuracy: LocationAccuracy.low, timeLimit: Duration(seconds: 20)));
    if (!current()) return null;
    if (!position.latitude.isFinite || !position.longitude.isFinite ||
        position.latitude.abs() > 90 || position.longitude.abs() > 180) {
      throw const LocationLookupFailure('Device location was invalid. Retry or enter the city manually.');
    }
    final places = await placemarkFromCoordinates(position.latitude, position.longitude)
      .timeout(const Duration(seconds: 15));
    if (!current()) return null;
    final resolved = resolveLocality(places, maxLength, allowDistrict: allowDistrict);
    if (resolved == null) {
      throw const LocationLookupFailure('Could not resolve a city. Enter it manually.');
    }
    return resolved;
  }
}

typedef MapLauncher = Future<bool> Function(Uri uri, LaunchMode mode);

Future<bool> _nativeLaunch(Uri uri, LaunchMode mode) => launchUrl(uri, mode: mode);

/// External HTTPS already lets Android choose Maps or a browser. Only after
/// a confirmed false result, try the system's browser view. Never retry an
/// ambiguous exception/timeout, which could open a second destination.
Future<bool> launchDoctorMaps(Uri uri, {required bool Function() current,
    MapLauncher launch = _nativeLaunch}) async {
  if (!current()) return false;
  if (await launch(uri, LaunchMode.externalApplication)) return true;
  if (!current()) return false;
  return launch(uri, LaunchMode.inAppBrowserView);
}
