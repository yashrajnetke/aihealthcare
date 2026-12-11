import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import '../lib/clinical_records.dart';

Map<String,dynamic> response(List<Map<String,dynamic>> records,{int? omitted})=>{
  'role':'patient','consentEnabled':false,'canIssue':false,'records':records,
  if(omitted!=null)'omittedCount':omitted,
};
final syntheticRecord=<String,dynamic>{
  'id':'example','kind':'report','title':'Synthetic report','body':'Synthetic content',
  'author':{'name':'Example clinician','facility':'Example hospital','council':'EXAMPLE','registrationNumber':'SYNTHETIC-1'},
  'sequence':1,'createdMs':1760000000000,
};
void main(){
  testWidgets('partial clinical history warns while preserving valid records and clears on refresh',(tester)async{
    var result=response([syntheticRecord],omitted:2);
    await tester.pumpWidget(MaterialApp(home:ClinicalRecords(appointmentId:'visit',api:(name,args)async{
      expect(name,'listClinicalRecordsV1');
      expect(args['appointmentId'],'visit');
      return result;
    })));
    await tester.pumpAndSettle();
    expect(find.textContaining('2 clinical record(s) could not be displayed'),findsOneWidget);
    expect(find.text('Synthetic report'),findsOneWidget);
    result=response([syntheticRecord]); // Legacy backend without omittedCount.
    await tester.tap(find.byTooltip('Refresh clinical records'));
    await tester.pumpAndSettle();
    expect(find.textContaining('could not be displayed'),findsNothing);
    expect(find.text('Synthetic report'),findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });
  testWidgets('all omitted records do not produce a misleading empty history; failure clears warning',(tester)async{
    var fail=false;
    await tester.pumpWidget(MaterialApp(home:ClinicalRecords(appointmentId:'visit',api:(name,args)async{
      if(fail)throw StateError('synthetic network error');
      return response([],omitted:3);
    })));
    await tester.pumpAndSettle();
    expect(find.textContaining('3 clinical record(s) could not be displayed'),findsOneWidget);
    expect(find.text('No clinical records returned.'),findsNothing);
    fail=true;
    await tester.tap(find.byTooltip('Refresh clinical records'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Clinical records unavailable'),findsOneWidget);
    expect(find.textContaining('could not be displayed'),findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
