import 'package:aihealthcare/explore_dashboard.dart';
import 'package:aihealthcare/main.dart';
import 'package:aihealthcare/doctor_finder.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main(){
  testWidgets('Explore preserves all 26 service actions and emergency access', (t) async {
    await t.pumpWidget(const MaterialApp(home:Shell()));
    await t.tap(find.text('Explore'));
    await t.pumpAndSettle();
    final view=t.widget<ExploreDashboard>(find.byType(ExploreDashboard));
    final all=[...view.blood,...view.hospital,...view.everyday];
    expect(all.length,26);
    expect(all.map((s)=>s.id).toSet().length,26);
    for(final s in all) {
      expect(find.byKey(ValueKey('explore-${s.id}')),findsOneWidget);
    }
    final search=find.byKey(const ValueKey('explore-search'));
    await t.enterText(search,'find doctors');
    await t.pumpAndSettle();
    expect(find.byKey(const ValueKey('explore-emergency')),findsOneWidget);
    expect(find.byKey(const ValueKey('explore-doctors')),findsOneWidget);
    expect(find.byKey(const ValueKey('explore-donor-search')),findsNothing);
    final doctors=find.byKey(const ValueKey('explore-doctors'));
    await t.ensureVisible(doctors);
    await t.tap(doctors);
    await t.pumpAndSettle();
    expect(find.byType(DoctorFinder),findsOneWidget);
    expect(t.takeException(),isNull);
  });
  for(final brightness in Brightness.values){
    for(final scale in [1.0,2.0]){
      testWidgets('Explore fits 320dp ${brightness.name} $scale text',(t)async{
        await t.binding.setSurfaceSize(const Size(320,640));
        addTearDown(()=>t.binding.setSurfaceSize(null));
        var taps=0;
        final items=[ExploreService('private-blood',Icons.bloodtype_outlined,'Prepare a blood request','Save and share a private request; not a live dispatch',()=>taps++),
          ExploreService('long',Icons.calendar_month_outlined,'Family and recurring care planner','Record confirmed care dates for yourself or family',()=>taps++)];
        await t.pumpWidget(MaterialApp(theme:ThemeData(brightness:brightness),
          builder:(context,child)=>MediaQuery(data:MediaQuery.of(context).copyWith(textScaler:TextScaler.linear(scale)),child:child!),
          home:Scaffold(body:SingleChildScrollView(padding:const EdgeInsets.all(20),child:ExploreDashboard(onEmergency:()=>taps++,blood:items,hospital:const [],everyday:const [])))));
        await t.pumpAndSettle();
        final entry=find.byKey(const ValueKey('explore-long'));
        await t.ensureVisible(entry);
        await t.pumpAndSettle();
        await t.tap(entry);
        expect(taps,1);
        await t.enterText(find.byKey(const ValueKey('explore-search')),'not found');
        await t.pumpAndSettle();
        expect(find.text('No matching services. Try another search.'),findsOneWidget);
        expect(find.byKey(const ValueKey('explore-emergency')),findsOneWidget);
        expect(t.takeException(),isNull);
      });
    }
  }
}
