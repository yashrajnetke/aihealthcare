import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:aihealthcare/blood_bank_finder.dart';

void main() {
  test('Google Maps query encodes locality without changing the host', () {
    final uri = bloodBankMapUri(' Pune & Pimpri ');
    expect(uri.scheme, 'https');
    expect(uri.host, 'www.google.com');
    expect(uri.path, '/maps/search/');
    expect(uri.queryParameters, {'api': '1', 'query': 'blood banks in Pune & Pimpri'});
    expect(bloodBankMapUri('Pune', hospitals: true).queryParameters['query'], 'hospitals in Pune');
  });
  testWidgets('Finder validates location before opening maps', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: BloodBankFinder()));
    await tester.tap(find.text('Find blood banks'));
    await tester.pumpAndSettle();
    expect(find.text('Enter a city or locality first.'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'Pune');
    await tester.pumpAndSettle();
    expect(find.text('Enter a city or locality first.'), findsNothing);
  });

  testWidgets('Unavailable Maps handler offers the search link', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: BloodBankFinder()));
    await tester.enterText(find.byType(TextField), 'Pune');
    // The widget-test platform has no external URL handler.
    await tester.tap(find.text('Find hospitals'));
    await tester.pumpAndSettle();
    expect(find.text('Copy search link'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'Mumbai');
    await tester.pumpAndSettle();
    expect(find.text('Copy search link'), findsNothing);
  });
}
