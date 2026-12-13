import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:aihealthcare/health_tracker.dart';

class FakeTrackerSource extends HealthTrackerSource {
  int reads=0;
  bool grant=true;
  int? count=0;
  Completer<int?>? pending;
  @override Future<void> prepare() async {}
  @override Future<bool> authorize(bool steps) async=>grant;
  @override Future<bool> hasReadPermission(bool steps) async=>grant;
  @override Future<int?> totalSteps(DateTime start,DateTime end) async{
    reads++;return pending==null?count:await pending!.future;
  }
  @override Future<WellnessHeartReading?> latestHeart(DateTime start,DateTime end) async{
    reads++;return WellnessHeartReading(72,end,end,'Test source');
  }
}

Future<void> readMetric(WidgetTester t,String label) async{
  final button=find.text(label);
  await t.ensureVisible(button);await t.pumpAndSettle();
  await t.tap(button);await t.pumpAndSettle();
  await t.tap(find.text('Allow read'));await t.pump();
}

void main(){
  test('Latest valid reading selected without sorting or accepting future readings',(){
    final start=DateTime(2026,12,13),end=DateTime(2026,12,13,12);
    final old=start.add(const Duration(hours:1));
    final later=start.add(const Duration(hours:2));
    final future=end.add(const Duration(seconds:1));
    final result=latestWellnessHeart([
      WellnessHeartReading(88,future,future,'Future'),
      WellnessHeartReading(72,later,later,'Latest'),
      WellnessHeartReading(double.nan,end,end,'Invalid'),
      WellnessHeartReading(70,old,old,'Old'),
    ],start,end);
    expect(result?.source,'Latest');
    expect(latestWellnessHeart([],start,end),isNull);
    expect(sameHealthDay(start,end),isTrue);
    expect(sameHealthDay(start,end.add(const Duration(days:1))),isFalse);
  });
  testWidgets('Read-only tracker preserves both metrics and distinguishes zero from unavailable',(t) async{
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    final fake=FakeTrackerSource();
    await t.pumpWidget(MaterialApp(home:HealthTracker(source:fake)));
    await t.pumpAndSettle();
    expect(find.text('No reading loaded'),findsNWidgets(2));
    await readMetric(t,'Read today’s steps');await t.pumpAndSettle();
    expect(find.text('0'),findsOneWidget);
    await readMetric(t,'Read latest heart rate');await t.pumpAndSettle();
    expect(find.text('0'),findsOneWidget);
    expect(find.text('72.0 bpm'),findsOneWidget);
    final clear=find.text('Clear displayed data');
    await t.ensureVisible(clear);await t.tap(clear);await t.pumpAndSettle();
    expect(find.text('No reading loaded'),findsNWidgets(2));
    await t.pumpWidget(const SizedBox.shrink());
  });
  testWidgets('Denied permission does not trigger a data read',(t) async{
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    final fake=FakeTrackerSource()..grant=false;
    await t.pumpWidget(MaterialApp(home:HealthTracker(source:fake)));
    await t.pumpAndSettle();
    await readMetric(t,'Read today’s steps');await t.pumpAndSettle();
    expect(fake.reads,0);
    expect(find.textContaining('read permission was not granted'),findsOneWidget);
    await t.pumpWidget(const SizedBox.shrink());
  });
  for(final brightness in Brightness.values){
    testWidgets('Tracker fits 320dp and large text in ${brightness.name}',(t) async{
      await t.binding.setSurfaceSize(const Size(320,640));
      addTearDown(()=>t.binding.setSurfaceSize(null));
      await t.pumpWidget(MaterialApp(theme:ThemeData(brightness:brightness),
        builder:(context,child)=>MediaQuery(data:MediaQuery.of(context).copyWith(textScaler:TextScaler.linear(2)),child:child!),
        home:HealthTracker(source:FakeTrackerSource())));
      await t.pumpAndSettle();
      for(final label in ['Read today’s steps','Read latest heart rate','Clear displayed data','Privacy and safety']){
        await t.ensureVisible(find.text(label));await t.pumpAndSettle();
        expect(find.text(label).hitTestable(),findsOneWidget);
        expect(t.takeException(),isNull);
      }
    });
  }
}
