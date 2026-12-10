import 'package:aihealthcare/community_blood.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  for (final width in [320.0, 360.0, 412.0]) {
    for (final scale in [1.0, 1.5, 2.0]) {
      for (final brightness in Brightness.values) {
        testWidgets('blood request fields stay separated at $width / $scale / $brightness',
            (tester) async {
          await tester.binding.setSurfaceSize(Size(width, 1800));
          addTearDown(() => tester.binding.setSurfaceSize(null));
          await tester.pumpWidget(MaterialApp(
            theme: ThemeData(brightness: brightness, useMaterial3: true,
              inputDecorationTheme: const InputDecorationTheme(border: OutlineInputBorder())),
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(scale)),
              child: child!,
            ),
            home: const CommunityBlood(),
          ));
          await tester.pump();
          final fields = find.byType(DropdownButtonFormField<String>);
          expect(fields, findsNWidgets(2));
          final units = find.widgetWithText(TextField, 'Units requested by hospital');
          expect(units, findsOneWidget);
          expect(tester.getTopLeft(units).dy - tester.getBottomLeft(fields.first).dy,
              greaterThanOrEqualTo(12));
          expect(tester.getTopLeft(fields.last).dy - tester.getBottomLeft(units).dy,
              greaterThanOrEqualTo(12));
          expect(tester.takeException(), isNull);
          await tester.pumpWidget(const SizedBox.shrink());
        });
      }
    }
  }
}
