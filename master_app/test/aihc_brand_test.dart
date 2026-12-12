import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import '../lib/aihc_brand.dart';

void main() {
  testWidgets('Plus has distinct accessible logo identity', (tester) async {
    final handle = tester.ensureSemantics();
    await tester.pumpWidget(const MaterialApp(home: AihcLogo()));
    expect(find.bySemanticsLabel('AIHC Plus logo'), findsOneWidget);
    expect(find.bySemanticsLabel('AIHC logo'), findsNothing);
    handle.dispose();
  });
  testWidgets('brand animation settles and respects reduced motion', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: AnimatedAihcLogo()));
    expect(find.byType(AihcLogo), findsOneWidget);
    await tester.pumpAndSettle();
    expect(tester.widget<Opacity>(find.descendant(of: find.byType(AnimatedAihcLogo),
      matching: find.byType(Opacity))).opacity, 1);
    await tester.pumpWidget(const MaterialApp(home: MediaQuery(
      data: MediaQueryData(disableAnimations: true), child: AnimatedAihcLogo())));
    expect(find.byType(TweenAnimationBuilder<double>), findsNothing);
  });
  testWidgets('staff splash identifies product and connection status', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: Scaffold(
      body: BrandSplash(status: 'Connecting', plus: true))));
    expect(find.text('AI Health Care Plus'), findsOneWidget);
    expect(find.text('Connecting'), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
