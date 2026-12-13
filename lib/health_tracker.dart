import 'dart:async';
import 'dart:io';
import 'package:flutter/material.dart';
import 'package:health/health.dart';
import 'package:permission_handler/permission_handler.dart';
import 'auth_theme.dart';
import 'care_screen_components.dart';
import 'dashboard_motion_icon.dart';

/// Accept only readings whose complete time interval belongs to this query.
/// This is data integrity validation, not a clinical heart-rate assessment.
bool validHeartRateReading(num value, DateTime from, DateTime to,
    DateTime start, DateTime end) =>
    value.isFinite && value > 0 && !end.isBefore(start) &&
    !from.isBefore(start) && !to.isBefore(from) && !to.isAfter(end);

/// A query may publish only while the same foreground read is current.
/// Authorization dialogs run before begin(), so granting permission does
/// not accidentally invalidate the subsequent foreground query.
class HealthReadGuard {
  int _generation = 0;
  int begin() => ++_generation;
  void invalidate() { _generation++; }
  bool accepts(int operation, AppLifecycleState? state) =>
      operation == _generation && state == AppLifecycleState.resumed;
}


bool sameHealthDay(DateTime a, DateTime b) {
  final x=a.toLocal(), y=b.toLocal();
  return x.year==y.year && x.month==y.month && x.day==y.day;
}

class WellnessHeartReading {
  const WellnessHeartReading(this.bpm,this.from,this.at,this.source);
  final double bpm;
  final DateTime from,at;
  final String source;
}

/// One pass, without sorting or manufacturing values for empty records.
WellnessHeartReading? latestWellnessHeart(Iterable<WellnessHeartReading> readings,
    DateTime start,DateTime end) {
  WellnessHeartReading? latest;
  for(final reading in readings) {
    if(!validHeartRateReading(reading.bpm,reading.from,reading.at,start,end)) continue;
    if(latest==null || reading.at.isAfter(latest.at)) latest=reading;
  }
  return latest;
}

class WellnessReadFailure implements Exception {
  const WellnessReadFailure(this.message);
  final String message;
}

/// Injectable adapter; only read permissions and today's aggregate are used.
class HealthTrackerSource {
  final Health _health = Health();
  Future<void> prepare() async {
    if(!Platform.isAndroid) throw const WellnessReadFailure('Health Connect is only available on supported Android devices.');
    await _health.configure();
    final sdk=await _health.getHealthConnectSdkStatus();
    if(sdk!=HealthConnectSdkStatus.sdkAvailable) {
      throw const WellnessReadFailure('Health Connect is unavailable. Check Android settings or install/update Health Connect.');
    }
  }
  List<HealthDataType> _types(bool steps)=>[steps?HealthDataType.STEPS:HealthDataType.HEART_RATE];
  Future<bool> hasReadPermission(bool steps) async =>
    await _health.hasPermissions(_types(steps),permissions:[HealthDataAccess.READ])==true;
  Future<bool> authorize(bool steps) async {
    if(steps && !await Permission.activityRecognition.request().isGranted) {
      throw const WellnessReadFailure('Activity permission was not granted. Review Android permissions and retry.');
    }
    if(!await hasReadPermission(steps)) {
      await _health.requestAuthorization(_types(steps),permissions:[HealthDataAccess.READ]);
    }
    return hasReadPermission(steps);
  }
  Future<int?> totalSteps(DateTime start,DateTime end) =>
    _health.getTotalStepsInInterval(start,end);
  Future<WellnessHeartReading?> latestHeart(DateTime start,DateTime end) async {
    final records=await _health.getHealthDataFromTypes(types:_types(false),startTime:start,endTime:end);
    return latestWellnessHeart(records.where((r)=>r.type==HealthDataType.HEART_RATE && r.value is NumericHealthValue)
      .map((r)=>WellnessHeartReading((r.value as NumericHealthValue).numericValue.toDouble(),
        r.dateFrom,r.dateTo,r.sourceName)),start,end);
  }
}

class HealthTracker extends StatefulWidget {
  const HealthTracker({super.key,this.source});
  final HealthTrackerSource? source;
  @override State<HealthTracker> createState()=>_HealthTrackerState();
}

class _HealthTrackerState extends State<HealthTracker> with WidgetsBindingObserver {
  late final HealthTrackerSource health=widget.source??HealthTrackerSource();
  // Serializes the native operation even if a user leaves and reopens this screen.
  static bool _nativeReadActive=false;
  bool busy=false, ready=false, consenting=false;
  int? steps;
  WellnessHeartReading? heart;
  DateTime? stepsReadAt,heartReadAt;
  String status='', connection='Connection not yet checked';
  final readGuard=HealthReadGuard();
  int requestEpoch=0;
  Timer? dayTimer, slowTimer;

  @override void initState(){
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }
  @override void dispose(){
    requestEpoch++;
    readGuard.invalidate();
    dayTimer?.cancel();
    slowTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  void clearReadings(){
    steps=null;heart=null;stepsReadAt=null;heartReadAt=null;
    dayTimer?.cancel();
  }
  bool get foreground=>WidgetsBinding.instance.lifecycleState==AppLifecycleState.resumed;
  bool current(int request)=>mounted && request==requestEpoch;
  bool queryCurrent(int request,int operation)=>current(request) &&
    readGuard.accepts(operation,WidgetsBinding.instance.lifecycleState) &&
    ModalRoute.of(context)?.isCurrent!=false;

  void clear(){
    setState((){
      requestEpoch++;readGuard.invalidate();clearReadings();
      status='Readings cleared.';
    });
  }
  void scheduleDayExpiry(){
    dayTimer?.cancel();
    final now=DateTime.now();
    final midnight=DateTime(now.year,now.month,now.day+1);
    dayTimer=Timer(midnight.difference(now),(){
      if(mounted)setState((){readGuard.invalidate();clearReadings();status='A new day has started. Read today’s data again.';});
    });
  }
  @override void didChangeAppLifecycleState(AppLifecycleState state){
    if(state==AppLifecycleState.paused || state==AppLifecycleState.hidden || state==AppLifecycleState.detached){
      setState((){
        readGuard.invalidate();clearReadings();ready=false;connection='Connection not yet checked';
        status='Readings cleared while the app was inactive. Refresh to view them.';
      });
    }
  }

  Future<void> read(bool readSteps) async {
    if(busy||consenting)return;
    final request=++requestEpoch;
    setState(()=>consenting=true);
    var ownsNative=false;
    try {
      final agreed=await showDialog<bool>(context:context,useRootNavigator:false,builder:(context)=>AlertDialog(
        title:Text(readSteps?'Read your step count?':'Read your heart rate?'),
        content:const Text('Read today’s data from Android Health Connect on this device. It may include data synced by your wearable or entered manually. No health data is uploaded to Firebase or sent to AI.'),
        actions:[
          TextButton(onPressed:()=>Navigator.pop(context,false),child:const Text('Cancel')),
          FilledButton(onPressed:()=>Navigator.pop(context,true),child:const Text('Allow read')),
        ]));
      if(agreed!=true || !current(request))return;
      if(_nativeReadActive){
        setState(()=>status='A previous Health Connect request is still pending. Retry when it finishes.');
        return;
      }
      _nativeReadActive=true;ownsNative=true;
      setState((){
        consenting=false;busy=true;
        if(readSteps){steps=null;stepsReadAt=null;}else{heart=null;heartReadAt=null;}
        if((stepsReadAt!=null&&!sameHealthDay(stepsReadAt!,DateTime.now())) ||
           (heartReadAt!=null&&!sameHealthDay(heartReadAt!,DateTime.now())))clearReadings();
        status='';ready=false;connection='Checking Health Connect…';
      });
      // Never launch a second native dialog while an earlier one is outstanding.
      // This watchdog reports a slow operation, not a false failure.
      slowTimer=Timer(const Duration(seconds:15),(){
        if(current(request))setState(()=>status='Waiting for Health Connect. Complete any Android permission prompt.');
      });
      await health.prepare();
      if(!current(request))return;
      setState((){ready=true;connection='Health Connect available';});
      if(!await health.authorize(readSteps)){
        throw const WellnessReadFailure('Health Connect read permission was not granted. Review it in Android settings.');
      }
      if(!current(request))return;
      if(!foreground || ModalRoute.of(context)?.isCurrent==false){
        setState(()=>status='Return to the app and refresh to view readings.');return;
      }
      final operation=readGuard.begin();
      final now=DateTime.now(), start=DateTime(now.year,now.month,now.day);
      slowTimer?.cancel();
      slowTimer=Timer(const Duration(seconds:20),(){
        if(queryCurrent(request,operation))setState((){
          readGuard.invalidate();
          status='Health Connect read timed out. No new reading is confirmed. Retry when the pending request finishes.';
        });
      });
      final count=readSteps?await health.totalSteps(start,now):null;
      final reading=readSteps?null:await health.latestHeart(start,now);
      if(!queryCurrent(request,operation))return;
      // Check permission again before publishing and clear any previously
      // displayed metric whose access is no longer granted.
      final granted=await health.hasReadPermission(readSteps);
      final otherPresent=readSteps?heart!=null:steps!=null;
      final otherGranted=!otherPresent || await health.hasReadPermission(!readSteps);
      if(!queryCurrent(request,operation))return;
      if(!granted)throw const WellnessReadFailure('Read permission is no longer granted. Refresh after reviewing Android settings.');
      if(!sameHealthDay(now,DateTime.now())){
        setState((){clearReadings();status='The date changed during this read. Refresh today’s data.';});return;
      }
      setState((){
        if(!otherGranted){
          if(readSteps){heart=null;heartReadAt=null;}else{steps=null;stepsReadAt=null;}
        }
        ready=true;connection='Health Connect available';
        if(readSteps){
          steps=count!=null&&count>=0?count:null;
          stepsReadAt=steps==null?null:now;
          status=steps==null?'No valid step total returned. Sync your fitness app and retry.':'';
        }else{
          heart=reading!=null&&validHeartRateReading(reading.bpm,reading.from,reading.at,start,now)?reading:null;
          heartReadAt=heart==null?null:now;
          status=heart==null?'No valid heart rate reading returned for today. Sync your wearable or health app and retry.':'';
        }
        scheduleDayExpiry();
      });
    } on WellnessReadFailure catch(error){
      if(current(request))setState((){clearReadings();ready=false;connection='Access not verified';status=error.message;});
    } catch(_){
      if(current(request))setState((){clearReadings();ready=false;connection='Access not verified';
        status='Unable to read Health Connect. Check installation, sync and permissions, then retry.';});
    } finally {
      slowTimer?.cancel();
      if(ownsNative)_nativeReadActive=false;
      if(mounted)setState((){busy=false;consenting=false;});
    }
  }

  String formatTime(BuildContext context,DateTime at){
    final local=at.toLocal();
    return '${MaterialLocalizations.of(context).formatShortDate(local)} · ${TimeOfDay.fromDateTime(local).format(context)}';
  }

  Widget metric(BuildContext context,{required IconData icon,required String label,required String value,required String detail}){
    final t=Theme.of(context),c=t.colorScheme;
    return DecoratedBox(decoration:BoxDecoration(color:c.surface,borderRadius:BorderRadius.circular(18),border:Border.all(color:c.outlineVariant)),
      child:Padding(padding:const EdgeInsets.all(14),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
        DashboardMotionIcon(icon,size:28,color:c.primary),
        const SizedBox(height:10),
        Text(label,style:t.textTheme.titleSmall),
        const SizedBox(height:8),
        Text(value,style:t.textTheme.headlineMedium?.copyWith(fontSize:32,fontWeight:FontWeight.w700,color:c.onSurface)),
        const SizedBox(height:8),
        Text(detail,style:t.textTheme.bodySmall?.copyWith(color:c.onSurfaceVariant)),
      ])));
  }

  @override Widget build(BuildContext context){
    final base=authTheme(Theme.of(context)), dark=base.brightness==Brightness.dark;
    final c=dark?base.colorScheme.copyWith(surfaceContainerLowest:const Color(0xff10151d),
      surface:const Color(0xff1b2430),primaryContainer:const Color(0xff382334),outlineVariant:const Color(0xff303b49)):base.colorScheme;
    final theme=base.copyWith(colorScheme:c);
    return Theme(data:theme,child:Scaffold(backgroundColor:c.surfaceContainerLowest,
      appBar:AppBar(title:const Text('Health tracker'),backgroundColor:c.surfaceContainerLowest,foregroundColor:c.onSurface),
      body:SafeArea(child:SingleChildScrollView(padding:const EdgeInsets.all(20),child:Center(child:ConstrainedBox(
        constraints:const BoxConstraints(maxWidth:540),child:Builder(builder:(context)=>Column(
          crossAxisAlignment:CrossAxisAlignment.stretch,children:[
          const CareBanner(eyebrow:'YOUR DAILY WELLNESS',title:'Stay active. Stay healthy.',
            description:'View your synced wellness readings.',icon:Icons.favorite_outline),
          const SizedBox(height:14),
          DecoratedBox(decoration:BoxDecoration(color:c.surface,borderRadius:BorderRadius.circular(14),border:Border.all(color:c.outlineVariant)),
            child:ListTile(leading:DashboardMotionIcon(Icons.favorite_border,color:c.primary),
              title:const Text('Health Connect'),subtitle:Text(connection),
              trailing:Icon(ready?Icons.check_circle_outline:Icons.info_outline,color:c.primary))),
          const SizedBox(height:20),
          const CareSectionTitle('Your wellness overview'),
          const SizedBox(height:12),
          LayoutBuilder(builder:(context,limits){
            final a=metric(context,icon:Icons.directions_walk,label:'Today’s steps',
              value:steps?.toString()??'—',detail:stepsReadAt==null?'No reading loaded':
                'Daily aggregate · Read at ${formatTime(context,stepsReadAt!)}');
            final b=metric(context,icon:Icons.favorite_outline,label:'Latest heart rate today',
              value:heart==null?'— bpm':'${heart!.bpm.toStringAsFixed(1)} bpm',
              detail:heart==null?'No reading loaded':
                'Recorded: ${formatTime(context,heart!.at)}\nSource: ${heart!.source.isEmpty?"Health Connect":heart!.source}\nRead at: ${formatTime(context,heartReadAt!)}');
            return limits.maxWidth<300||MediaQuery.textScalerOf(context).scale(14)>18
              ?Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[a,const SizedBox(height:12),b])
              :IntrinsicHeight(child:Row(crossAxisAlignment:CrossAxisAlignment.stretch,children:[Expanded(child:a),const SizedBox(width:12),Expanded(child:b)]));
          }),
          const SizedBox(height:20),
          const CareSectionTitle('Health data'),
          const SizedBox(height:10),
          FilledButton(onPressed:busy||consenting?null:()=>read(true),child:const Row(mainAxisAlignment:MainAxisAlignment.center,children:[
            DashboardMotionIcon(Icons.directions_walk),SizedBox(width:10),Flexible(child:Text('Read today’s steps',textAlign:TextAlign.center)),
          ])),
          const SizedBox(height:10),
          OutlinedButton(onPressed:busy||consenting?null:()=>read(false),child:const Row(mainAxisAlignment:MainAxisAlignment.center,children:[
            DashboardMotionIcon(Icons.favorite_outline),SizedBox(width:10),Flexible(child:Text('Read latest heart rate',textAlign:TextAlign.center)),
          ])),
          if(busy)...[const SizedBox(height:10),const LinearProgressIndicator(semanticsLabel:'Reading Health Connect')],
          if(status.isNotEmpty)...[const SizedBox(height:10),Semantics(liveRegion:true,child:Text(status))],
          TextButton(onPressed:clear,child:const Text('Clear displayed data')),
          const SizedBox(height:12),
          const CareNotice(title:'Privacy and safety',
            message:'Sync your compatible smartwatch or fitness app with Android Health Connect first. Read-only wellness data, not live medical monitoring or direct Bluetooth pairing. Permissions can be revoked in Android Health Connect settings. This screen does not store or upload readings. Seek medical care for concerning symptoms regardless of displayed readings.'),
        ])))))),
    ));
  }
}
