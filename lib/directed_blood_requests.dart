import 'dart:async';
import 'dart:math';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'care_screen_components.dart';
import 'dashboard_motion_icon.dart';
import 'action_feedback.dart';

class DirectedBloodRequests extends StatefulWidget {
  const DirectedBloodRequests({super.key});
  @override State<DirectedBloodRequests> createState()=>_DirectedBloodRequestsState();
}
class _DirectedBloodRequestsState extends State<DirectedBloodRequests>{
  final city=TextEditingController(), units=TextEditingController(text:'1');
  final random=Random.secure();
  late final String? owner=FirebaseAuth.instance.currentUser?.uid;
  bool get authorized=>owner!=null&&FirebaseAuth.instance.currentUser?.uid==owner;
  String group='O+',component='redCells',message='';
  String? bank,token;
  bool consent=false,busy=false;
  Timer? timer;
  DateTime? retryAfter,lastSync;
  List<Map<String,dynamic>> banks=[],requests=[];
  static const groups=['A+','A-','B+','B-','AB+','AB-','O+','O-'];
  static const components={'redCells':'Red cells','platelets':'Platelets','plasma':'Plasma','wholeBlood':'Whole blood'};
  @override void initState(){
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_){if(mounted)refresh();});
    timer=Timer.periodic(const Duration(seconds:5),(_){
      if(!mounted||busy||!authorized||WidgetsBinding.instance.lifecycleState!=AppLifecycleState.resumed||ModalRoute.of(context)?.isCurrent!=true)return;
      if(retryAfter?.isAfter(DateTime.now())==true)return;
      refresh();
    });
  }
  @override void dispose(){timer?.cancel();city.dispose();units.dispose();super.dispose();}
  Future<Map<String,dynamic>> call(String name,Map<String,dynamic> data)async{
    if(!authorized)throw StateError('Session changed');
    final r=await FirebaseFunctions.instanceFor(region:'us-central1').httpsCallable(name,options:HttpsCallableOptions(timeout:const Duration(seconds:20))).call<dynamic>(data);
    if(!authorized||r.data is! Map)throw StateError('Invalid response');
    return Map<String,dynamic>.from(r.data as Map);
  }
  List<Map<String,dynamic>> rows(Object? data){
    if(data is! List)throw StateError('Invalid list');
    return data.map((e)=>Map<String,dynamic>.from(e as Map)).toList();
  }
  Future<void> execute(Future<void> Function() f,{bool notify=false})async{
    if(busy||!authorized)return;
    setState((){busy=true;if(notify)message='';});
    try{await f();if(mounted)setState(()=>retryAfter=null);}
    catch(_){if(mounted)setState((){requests=[];lastSync=null;retryAfter=DateTime.now().add(const Duration(seconds:30));message='Server status unavailable. Do not delay contacting the blood bank directly.';});}
    finally{if(mounted){setState(()=>busy=false);if(notify&&authorized)showActionFeedback(context,message);}}
  }
  void invalidate(){consent=false;token=null;}
  Future<void> search()=>execute(()async{
    final data=rows((await call('listDirectedBloodBanksV1',{'city':city.text.trim()}))['banks']);
    if(mounted)setState((){banks=data;bank=null;invalidate();message=data.isEmpty?'No verified banks returned. Contact a hospital directly.':'';});
  });
  Future<void> reload()async{
    final data=rows((await call('listMyDirectedBloodRequestsV1',{}))['requests']);
    if(mounted&&authorized)setState((){requests=data;lastSync=DateTime.now();});
  }
  Future<void> refresh()=>execute(reload);
  Future<void> submit()async{
    final n=int.tryParse(units.text);
    if(!consent||bank==null||n==null||n<1||n>20){setState(()=>message='Select bank and enter 1–20 units with consent.');return;}
    await execute(()async{
      token??=List.generate(24,(_)=>random.nextInt(256).toRadixString(16).padLeft(2,'0')).join();
      final r=await call('createDirectedBloodRequestV1',{'organizationId':bank,'bloodGroup':group,'component':component,'units':n,'consent':true,'token':token});
      if(mounted)setState((){invalidate();message='Server recorded request '+(r['id'] as String)+'. This is not a reservation.';});
      try { await reload(); } catch (_) { if(mounted&&authorized)setState((){requests=[];lastSync=null;message='Request recorded by server. Refresh failed; check the current status. This is not a reservation.';}); }
    },notify:true);
  }
  @override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:const Text('Send blood bank request')),body:SafeArea(child:ListView(padding:const EdgeInsets.all(16),children:[
    const CareBanner(eyebrow: 'BLOOD BANK COORDINATION', title: 'Contact a verified blood bank', description: 'Prepare a request for staff review.', icon: Icons.send_outlined),
      const SizedBox(height: 14),
      const CareNotice(title: 'Before sending', urgent: true, message: 'Send a review request to one verified blood bank. This does not reserve blood, confirm compatibility, or dispatch emergency help. Contact the treating hospital directly for urgent needs.'),
      const SizedBox(height: 12),
    const SizedBox(height:16),
    TextField(controller:city,enabled:!busy,decoration:const InputDecoration(labelText:'City',prefixIcon:DashboardMotionIcon(Icons.location_on_outlined)),onChanged:(_)=>setState((){banks=[];bank=null;invalidate();})),
    OutlinedButton(onPressed:busy?null:search,child:const Text('Find verified blood banks')),
    DropdownButtonFormField<String>(isDense: false, itemHeight: null, key:ValueKey(banks.map((r)=>r['organizationId']).join(',')+':'+(bank??'')),initialValue:bank,decoration:const InputDecoration(labelText:'Blood bank'),items:banks.map((r)=>DropdownMenuItem(value:r['organizationId'] as String,child:Text(r['bankName'] as String,softWrap:true))).toList(),onChanged:busy?null:(v)=>setState((){bank=v;invalidate();}),isExpanded:true),
    const SizedBox(height:12),
    DropdownButtonFormField<String>(isDense: false, itemHeight: null, initialValue:group,isExpanded:true,decoration:const InputDecoration(labelText:'Blood group'),items:groups.map((g)=>DropdownMenuItem(value:g,child:Text(g))).toList(),onChanged:busy?null:(v)=>setState((){group=v!;invalidate();})),
    const SizedBox(height:12),
    DropdownButtonFormField<String>(isDense: false, isExpanded: true, itemHeight: null, initialValue:component,decoration:const InputDecoration(labelText:'Blood component'),items:components.entries.map((e)=>DropdownMenuItem(value:e.key,child:Text(e.value))).toList(),onChanged:busy?null:(v)=>setState((){component=v!;invalidate();})),
    const SizedBox(height:12),
    TextField(controller:units,enabled:!busy,keyboardType:TextInputType.number,decoration:const InputDecoration(labelText:'Requested units (1–20)'),onChanged:(_)=>setState(invalidate)),
    CheckboxListTile(value:consent,onChanged:busy?null:(v)=>setState(()=>consent=v==true),title:const Text('I consent to share this request with the selected blood bank.')),
    FilledButton(onPressed:busy||!consent?null:submit,child:const Text('Send request for review')),
    const Divider(),const Text('My sent requests'),
    OutlinedButton(onPressed:busy?null:refresh,child:const Text('Refresh requests')),
    if(lastSync!=null)Text('Last server sync: '+TimeOfDay.fromDateTime(lastSync!).format(context)),
    for(final r in requests)Card(child:ListTile(title:Text((r['bankName'] as String?)??'Blood bank'),subtitle:Text([r['id'],r['bloodGroup'],r['component'],r['units'],r['state'],r['phone']].join(' · ')),trailing:['requested','acknowledged'].contains(r['state'])?TextButton(onPressed:busy?null:()=>execute(()async{await call('updateDirectedBloodRequestV1',{'id':r['id'],'action':'cancel'});await reload();}),child:const Text('Cancel')):null)),
    if(busy)const LinearProgressIndicator(),
    if(message.isNotEmpty)Semantics(liveRegion:true,child:Text(message)),
  ])));
}
