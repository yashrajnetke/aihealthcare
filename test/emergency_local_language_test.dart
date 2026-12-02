import 'package:aihealthcare/emergency_assistance.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('Marathi and Hindi emergency UI uses the same confirmed India dialer', (tester) async {
    await tester.binding.setSurfaceSize(const Size(360, 640));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final calls = <Uri>[];
    await tester.pumpWidget(MaterialApp(home: EmergencyAssistance(
      openDialer: (uri) async { calls.add(uri); return false; },
    )));
    await tester.tap(find.text('मराठी'));
    await tester.pumpAndSettle();
    expect(find.text('आपत्कालीन मदत'), findsOneWidget);
    final marathiDial = find.text('112 डायलर उघडा (भारत)');
    await tester.ensureVisible(marathiDial);
    await tester.tap(marathiDial);
    await tester.pumpAndSettle();
    expect(calls, isEmpty);
    await tester.tap(find.text('रद्द करा'));
    await tester.pumpAndSettle();
    expect(calls, isEmpty);
    // Return to the top of the scrollable before selecting another language.
    tester.state<ScrollableState>(find.byType(Scrollable).first).position.jumpTo(0);
    await tester.pumpAndSettle();
    expect(find.text('हिन्दी').hitTestable(), findsOneWidget);
    await tester.tap(find.text('हिन्दी'));
    await tester.pumpAndSettle();
    expect(find.text('आपातकालीन सहायता'), findsOneWidget);
    final hindiDial = find.text('112 डायलर खोलें (भारत)');
    await tester.ensureVisible(hindiDial);
    await tester.pumpAndSettle();
    await tester.tap(hindiDial);
    await tester.pumpAndSettle();
    expect(calls, isEmpty);
    await tester.tap(find.text('डायलर खोलें'));
    await tester.pumpAndSettle();
    expect(calls, [indiaEmergencyDialUri()]);
    expect(find.text('डायलर नहीं खुल सका। यदि भारत में हैं तो फोन ऐप खोलकर 112 डायल करें।'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
