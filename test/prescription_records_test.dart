import 'package:aihealthcare/prescription_records.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('validates bounded text and identifiers', () {
    expect(validPrescriptionId(newPrescriptionId()), isTrue);
    expect(prescriptionText('',120), isFalse);
    expect(prescriptionText('',500,optional:true), isTrue);
    expect(prescriptionText(List.filled(121,'a').join(),120), isFalse);
    expect(prescriptionDate(DateTime(2025,1,2)), '2025-01-02');
  });
  testWidgets('save requires consent and sends self-reported record', (tester) async {
    await tester.binding.setSurfaceSize(const Size(800,1000));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final calls=<String>[];
    Map<String,dynamic>? saved;
    await tester.pumpWidget(MaterialApp(home:PrescriptionRecords(callOverride:(name,args) async {
      calls.add(name);
      if(name=='savePrescriptionRecordV1'){
        expect(args['consent'],true);
        expect(args['title'],'Synthetic prescription');
        saved={'id':args['requestId'],'title':args['title'],'instructions':args['instructions'],
          'prescribedOn':args['prescribedOn'],'source':'self-reported'};
        return {'record':saved};
      }
      return {'records':saved==null?[]:[saved]};
    })));
    await tester.enterText(find.byType(TextField).first,'Synthetic prescription');
    expect(tester.widget<FilledButton>(find.widgetWithText(FilledButton,'Save private record')).onPressed,isNull);
    await tester.ensureVisible(find.byType(CheckboxListTile));
    await tester.tap(find.byType(CheckboxListTile));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Save private record'));
    await tester.tap(find.text('Save private record'));
    await tester.pumpAndSettle();
    expect(calls,['savePrescriptionRecordV1','listPrescriptionRecordsV1']);
    expect(find.text('Synthetic prescription'),findsOneWidget);
  });

  testWidgets('Spark prescription view clearly identifies self-reported separate records', (tester) async {
    await tester.binding.setSurfaceSize(const Size(800,1200));
    addTearDown(()=>tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(MaterialApp(home:PrescriptionRecords(spark:true,
      callOverride:(name,args) async => {'records':[]})));
    expect(find.textContaining('Spark private storage'),findsOneWidget);
    expect(find.text('Use private records'),findsNothing);
    await tester.ensureVisible(find.text('Load my records'));
    await tester.tap(find.text('Load my records'));
    await tester.pumpAndSettle();
    expect(find.text('No saved records.'),findsOneWidget);
  });
}
