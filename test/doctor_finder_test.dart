import 'package:aihealthcare/doctor_finder.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter/material.dart';

void main() {
  test('doctor search encodes locality and allowlisted specialty', () {
    final uri = doctorSearchUri('  Pune & Camp  ', 'General physician')!;
    expect(uri.scheme, 'https');
    expect(uri.host, 'www.google.com');
    expect(uri.path, '/maps/search/');
    expect(uri.queryParameters, {'api': '1', 'query': 'General physician in Pune & Camp'});
  });
  test('doctor search rejects unsupported specialty and invalid locality', () {
    expect(doctorSearchUri(' ', 'Dentist'), isNull);
    expect(doctorSearchUri(List.filled(101, 'x').join(), 'Dentist'), isNull);
    expect(doctorSearchUri('Pune', 'unexpected value'), isNull);
  });
  test('selected country is included without duplicate country-wide queries', () {
    expect(doctorSearchUri('Pune', 'Dentist', country: 'India')!.queryParameters['query'],
      'Dentist in Pune, India');
    expect(doctorSearchUri('India', 'Dentist', country: 'India')!.queryParameters['query'],
      'Dentist in India');
    expect(doctorSearchUri('Pune, India', 'Dentist', country: 'India')!.queryParameters['query'],
      'Dentist in Pune, India');
  });

  for (final brightness in Brightness.values) {
    for (final scale in [1.0, 2.0]) {
      testWidgets('Doctor finder compact layout ${brightness.name} at $scale', (tester) async {
        await tester.binding.setSurfaceSize(const Size(320, 640));
        addTearDown(() => tester.binding.setSurfaceSize(null));
        await tester.pumpWidget(MaterialApp(
          theme: ThemeData(brightness: brightness),
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(scale)), child: child!),
          home: DoctorFinder(openMaps: (_) async => false),
        ));
        await tester.pumpAndSettle();
        final dropdown = find.byType(DropdownButton<String>);
        await tester.ensureVisible(dropdown);
        await tester.pumpAndSettle();
        final selector = tester.widget<DropdownButton<String>>(dropdown);
        expect(selector.isDense, isFalse);
        expect(selector.itemHeight, isNull);
        final selected = find.descendant(of: dropdown, matching: find.text('General physician')).hitTestable();
        expect(selected, findsOneWidget);
        final bounds = tester.getRect(dropdown);
        final textBounds = tester.getRect(selected);
        expect(textBounds.top, greaterThanOrEqualTo(bounds.top - 1));
        expect(textBounds.bottom, lessThanOrEqualTo(bounds.bottom + 1));
        for (final label in ['Find a doctor near you', 'Country: India',
          'Use current location', 'Search doctors on Maps', 'Before you search']) {
          await tester.ensureVisible(find.text(label));
          await tester.pumpAndSettle();
          expect(find.text(label).hitTestable(), findsOneWidget);
          expect(tester.takeException(), isNull);
        }
      });
    }
  }

  testWidgets('Maps search uses selected specialty and country and offers fallback on failure', (tester) async {
    Uri? received;
    await tester.pumpWidget(MaterialApp(home: DoctorFinder(openMaps: (uri) async {
      received = uri;
      return false;
    })));
    await tester.pumpAndSettle();
    final field = find.byType(TextFormField);
    await tester.ensureVisible(field);
    // Set the controller directly so this test does not need platform city assets.
    tester.widget<TextFormField>(field).controller!.text = 'Pune';
    final action = find.text('Search doctors on Maps');
    await tester.ensureVisible(action);
    await tester.pumpAndSettle();
    await tester.tap(action);
    await tester.pumpAndSettle();
    expect(received?.queryParameters['query'], 'General physician in Pune, India');
    expect(find.text('Copy search link'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
