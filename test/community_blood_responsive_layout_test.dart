import 'package:aihealthcare/community_blood.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  for (final width in [320.0, 360.0, 412.0]) {
    for (final scale in [1.0, 1.5, 2.0]) {
      for (final brightness in Brightness.values) {
        testWidgets('blood request fields stay separated at $width / $scale / $brightness',
            (tester) async {
          await tester.binding.setSurfaceSize(Size(width, 720));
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
          // ListView lazily mounts its children. At narrow widths and large
          // text sizes the introductory content can occupy the whole viewport.
          // Scroll to each labeled field and compare their content coordinates
          // rather than assuming all fields are built on the first frame.
          final scrollable = find.descendant(
            of: find.byType(ListView),
            matching: find.byType(Scrollable),
          ).first;
          Future<Rect> reveal(Finder field) async {
            await tester.scrollUntilVisible(
              field, 160, scrollable: scrollable, maxScrolls: 80,
            );
            await tester.pumpAndSettle();
            expect(field, findsOneWidget);
            expect(tester.takeException(), isNull);
            final rect = tester.getRect(field);
            expect(rect.left, greaterThanOrEqualTo(0));
            expect(rect.right, lessThanOrEqualTo(width));
            final offset = tester.state<ScrollableState>(scrollable).position.pixels;
            return rect.shift(Offset(0, offset));
          }

          final group = await reveal(find.widgetWithText(
            DropdownButtonFormField<String>, 'Blood group requested'));
          final units = await reveal(find.widgetWithText(
            TextField, 'Units requested by hospital'));
          final urgency = await reveal(find.widgetWithText(
            DropdownButtonFormField<String>, 'Urgency'));
          expect(units.top - group.bottom, greaterThanOrEqualTo(12));
          expect(urgency.top - units.bottom, greaterThanOrEqualTo(12));
          expect(tester.takeException(), isNull);
          await tester.pumpWidget(const SizedBox.shrink());
        });
      }
    }
  }
}
