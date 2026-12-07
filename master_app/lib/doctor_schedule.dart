import 'package:flutter/material.dart';

typedef ScheduleApi = Future<Map<String,dynamic>> Function(String name,Map<String,dynamic> data);
class DoctorSchedule extends StatefulWidget{
  const DoctorSchedule({super.key,required this.api});
  final ScheduleApi api;
  @override State<DoctorSchedule> createState()=>_DoctorScheduleState();
}
class _DoctorScheduleState extends State<DoctorSchedule>{
  bool busy=false;
  String message='';
  List<Map<String,dynamic>> slots=[];
  @override void initState(){super.initState();WidgetsBinding.instance.addPostFrameCallback((_){if(mounted)refresh();});}
  Future<void> run(Future<void> Function() work)async{
    if(busy)return;
    setState((){busy=true;message='';});
    try{await work();}
    catch(_){if(mounted)setState((){slots=[];message='Schedule could not be verified. Refresh or contact your administrator.';});}
    finally{if(mounted)setState(()=>busy=false);}
  }
  Future<void> load()async{
    final response=await widget.api('listPlusDoctorScheduleV1',{});
    final rows=(response['slots'] as List).map((r)=>Map<String,dynamic>.from(r as Map)).toList();
    if(mounted)setState(()=>slots=rows);
  }
  Future<void> refresh()=>run(load);
  Future<void> publish()async{
    if(busy)return;
    final now=DateTime.now();
    final day=await showDatePicker(context:context,initialDate:now,firstDate:now,lastDate:now.add(const Duration(days:89)));
    if(day==null||!mounted)return;
    final time=await showTimePicker(context:context,initialTime:const TimeOfDay(hour:10,minute:0));
    if(time==null||!mounted)return;
    final at=DateTime(day.year,day.month,day.day,time.hour,time.minute);
    if(at.millisecondsSinceEpoch%(30*60*1000)!=0||!at.isAfter(DateTime.now())){
      setState(()=>message='Select a future half-hour aligned time.');return;
    }
    if(!await confirm('Publish this slot?','Confirm that the clinic and doctor are available at this time. Patients will be able to request it.')||!mounted)return;
    await run(()async{await widget.api('publishPlusDoctorSlotV1',{'startMs':at.millisecondsSinceEpoch,'reviewed':true});await load();if(mounted)setState(()=>message='Slot published to the shared patient appointment directory.');});
  }
  Future<bool> confirm(String title,String detail)async=>await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(title:Text(title),content:Text(detail),actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('Back')),FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('Confirm'))]))==true;
  Future<void> withdraw(Map<String,dynamic> r)async{
    if(!await confirm('Withdraw unbooked slot?','This will remove the slot from patient availability.')||!mounted)return;
    await run(()async{await widget.api('withdrawPlusDoctorSlotV1',{'id':r['id'],'reviewed':true});await load();if(mounted)setState(()=>message='Slot withdrawn.');});
  }
  @override Widget build(BuildContext context)=>Scaffold(
    appBar:AppBar(title:const Text('Consultation schedule'),actions:[IconButton(tooltip:'Refresh schedule',onPressed:busy?null:refresh,icon:const Icon(Icons.refresh))]),
    body:SafeArea(child:ListView(padding:const EdgeInsets.all(16),children:[
      const Text('Publish only confirmed clinic availability. Requests and confirmed bookings cannot be withdrawn here.'),
      const SizedBox(height:12),
      FilledButton.icon(onPressed:busy?null:publish,icon:const Icon(Icons.event_available),label:const Text('Publish appointment slot')),
      if(busy)const LinearProgressIndicator(),
      if(message.isNotEmpty)Semantics(liveRegion:true,child:Text(message)),
      if(!busy&&slots.isEmpty&&message.isEmpty)const Text('No upcoming slots returned.'),
      for(final r in slots)Card(child:ListTile(
        title:Text(MaterialLocalizations.of(context).formatMediumDate(DateTime.fromMillisecondsSinceEpoch((r['startMs'] as num).toInt()).toLocal())+' · '+TimeOfDay.fromDateTime(DateTime.fromMillisecondsSinceEpoch((r['startMs'] as num).toInt()).toLocal()).format(context)),
        subtitle:Text([r['facility'],r['state']].join(' · ')),
        trailing:r['state']=='available'?TextButton(onPressed:busy?null:()=>withdraw(r),child:const Text('Withdraw')):null,
      )),
    ])));
}
