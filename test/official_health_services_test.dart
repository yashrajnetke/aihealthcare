import 'package:aihealthcare/official_health_services.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('Official destinations are fixed HTTPS URLs with no patient parameters', () {
    final expected = {
      OfficialHealthService.bloodStock: 'www.eraktkosh.mohfw.gov.in',
      OfficialHealthService.pmjay: 'nha.gov.in',
      OfficialHealthService.abha: 'abdm.gov.in',
    };
    for (final service in OfficialHealthService.values) {
      final uri = officialHealthServiceUri(service);
      expect(uri.scheme, 'https');
      expect(uri.host, expected[service]);
      expect(uri.query, isEmpty);
      expect(uri.userInfo, isEmpty);
    }
  });

  testWidgets('Government services launch only the chosen destination and show errors', (tester) async {
    await tester.binding.setSurfaceSize(const Size(360, 640));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final calls = <Uri>[];
    await tester.pumpWidget(MaterialApp(home: OfficialHealthServices(
      openExternal: (uri) async { calls.add(uri); return false; },
    )));
    expect(calls, isEmpty);
    final stock = find.text('Check blood stock on eRaktKosh');
    await tester.ensureVisible(stock);
    await tester.pumpAndSettle();
    await tester.tap(stock);
    await tester.pumpAndSettle();
    expect(calls, [officialHealthServiceUri(OfficialHealthService.bloodStock)]);
    final error = find.text('Unable to open the official website. Check your connection and try again.');
    await tester.scrollUntilVisible(error, -80, scrollable: find.byType(Scrollable).first);
    await tester.pumpAndSettle();
    expect(error, findsOneWidget);
    expect(tester.takeException(), isNull);
  });
  testWidgets('All three service cards remain reachable in dark mode with large text', (tester) async {
    await tester.binding.setSurfaceSize(const Size(360, 640));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final calls = <Uri>[];
    await tester.pumpWidget(MaterialApp(
      theme: ThemeData.dark(useMaterial3: true),
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(1.5)),
        child: child!,
      ),
      home: OfficialHealthServices(openExternal: (uri) async {
        calls.add(uri);
        return true;
      }),
    ));
    expect(find.text('Official services in India'), findsOneWidget);
    final labels = [
      'Check blood stock on eRaktKosh',
      'Ayushman Bharat PM-JAY',
      'ABHA and digital health',
    ];
    for (final label in labels) {
      final card = find.text(label);
      await tester.scrollUntilVisible(card, 100,
        scrollable: find.byType(Scrollable).first);
      await tester.pumpAndSettle();
      await tester.tap(card);
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    }
    expect(calls, OfficialHealthService.values.map(officialHealthServiceUri).toList());
  });
}
