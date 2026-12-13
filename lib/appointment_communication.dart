import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import 'care_screen_components.dart';
import 'dashboard_motion_icon.dart';
import 'action_feedback.dart';

typedef CommunicationApi=Future<Map<String,dynamic>> Function(String name,Map<String,dynamic> args);
class AppointmentCommunication extends StatefulWidget{
  const AppointmentCommunication({super.key,required this.api,required this.appointmentId});
  final CommunicationApi api;
  final String appointmentId;
  @override State<AppointmentCommunication> createState()=>_AppointmentCommunicationState();
}
class _AppointmentCommunicationState extends State<AppointmentCommunication>{
  bool busy=false,enabled=false,consentEnabled=false,canEnable=false;
  String role='',message='';
  String? selected,token;
  final random=Random.secure();
  List<String> topics=[];
  List<Map<String,dynamic>> messages=[];
  Timer? timer;
  DateTime? retryAfter;
  @override void initState(){
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_){if(mounted)refresh();});
    timer=Timer.periodic(const Duration(seconds:5),(_){
      if(!mounted||busy||WidgetsBinding.instance.lifecycleState!=AppLifecycleState.resumed||ModalRoute.of(context)?.isCurrent!=true||retryAfter?.isAfter(DateTime.now())==true)return;
      refresh();
    });
  }
  @override void dispose(){timer?.cancel();super.dispose();}
  Future<Map<String,dynamic>> call(String name,Map<String,dynamic> args)=>widget.api(name,{'appointmentId':widget.appointmentId,...args});
  Future<void> run(Future<void> Function() work,{bool notify=false})async{
    if(busy)return;
    setState((){busy=true;if(notify)message='';});
    try{await work();if(mounted)setState(()=>retryAfter=null);}
    catch(_){if(mounted)setState((){enabled=false;consentEnabled=false;canEnable=false;role='';messages=[];topics=[];message='Communication unavailable. Contact the clinic directly.';retryAfter=DateTime.now().add(const Duration(seconds:30));});}
    finally{if(mounted){setState(()=>busy=false);if(notify)showActionFeedback(context,message);}}
  }
  Future<void> load()async{
    final r=await call('listAppointmentCommunicationV1',{});
    final nextTopics=(r['topics'] as List).cast<String>();
    final next=(r['messages'] as List).map((x)=>Map<String,dynamic>.from(x as Map)).toList();
    if(mounted)setState((){role=r['role'] as String;enabled=r['enabled']==true;consentEnabled=r['consentEnabled']==true;canEnable=r['canEnable']==true;topics=nextTopics;messages=next;if(!topics.contains(selected)){selected=null;token=null;}message='';});
  }
  Future<void> refresh()=>run(load);
  Future<void> consent(bool value)async{
    final agreed=await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(
      title:Text(value?'Enable appointment communication?':'Stop sharing messages?'),
      content:Text(value?'Allow the assigned verified doctor to exchange administrative appointment messages. This is not clinical advice or an urgent contact service.':'The doctor will lose access to this conversation. Your previous messages are retained for your records.'),
      actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('Back')),FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('Confirm'))]));
    if(agreed!=true||!mounted)return;
    await run(()async{await call('setAppointmentCommunicationConsentV1',{'consent':value});try{await load();if(mounted)setState(()=>message='Communication preference saved.');}catch(_){if(mounted)setState((){enabled=false;consentEnabled=false;canEnable=false;role='';messages=[];topics=[];message='Preference saved. Refresh failed; verify access before continuing.';});}},notify:true);
  }
  Future<void> send()async{
    if(!enabled||selected==null)return;
    final text=selected!;
    token??=List.generate(24,(_)=>random.nextInt(256).toRadixString(16).padLeft(2,'0')).join();
    await run(()async{
      await call('sendAppointmentCommunicationV1',{'text':text,'token':token});
      if(mounted)setState((){selected=null;token=null;});
      try{await load();if(mounted)setState(()=>message='Message saved by server. Recipient delivery is not confirmed.');}catch(_){if(mounted)setState((){enabled=false;consentEnabled=false;canEnable=false;role='';messages=[];topics=[];message='Message saved by server. Refresh failed; check the conversation before sending again.';});}
    },notify:true);
  }
  @override Widget build(BuildContext context)=>Scaffold(
    appBar:AppBar(title:const Text('Appointment communication'),actions:[IconButton(tooltip:'Refresh messages',onPressed:busy?null:refresh,icon:const DashboardMotionIcon(Icons.refresh))]),
    body:SafeArea(child:ListView(padding:const EdgeInsets.all(20),children:[
      const CareBanner(eyebrow:'APPOINTMENT SUPPORT',title:'Clinic communication',description:'Manage administrative messages.',icon:Icons.chat_bubble_outline),
        const SizedBox(height:14),
        const CareNotice(title:'Before messaging',message:'Administrative messages only. No emergency monitoring, medical advice, prescriptions or medical documents. Contact the clinic directly for urgent needs.'),
        const SizedBox(height:14),
      if(role=='patient')SwitchListTile(value:consentEnabled,onChanged:busy||(!consentEnabled&&!canEnable)?null:consent,title:const Text('Allow assigned doctor communication')),
      if(!enabled&&role.isNotEmpty)const Text('Communication is currently disabled or the appointment is no longer eligible.'),
      for(final row in messages)Card(child:ListTile(title:Text(row['text'] as String),subtitle:Text(row['role']=='patient'?'Patient':'Doctor'))),
      if(enabled)...[
        const SizedBox(height:12),
        Text('Choose an administrative message',style:Theme.of(context).textTheme.titleMedium),
        for(final topic in topics)Padding(padding:const EdgeInsets.symmetric(vertical:3),child:OutlinedButton(onPressed:busy?null:()=>setState((){if(selected!=topic){selected=topic;token=null;}}),child:Text((selected==topic?'Selected: ':'')+topic))),
        FilledButton(onPressed:busy||selected==null?null:send,child:const Text('Send message')),
      ],
      if(busy)const LinearProgressIndicator(),
      if(message.isNotEmpty)Semantics(liveRegion:true,child:Text(message)),
    ])));
}
