import 'package:aihealthcare/private_care_planner.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('only actual calendar dates and bounded aliases are accepted', () {
    expect(validCareDate('2027-02-28'),isTrue);
    expect(validCareDate('2027-02-30'),isFalse);
    expect(validCareLabel('Family member 1'),isTrue);
    expect(validCareLabel(''),isFalse);
    expect(validCareLabel('Name\nOther'),isFalse);
    expect(careId().length,48);
  });
  testWidgets('private plan list loads from authenticated callable', (tester) async {
    await tester.binding.setSurfaceSize(const Size(800,1000));
    addTearDown(()=>tester.binding.setSurfaceSize(null));
    final calls=<String>[];
    await tester.pumpWidget(MaterialApp(home:PrivateCarePlanner(callOverride:(name,args) async {
      calls.add(name);
      expect(args,isEmpty);
      return {'plans':[{'id':List.filled(48,'a').join(),'kind':'bloodCare','role':'family',
        'label':'Family member 1','dates':['2027-01-01','2027-01-08']}]};
    })));
    await tester.ensureVisible(find.text('Load my care plans'));
    await tester.tap(find.text('Load my care plans'));
    await tester.pumpAndSettle();
    expect(calls,['listPrivateCarePlansV1']);
    expect(find.text('Family member 1 · Blood care / transfusion visit'),findsOneWidget);
    expect(find.text('2 recorded visit dates'),findsOneWidget);
  });

  testWidgets('Spark care plans explicitly identify separate private storage', (tester) async {
    await tester.binding.setSurfaceSize(const Size(800,1200));
    addTearDown(()=>tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(MaterialApp(home:PrivateCarePlanner(spark:true,
      callOverride:(name,args) async => {'plans':[]})));
    expect(find.textContaining('Spark private storage'),findsOneWidget);
    expect(find.text('Use private care plans'),findsNothing);
    await tester.ensureVisible(find.text('Load my care plans'));
    await tester.tap(find.text('Load my care plans'));
    await tester.pumpAndSettle();
    expect(find.text('No saved care plans.'),findsOneWidget);
  });
}
