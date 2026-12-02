import 'package:aihplus/demo_main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main(){
  test('all four workspaces and 21 modules are seeded',(){
    final roles=seedDemo();
    expect(roles.map((r)=>r.name),['Hospital','Doctor','Blood Bank','Administration']);
    expect(roles.expand((r)=>r.modules).length,21);
    expect(roles[2].modules.first.records.length,32);
    expect(roles[0].modules.first.records.length,5);
  });
  testWidgets('demo rejects wrong credentials and opens dashboard with correct ones',(tester)async{
    await tester.pumpWidget(const DemoApp());
    await tester.enterText(find.byKey(const Key('demo-password')),'wrong');
    await tester.ensureVisible(find.text('Enter developer dashboard'));
    await tester.tap(find.text('Enter developer dashboard'));
    await tester.pumpAndSettle();
    expect(find.text('Use the supplied offline demo credentials.'),findsOneWidget);
    await tester.enterText(find.byKey(const Key('demo-password')),demoPassword);
    await tester.ensureVisible(find.text('Enter developer dashboard'));
    await tester.tap(find.text('Enter developer dashboard'));
    await tester.pumpAndSettle();
    expect(find.text('Developer dashboard'),findsOneWidget);
    expect(find.text('Hospital'),findsOneWidget);
    expect(find.text('Doctor'),findsOneWidget);
    expect(find.text('Blood Bank'),findsOneWidget);
    expect(find.text('Administration'),findsOneWidget);
    await tester.tap(find.text('Hospital'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Bed inventory'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Update demo state').first);
    await tester.tap(find.text('Update demo state').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Unavailable').last);
    await tester.pumpAndSettle();
    expect(find.text('Unavailable'),findsOneWidget);
    await tester.pageBack();await tester.pumpAndSettle();
    await tester.pageBack();await tester.pumpAndSettle();
    await tester.tap(find.text('Administration'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Security and audit logs'));
    await tester.tap(find.text('Security and audit logs'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Available → Unavailable'),findsOneWidget);
  });
}
