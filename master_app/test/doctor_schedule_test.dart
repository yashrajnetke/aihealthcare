import 'package:aihplus/doctor_schedule.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
void main(){
  testWidgets('doctor schedule displays shared slot and withdraws only unbooked entries',(tester)async{
    bool withdrawn=false;
    final start=DateTime.now().add(const Duration(days:1)).millisecondsSinceEpoch;
    await tester.pumpWidget(MaterialApp(home:DoctorSchedule(api:(name,args)async{
      if(name=='withdrawPlusDoctorSlotV1'){
        expect(args,{'id':'slot1','reviewed':true});
        withdrawn=true;return {'state':'withdrawn'};
      }
      expect(name,'listPlusDoctorScheduleV1');
      return {'slots':[
        {'id':'slot1','startMs':start,'facility':'Synthetic clinic','state':withdrawn?'withdrawn':'available'},
        {'id':'slot2','startMs':start+1800000,'facility':'Synthetic clinic','state':'confirmed'},
      ]};
    })));
    await tester.pumpAndSettle();
    expect(find.text('Withdraw'),findsOneWidget);
    await tester.tap(find.text('Withdraw'));await tester.pumpAndSettle();
    await tester.tap(find.text('Confirm'));await tester.pumpAndSettle();
    expect(withdrawn,isTrue);
    expect(find.text('Slot withdrawn.'),findsOneWidget);
    expect(find.text('Withdraw'),findsNothing);
  });
}
