import 'dart:async';
import 'package:aihealthcare/doctor_finder.dart';
import 'package:aihealthcare/location_field.dart';
import 'package:aihealthcare/location_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:geocoding/geocoding.dart';
import 'package:url_launcher/url_launcher.dart';

class FakeLocalityService extends DeviceLocalityService {
  FakeLocalityService(this.result);
  final Future<ResolvedLocality?> result;
  @override
  Future<ResolvedLocality?> lookup({required int maxLength,
      required bool allowDistrict, required bool Function() current}) => result;
}

void main() {
  test('directory coalesces requests and evicts least recently used data', () async {
    final cache = LocationCache<String, int>(capacity: 2);
    final pending = Completer<int>();
    var calls = 0;
    final first = cache.load('IN', () { calls++; return pending.future; });
    final second = cache.load('IN', () async { calls++; return -1; });
    expect(identical(first, second), isTrue);
    pending.complete(1);
    expect(await first, 1);
    expect(await second, 1);
    expect(calls, 1);
    await cache.load('US', () async => 2);
    expect(await cache.load('IN', () async => -1), 1);
    await cache.load('GB', () async => 3);
    expect(cache.cachedCount, 2);
    expect(await cache.load('US', () async => 4), 4);
    expect(cache.cachedCount, 2);
  });

  test('directory timeout retires stalled future and ignores late success', () async {
    final cache = LocationCache<String, String>(
      capacity: 1, timeout: const Duration(milliseconds: 20));
    final old = Completer<String>();
    await expectLater(cache.load('IN', () => old.future), throwsA(isA<TimeoutException>()));
    expect(cache.cachedCount, 0);
    expect(await cache.load('IN', () async => 'fresh'), 'fresh');
    old.complete('stale');
    await Future<void>.delayed(Duration.zero);
    expect(await cache.load('IN', () async => 'unexpected'), 'fresh');
  });

  test('directory failure does not poison a subsequent request', () async {
    final cache = LocationCache<String, int>(capacity: 1);
    await expectLater(cache.load('IN', () async => throw StateError('offline')), throwsStateError);
    expect(await cache.load('IN', () async => 42), 42);
  });

  test('prefix index handles case duplicates and limits results', () {
    final index = CityPrefixIndex(['Pune', 'pune', 'Panvel', 'Mumbai']);
    expect(index.match(' P '), ['Panvel', 'Pune']);
    expect(index.match('z'), isEmpty);
    expect(CityPrefixIndex(List.generate(30, (i) => 'City $i')).match('city'), hasLength(8));
  });

  test('geocoder prefers a real city across candidates and never returns a street', () {
    final places = [
      Placemark(street: 'Private street', subAdministrativeArea: 'Pune district',
        country: 'India', isoCountryCode: 'IN'),
      Placemark(locality: 'Pimpri', country: 'India', isoCountryCode: 'in'),
    ];
    final result = resolveLocality(places, 100, allowDistrict: true)!;
    expect(result.name, 'Pimpri');
    expect(result.countryCode, 'IN');
    expect(result.district, isFalse);
    expect(resolveLocality([places.first], 100), isNull);
    expect(resolveLocality([places.first], 100, allowDistrict: true)?.district, isTrue);
    expect(resolveLocality([Placemark(locality: 'Pune')], 100), isNull);
  });

  test('search normalizes whitespace, rejects controls and supports every specialty', () {
    for (final specialty in doctorSpecialties) {
      expect(doctorSearchUri('  Pune   Camp  ', specialty, country: 'India')?.queryParameters['query'],
        '$specialty in Pune Camp, India');
    }
    expect(doctorSearchUri('Pune\nCamp', 'Dentist'), isNull);
    expect(doctorSearchUri('Pune', 'Dentist', country: 'India\u202e'), isNull);
    expect(doctorSearchUri('छत्रपती संभाजीनगर', 'Dentist', country: 'India'), isNotNull);
  });

  test('Maps fallback only follows a confirmed failure and current route', () async {
    final uri = doctorSearchUri('Pune', 'Dentist')!;
    final modes = <LaunchMode>[];
    expect(await launchDoctorMaps(uri, current: () => true, launch: (_, mode) async {
      modes.add(mode);
      return mode == LaunchMode.inAppBrowserView;
    }), isTrue);
    expect(modes, [LaunchMode.externalApplication, LaunchMode.inAppBrowserView]);
    modes.clear();
    var active = true;
    expect(await launchDoctorMaps(uri, current: () => active, launch: (_, mode) async {
      modes.add(mode);
      active = false;
      return false;
    }), isFalse);
    expect(modes, [LaunchMode.externalApplication]);
    modes.clear();
    await expectLater(launchDoctorMaps(uri, current: () => true, launch: (_, mode) async {
      modes.add(mode);
      throw StateError('uncertain launch');
    }), throwsStateError);
    expect(modes, [LaunchMode.externalApplication]);
  });

  testWidgets('Location lookup failure keeps manual city available', (t) async {
    final result = Completer<ResolvedLocality?>();
    final controller = TextEditingController(text: 'Pune');
    addTearDown(controller.dispose);
    final key = GlobalKey<LocationFieldState>();
    await t.pumpWidget(MaterialApp(home: Scaffold(body: LocationField(
      key: key, controller: controller, label: 'City',
      localityService: FakeLocalityService(result.future),
    ))));
    final lookup = key.currentState!.useCurrentLocation();
    await t.pump();
    expect(key.currentState!.locating, isTrue);
    result.completeError(const LocationLookupFailure('Location permission was not granted.'));
    await lookup;
    await t.pumpAndSettle();
    expect(controller.text, 'Pune');
    expect(find.text('Location permission was not granted.'), findsOneWidget);
    expect(key.currentState!.locating, isFalse);
  });

  testWidgets('Stale location cannot replace a manually changed city', (t) async {
    final result = Completer<ResolvedLocality?>();
    final controller = TextEditingController(text: 'Pune');
    addTearDown(controller.dispose);
    final key = GlobalKey<LocationFieldState>();
    await t.pumpWidget(MaterialApp(home: Scaffold(body: LocationField(
      key: key, controller: controller, label: 'City',
      localityService: FakeLocalityService(result.future),
    ))));
    final lookup = key.currentState!.useCurrentLocation();
    await t.pump();
    controller.text = 'Mumbai';
    result.complete(const ResolvedLocality('Pimpri', 'IN', 'India'));
    await lookup;
    await t.pumpAndSettle();
    expect(controller.text, 'Mumbai');
    expect(key.currentState!.locating, isFalse);
  });

  testWidgets('Maps timeout unlocks UI but prevents another native launch until settled', (t) async {
    var calls = 0;
    final pending = Completer<bool>();
    await t.pumpWidget(MaterialApp(home: DoctorFinder(openMaps: (_) {
      calls++;
      return calls == 1 ? pending.future : Future.value(false);
    })));
    await t.pumpAndSettle();
    t.widget<TextFormField>(find.byType(TextFormField)).controller!.text = 'Pune';
    final button = find.text('Search doctors on Maps');
    await t.ensureVisible(button);
    await t.pumpAndSettle();
    await t.tap(button);
    await t.pump();
    expect(calls, 1);
    await t.pump(const Duration(seconds: 12));
    await t.pumpAndSettle();
    expect(find.text('Copy search link'), findsOneWidget);
    await t.ensureVisible(button);
    await t.tap(button);
    await t.pumpAndSettle();
    expect(calls, 1);
    pending.complete(false);
    await t.pumpAndSettle();
    await t.ensureVisible(button);
    await t.tap(button);
    await t.pumpAndSettle();
    expect(calls, 2);
    expect(find.text('Copy search link'), findsOneWidget);
    expect(t.takeException(), isNull);
  });
}
