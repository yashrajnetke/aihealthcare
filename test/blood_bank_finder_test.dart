import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:aihealthcare/blood_bank_finder.dart';

Future<List<String>> _testCities(String _) async => [];

void main() {
  test('Google Maps query encodes locality without changing the host', () {
    final uri = bloodBankMapUri(' Pune & Pimpri ');
    expect(uri.scheme, 'https');
    expect(uri.host, 'www.google.com');
    expect(uri.path, '/maps/search/');
    expect(uri.queryParameters, {'api': '1', 'query': 'blood banks in Pune & Pimpri'});
    expect(bloodBankMapUri('Pune', hospitals: true).queryParameters['query'], 'hospitals in Pune');
    expect(bloodBankMapUri('Pune, India', country: 'India').queryParameters['query'], 'blood banks in Pune, India');
    expect(bloodBankMapUri('Pune', country: 'India').queryParameters['query'], 'blood banks in Pune, India');
  });
  testWidgets('Finder validates location before opening maps', (tester) async {
    await tester.binding.setSurfaceSize(const Size(800, 1000));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(const MaterialApp(home: BloodBankFinder(cityLoader: _testCities)));
    await tester.ensureVisible(find.text('Find blood banks'));
    await tester.tap(find.text('Find blood banks'));
    await tester.pumpAndSettle();
    expect(find.text('Enter a city or locality first.'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'Pune');
    await tester.pumpAndSettle();
    expect(find.text('Enter a city or locality first.'), findsNothing);
  });

  testWidgets('Unavailable Maps handler offers the search link', (tester) async {
    await tester.binding.setSurfaceSize(const Size(800, 1000));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    Uri? attempted;
    await tester.pumpWidget(MaterialApp(home: BloodBankFinder(
      cityLoader: _testCities,
      openExternal: (uri) async {
        attempted = uri;
        return false;
      },
    )));
    await tester.enterText(find.byType(TextField), 'Pune');
    await tester.ensureVisible(find.text('Find hospitals'));
    await tester.tap(find.text('Find hospitals'));
    await tester.pumpAndSettle();
    expect(attempted, bloodBankMapUri('Pune', hospitals: true, country: 'India'));
    expect(find.text('Copy search link'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'Mumbai');
    await tester.pumpAndSettle();
    expect(find.text('Copy search link'), findsNothing);
  });
  testWidgets('Maps exception exposes the fallback instead of a success', (tester) async {
    await tester.binding.setSurfaceSize(const Size(800, 1000));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(MaterialApp(home: BloodBankFinder(
      cityLoader: _testCities,
      openExternal: (_) async => throw StateError('External handler unavailable'),
    )));
    await tester.enterText(find.byType(TextField), 'Pune');
    await tester.ensureVisible(find.text('Find hospitals'));
    await tester.tap(find.text('Find hospitals'));
    await tester.pumpAndSettle();
    expect(find.text('Copy search link'), findsOneWidget);
    expect(find.byType(LinearProgressIndicator), findsNothing);
  });

  testWidgets('Successful Maps launch does not show an error', (tester) async {
    await tester.binding.setSurfaceSize(const Size(800, 1000));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    Uri? attempted;
    await tester.pumpWidget(MaterialApp(home: BloodBankFinder(
      cityLoader: _testCities,
      openExternal: (uri) async {
        attempted = uri;
        return true;
      },
    )));
    await tester.enterText(find.byType(TextField), 'Pune');
    await tester.ensureVisible(find.text('Find blood banks'));
    await tester.tap(find.text('Find blood banks'));
    await tester.pumpAndSettle();
    expect(attempted, bloodBankMapUri('Pune', country: 'India'));
    expect(find.text('Copy search link'), findsNothing);
    expect(find.byType(LinearProgressIndicator), findsNothing);
  });
  testWidgets('Stalled Maps handler times out and restores controls', (tester) async {
    await tester.binding.setSurfaceSize(const Size(800, 1000));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final pending = Completer<bool>();
    await tester.pumpWidget(MaterialApp(home: BloodBankFinder(
      cityLoader: _testCities,
      openExternal: (_) => pending.future,
    )));
    await tester.enterText(find.byType(TextField), 'Pune');
    await tester.ensureVisible(find.text('Find hospitals'));
    await tester.tap(find.text('Find hospitals'));
    await tester.pump();
    expect(find.byType(LinearProgressIndicator), findsOneWidget);
    await tester.pump(const Duration(seconds: 11));
    await tester.pumpAndSettle();
    expect(find.text('Copy search link'), findsOneWidget);
    expect(find.byType(LinearProgressIndicator), findsNothing);
    final button = find.ancestor(of: find.text('Find hospitals'),
      matching: find.byWidgetPredicate((widget) => widget is OutlinedButton));
    expect(tester.widget<OutlinedButton>(button).onPressed, isNotNull);
    pending.complete(false);
    await tester.pump();
  });
}
