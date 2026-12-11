import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import 'action_feedback.dart';

typedef ClinicalApi=Future<Map<String,dynamic>> Function(String name,Map<String,dynamic> args);
class ClinicalRecords extends StatefulWidget{
  const ClinicalRecords({super.key,required this.api,required this.appointmentId});
  final ClinicalApi api;
  final String appointmentId;
  @override State<ClinicalRecords> createState()=>_ClinicalRecordsState();
}
class _ClinicalRecordsState extends State<ClinicalRecords>{
  bool busy=false,enabled=false,canIssue=false;
  int omittedCount=0;
  String role='',message='';
  List<Map<String,dynamic>> records=[];
  Timer? timer;
  DateTime? retryAfter;
  String? pendingToken,pendingKind,pendingTitle,pendingBody;
  final random=Random.secure();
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
    catch(_){if(mounted)setState((){role='';enabled=false;canIssue=false;records=[];omittedCount=0;message='Clinical records unavailable. Verify consent, access and clinic details, then refresh.';retryAfter=DateTime.now().add(const Duration(seconds:30));});}
    finally{if(mounted){setState(()=>busy=false);if(notify)showActionFeedback(context,message);}}
  }
  Future<void> load()async{
    final r=await call('listClinicalRecordsV1',{});
    final next=(r['records'] as List).map((x)=>Map<String,dynamic>.from(x as Map)).toList();
    final omitted=r['omittedCount'];
    if(omitted!=null&&(omitted is! int||omitted<0||omitted>50))throw const FormatException('Invalid clinical record omission count');
    final missing=omitted is int?omitted:0;
    if(mounted)setState((){role=r['role'] as String;enabled=r['consentEnabled']==true;canIssue=r['canIssue']==true;records=next;omittedCount=missing;message='';});
  }
  Future<void> refresh()=>run(load);
  Future<void> consent(bool value)async{
    final confirmed=await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(
      title:Text(value?'Allow clinical record sharing?':'Revoke doctor access?'),
      content:Text(value?'Allow your assigned verified clinician to record and share consultation reports and prescriptions for this appointment. Only authorize the clinician you consulted.':'New access by the doctor will stop. Previously issued records remain in your patient history.'),
      actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('Back')),FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('Confirm'))]));
    if(confirmed!=true||!mounted)return;
    await run(()async{await call('setClinicalRecordConsentV1',{'enabled':value});try{await load();if(mounted)setState(()=>message='Record sharing preference saved.');}catch(_){if(mounted)setState((){role='';enabled=false;canIssue=false;records=[];omittedCount=0;message='Preference saved. Refresh failed; verify access before continuing.';});}},notify:true);
  }
  Future<void> issue(String kind)async{
    if(!canIssue||busy)return;
    String title=pendingKind==kind?(pendingTitle??''):'',body=pendingKind==kind?(pendingBody??''):'';
    bool reviewed=false;
    final result=await showDialog<Map<String,dynamic>>(context:context,builder:(ctx)=>StatefulBuilder(builder:(context,setLocal)=>AlertDialog(
      title:Text(kind=='report'?'Record consultation report':'Record clinician prescription'),
      content:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,children:[
        const Text('Enter only your own clinically reviewed documentation for this patient. The app does not generate diagnoses, medications or doses. This is a record, not a legally validated electronic prescription.'),
        TextFormField(initialValue:title,maxLength:120,decoration:const InputDecoration(labelText:'Title'),onChanged:(v)=>setLocal(()=>title=v)),
        TextFormField(initialValue:body,maxLength:8000,minLines:4,maxLines:8,decoration:const InputDecoration(labelText:'Clinician-authored record'),onChanged:(v)=>setLocal(()=>body=v)),
        CheckboxListTile(value:reviewed,onChanged:(v)=>setLocal(()=>reviewed=v==true),title:const Text('I reviewed this exact record and authorize sharing it with the patient.')),
      ])),actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('Back')),FilledButton(onPressed:reviewed&&title.trim().isNotEmpty&&body.trim().isNotEmpty?()=>Navigator.pop(ctx,{'kind':kind,'title':title.trim(),'body':body.trim(),'reviewed':true}):null,child:const Text('Record and share'))])));
    if(result==null||!mounted)return;
    if(pendingKind!=kind||pendingTitle!=result['title']||pendingBody!=result['body']||pendingToken==null){
      pendingToken=List.generate(24,(_)=>random.nextInt(256).toRadixString(16).padLeft(2,'0')).join();
      pendingKind=kind;pendingTitle=result['title'] as String;pendingBody=result['body'] as String;
    }
    await run(()async{await call('issueClinicalRecordV1',{...result,'token':pendingToken});pendingToken=null;pendingKind=null;pendingTitle=null;pendingBody=null;try{await load();if(mounted)setState(()=>message='Record saved and available to the patient.');}catch(_){if(mounted)setState((){role='';enabled=false;canIssue=false;records=[];omittedCount=0;message='Record saved by server. Refresh failed; check the patient record list.';});}},notify:true);
  }
  @override Widget build(BuildContext context)=>Scaffold(
    appBar:AppBar(title:const Text('Clinical records'),actions:[IconButton(tooltip:'Refresh clinical records',onPressed:busy?null:refresh,icon:const Icon(Icons.refresh))]),
    body:SafeArea(child:ListView(padding:const EdgeInsets.all(16),children:[
      const Text('Clinician-authored consultation documents. For medical decisions, consult your treating clinician. File attachments and legally validated e-prescribing are not supported in this version.'),
      if(role=='patient')SwitchListTile(value:enabled,onChanged:busy?null:consent,title:const Text('Allow assigned clinician records')),
      if(canIssue)Wrap(spacing:8,runSpacing:8,children:[
        FilledButton(onPressed:busy?null:()=>issue('report'),child:const Text('Add report')),
        FilledButton(onPressed:busy?null:()=>issue('prescription'),child:const Text('Record prescription')),
      ]),
      if(busy)const LinearProgressIndicator(),
      if(message.isNotEmpty)Semantics(liveRegion:true,child:Text(message)),
      if(omittedCount>0)Semantics(liveRegion:true,child:Text('$omittedCount clinical record(s) could not be displayed. Contact your clinic to confirm your complete record history.')),
      if(!busy&&records.isEmpty&&role.isNotEmpty&&omittedCount==0)const Text('No clinical records returned.'),
      for(final r in records)Card(child:Padding(padding:const EdgeInsets.all(16),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
        Text(r['kind']=='report'?'Consultation report':'Recorded prescription'),
        Text(r['title'] as String,style:Theme.of(context).textTheme.titleLarge),
        Text(r['body'] as String),
        const Divider(),
        Text('Recorded by: '+((r['author'] as Map)['name'] as String)),
        Text(((r['author'] as Map)['facility'] as String)),
        Text('Registration: '+((r['author'] as Map)['council'] as String)+' / '+((r['author'] as Map)['registrationNumber'] as String)),
        Text(MaterialLocalizations.of(context).formatMediumDate(DateTime.fromMillisecondsSinceEpoch(r['createdMs'] as int).toLocal())),
      ]))),
    ])));
}
