import 'package:aihealthcare/dashboard_motion_icon.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('Icon motion is finite and keeps its layout and tap action', (t) async {
    var taps = 0;
    await t.pumpWidget(MaterialApp(home: Scaffold(body: Center(
      child: TextButton.icon(
        onPressed: () => taps++,
        icon: const DashboardMotionIcon(Icons.medical_services_outlined,
          size: 24, motion: DashboardSymbolMotion.pop),
        label: const Text('Doctors'),
      ),
    ))));
    final symbol = find.byType(DashboardMotionIcon);
    final transform = find.descendant(of: symbol, matching: find.byType(Transform));
    await t.pump();
    final originalSize = t.getSize(symbol);
    await t.pump(const Duration(milliseconds: 240));
    expect(t.widget<Transform>(transform.first).transform.storage[0], greaterThan(1));
    expect(t.getSize(symbol), originalSize);
    await t.pumpAndSettle();
    expect(t.widget<Transform>(transform.first).transform.storage[0], closeTo(1, 0.0001));
    await t.tap(symbol);
    await t.pumpAndSettle();
    expect(taps, 1);
    expect(t.getSize(symbol), originalSize);
    expect(t.takeException(), isNull);
  });

  testWidgets('Reduced motion leaves the existing icon static and accessible', (t) async {
    await t.pumpWidget(MaterialApp(
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(disableAnimations: true),
        child: child!,
      ),
      home: const Scaffold(body: Center(
        child: DashboardMotionIcon(Icons.bloodtype_outlined, size: 24),
      )),
    ));
    final symbol = find.byType(DashboardMotionIcon);
    expect(find.byIcon(Icons.bloodtype_outlined), findsOneWidget);
    expect(find.descendant(of: symbol, matching: find.byType(Transform)), findsNothing);
    await t.pumpAndSettle();
    expect(t.takeException(), isNull);
  });
}
