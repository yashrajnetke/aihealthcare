import 'dart:async';

import 'package:aihealthcare/emergency_assistance.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets(
    'Marathi and Hindi keep manual calling reachable on a small screen',
    (tester) async {
      await tester.binding.setSurfaceSize(const Size(360, 640));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final calls = <Uri>[];
      final dialerResult = Completer<bool>();
      await tester.pumpWidget(
        MaterialApp(
          home: EmergencyAssistance(
            openDialer: (uri) {
              calls.add(uri);
              return dialerResult.future;
            },
          ),
        ),
      );

      Future<void> expectVisible(Finder finder) async {
        await tester.ensureVisible(finder);
        await tester.pumpAndSettle();
        expect(finder.hitTestable(), findsOneWidget);
      }

      await tester.tap(find.text('मराठी'));
      await tester.pumpAndSettle();
      expect(find.text('आपत्कालीन मदत'), findsOneWidget);
      await expectVisible(
        find.text(
          'भारतात तुम्ही थेट फोन अ‍ॅप उघडून 112 डायल करू शकता. या अ‍ॅपची वाट पाहू नका.',
        ),
      );
      final marathiDial = find.text('112 डायलर उघडा (भारत)');
      await expectVisible(marathiDial);
      await tester.tap(marathiDial);
      await tester.pumpAndSettle();
      expect(calls, isEmpty);
      await tester.tap(find.text('रद्द करा'));
      await tester.pumpAndSettle();
      expect(calls, isEmpty);

      // Return to the top of the scrollable before selecting another language.
      tester
          .state<ScrollableState>(find.byType(Scrollable).first)
          .position
          .jumpTo(0);
      await tester.pumpAndSettle();
      expect(find.text('हिन्दी').hitTestable(), findsOneWidget);
      await tester.tap(find.text('हिन्दी'));
      await tester.pumpAndSettle();
      expect(find.text('आपातकालीन सहायता'), findsOneWidget);

      final hindiManual = find.text(
        'भारत में आप सीधे फोन ऐप खोलकर 112 डायल कर सकते हैं। इस ऐप की प्रतीक्षा न करें।',
      );
      await expectVisible(hindiManual);
      final hindiDial = find.text('112 डायलर खोलें (भारत)');
      await expectVisible(hindiDial);
      await tester.tap(hindiDial);
      await tester.pumpAndSettle();
      expect(calls, isEmpty);
      await tester.tap(find.text('डायलर खोलें'));
      await tester.pumpAndSettle();
      expect(calls, [indiaEmergencyDialUri()]);
      expect(
        find.text('आपकी पुष्टि या फोन डायलर की प्रतीक्षा…'),
        findsOneWidget,
      );
      await expectVisible(hindiManual);

      dialerResult.complete(false);
      await tester.pumpAndSettle();
      expect(
        find.text(
          'डायलर खुलने की पुष्टि नहीं हुई। यदि भारत में हैं तो फोन ऐप खोलकर 112 डायल करें।',
        ),
        findsOneWidget,
      );
      await expectVisible(hindiManual);
      expect(calls, [indiaEmergencyDialUri()]);
      expect(tester.takeException(), isNull);
    },
  );
}
