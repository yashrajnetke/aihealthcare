import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:aihealthcare/location_field.dart';

void main() {
  test('prefix suggestions are case-insensitive, unique and bounded', () {
    expect(matchPlaceNames(['Pune', 'Panvel', 'Pune', 'Mumbai'], ' p '), ['Panvel', 'Pune']);
    expect(matchPlaceNames(['Pune'], ''), isEmpty);
    expect(matchPlaceNames(['Pune'], 'x'), isEmpty);
    expect(matchPlaceNames(List.generate(20, (i) => 'City $i'), 'c').length, 8);
  });

  testWidgets('latest city load wins even when both loads use the same country',
      (tester) async {
    final older = Completer<List<String>>();
    final newer = Completer<List<String>>();
    final controller = TextEditingController(text: 'Pu');
    addTearDown(controller.dispose);
    final key = GlobalKey<LocationFieldState>();
    var calls = 0;
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: LocationField(
          key: key,
          controller: controller,
          label: 'City',
          cityLoader: (_) => (calls++ == 0 ? older : newer).future,
        ),
      ),
    ));

    await tester.tap(find.byType(TextFormField));
    await tester.pump();
    expect(calls, 1);
    final refresh = key.currentState!.loadCities();
    newer.complete(['Pune']);
    await refresh;
    await tester.pump();
    expect(find.text('Pune'), findsOneWidget);

    older.completeError(StateError('Stale city lookup failed'));
    await tester.pump();
    expect(find.text('Pune'), findsOneWidget);
    expect(find.textContaining('City suggestions unavailable'), findsNothing);
  });
}
