import 'dart:math';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

typedef CarePlannerCall=Future<Map<String,dynamic>> Function(String,Map<String,dynamic>);
const careKinds={'bloodCare':'Blood care / transfusion visit','followUp':'Follow-up visit','checkUp':'Check-up'};
String careDay(DateTime d)=>'${d.year.toString().padLeft(4,'0')}-${d.month.toString().padLeft(2,'0')}-${d.day.toString().padLeft(2,'0')}';
String careId(){
  final random=Random.secure();
  return List.generate(24,(_)=>random.nextInt(256).toRadixString(16).padLeft(2,'0')).join();
}
bool validCareLabel(String s)=>s.trim().isNotEmpty&&s.length<=40&&!RegExp(r'[\x00-\x1f\x7f-\x9f\u2028\u2029]').hasMatch(s);
bool validCareDate(Object? s){
  if(s is! String)return false;
  final parsed=DateTime.tryParse(s);
  return parsed!=null&&careDay(parsed)==s;
}

class PrivateCarePlanner extends StatefulWidget {
  const PrivateCarePlanner({super.key,this.callOverride,this.spark=false});
  final bool spark;
  final CarePlannerCall? callOverride;
  @override State<PrivateCarePlanner> createState()=>_PrivateCarePlannerState();
}

class _PrivateCarePlannerState extends State<PrivateCarePlanner> {
  final label=TextEditingController();
  late final String? owner=widget.callOverride!=null?'test':FirebaseAuth.instance.currentUser?.uid;
  bool get authorized=>widget.callOverride!=null||(owner!=null&&FirebaseAuth.instance.currentUser?.uid==owner);
  String role='self',kind='bloodCare',status='';
  final dates=<String>[];
  List<Map<String,dynamic>> plans=[];
  bool busy=false,consent=false;
  Map<String,dynamic>? pending;
  bool get editable=>!busy&&pending==null;
  @override void dispose(){label.dispose();super.dispose();}
  Future<Map<String,dynamic>> call(String name,Map<String,dynamic> data) async {
    if(!authorized)throw StateError('Session changed');
    if(widget.callOverride!=null)return widget.callOverride!(name,data);
    if(widget.spark)return sparkCall(name,data);
    final r=await FirebaseFunctions.instanceFor(region:'us-central1').httpsCallable(name,
      options:HttpsCallableOptions(timeout:const Duration(seconds:35))).call<dynamic>(data);
    if(!authorized||r.data is! Map)throw StateError('Invalid response');
    return Map<String,dynamic>.from(r.data as Map);
  }
  // Separate owner-only collection: existing callable records remain untouched.
  Future<Map<String,dynamic>> sparkCall(String name,Map<String,dynamic> data) async {
    final uid=owner;
    if(uid==null||!authorized)throw StateError('Session changed');
    final collection=FirebaseFirestore.instance.collection('users').doc(uid)
      .collection('sparkPrivateCarePlansV1');
    Map<String,dynamic> record(DocumentSnapshot<Map<String,dynamic>> doc) =>
      parse({...doc.data()!, 'id':doc.id});
    if(name=='listPrivateCarePlansV1'){
      final result=await collection.limit(100).get(const GetOptions(source:Source.server))
        .timeout(const Duration(seconds:20));
      if(!authorized)throw StateError('Session changed');
      return {'plans':result.docs.map(record).toList()};
    }
    final id=data['id'];
    if(id is! String||!RegExp(r'^[a-f0-9]{48}
    if(value is! Map)throw const FormatException('Invalid plan');
    final p=Map<String,dynamic>.from(value),d=p['dates'];
    if(p['id'] is! String||!RegExp(r'^[a-f0-9]{48}$').hasMatch(p['id'] as String)||
      !careKinds.containsKey(p['kind'])||!['self','family'].contains(p['role'])||
      p['label'] is! String||!validCareLabel(p['label'] as String)||d is! List||
      d.isEmpty||d.length>12||!d.every(validCareDate)||d.toSet().length!=d.length)throw const FormatException('Invalid plan');
    return p;
  }
  String failure(Object e){
    if(e is FirebaseException&&['unauthenticated','permission-denied'].contains(e.code))return 'Verified account and deployed care-plan permissions are required.';
    if(e is FirebaseFunctionsException&&['unauthenticated','permission-denied'].contains(e.code))return 'Verify your email and sign in.';
    return 'Care plan action not confirmed. Check connection and try again.';
  }
  Future<void> refresh() async {
    if(busy||!authorized)return;
    setState((){busy=true;plans=[];status='';});
    try{
      final data=await call('listPrivateCarePlansV1',{}),raw=data['plans'];
      if(raw is! List||raw.length>100)throw const FormatException('Invalid plans');
      final parsed=raw.map(parse).toList();
      if(mounted&&authorized)setState((){plans=parsed;status=plans.isEmpty?'No saved care plans.':'Private care plans loaded.';});
    }catch(e){if(mounted)setState(()=>status=failure(e));}
    finally{if(mounted)setState(()=>busy=false);}
  }
  Future<void> addDate() async {
    if(!editable||dates.length>=12)return;
    final now=DateUtils.dateOnly(DateTime.now());
    final d=await showDatePicker(context:context,useRootNavigator:false,initialDate:now,firstDate:now,lastDate:now.add(const Duration(days:730)));
    if(d!=null&&mounted&&editable)setState((){
      final day=careDay(d);
      if(!dates.contains(day)){dates.add(day);dates.sort();consent=false;}
    });
  }
  Future<void> save() async {
    if(busy||!authorized||!consent)return;
    if(dates.isEmpty||(role=='family'&&!validCareLabel(label.text))){
      setState(()=>status='Add confirmed care dates and a family alias if needed.');return;
    }
    pending??={'id':careId(),'kind':kind,'role':role,'label':role=='self'?'Self':label.text.trim(),'dates':List<String>.from(dates),'consent':true};
    setState((){busy=true;status='';});
    FocusScope.of(context).unfocus();
    var ok=false;
    try{
      final r=await call('savePrivateCarePlanV1',pending!);
      final p=parse(r['plan']);
      if(p['id']!=pending!['id'])throw const FormatException('Unconfirmed save');
      if(mounted&&authorized)setState((){pending=null;dates.clear();label.clear();consent=false;status='Private care plan saved.';});
      ok=true;
    }catch(e){if(mounted)setState(()=>status='${failure(e)} Retry the same plan to avoid duplication.');}
    finally{if(mounted)setState(()=>busy=false);}
    if(ok&&mounted)await refresh();
  }
  Future<void> remove(Map<String,dynamic> p) async {
    if(busy||!authorized)return;
    final yes=await showDialog<bool>(context:context,useRootNavigator:false,builder:(ctx)=>AlertDialog(
      title:const Text('Delete care plan?'),content:const Text('Only your private planning record will be deleted. Existing hospital appointments are unaffected.'),
      actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('Cancel')),FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('Delete'))]));
    if(yes!=true||!mounted||!authorized||busy)return;
    setState((){busy=true;status='';});
    var ok=false;
    try{
      final r=await call('deletePrivateCarePlanV1',{'id':p['id'],'confirmed':true});
      if(r['deleted']!=true)throw const FormatException('Unconfirmed deletion');
      if(mounted&&authorized)setState(()=>plans.removeWhere((x)=>x['id']==p['id']));
      ok=true;
    }catch(e){if(mounted)setState(()=>status=failure(e));}
    finally{if(mounted)setState(()=>busy=false);}
    if(ok&&mounted)await refresh();
  }
  @override Widget build(BuildContext context)=>Scaffold(
    appBar:AppBar(title:const Text('Family and recurring care planner')),
    body:SafeArea(child:ListView(padding:const EdgeInsets.all(16),children:[
      const Text('Record dates already agreed with your healthcare provider. This planner does not calculate transfusion intervals, book appointments, send donor requests or provide emergency alerts.'),
      if(widget.spark)
        const Text('Spark private storage: only records created here appear in this list (up to 100). Existing server-backed plans remain separate. No provider or donor receives these records.')
      else
        OutlinedButton(onPressed:busy?null:()=>Navigator.of(context).push(MaterialPageRoute<void>(
          builder:(_)=>const PrivateCarePlanner(spark:true))),child:const Text('Use Spark private care plans')),
      const SizedBox(height:12),
      DropdownButtonFormField<String>(initialValue:role,decoration:const InputDecoration(labelText:'Care for'),
        items:const [DropdownMenuItem(value:'self',child:Text('Myself')),DropdownMenuItem(value:'family',child:Text('Family member'))],
        onChanged:editable?(v)=>setState((){role=v!;label.clear();consent=false;}):null),
      if(role=='family')TextField(controller:label,enabled:editable,maxLength:40,
        decoration:const InputDecoration(labelText:'Private alias, e.g. Family member 1'),onChanged:(_)=>setState(()=>consent=false)),
      const SizedBox(height:8),
      DropdownButtonFormField<String>(initialValue:kind,decoration:const InputDecoration(labelText:'Visit type'),
        items:careKinds.entries.map((e)=>DropdownMenuItem(value:e.key,child:Text(e.value))).toList(),
        onChanged:editable?(v)=>setState((){kind=v!;consent=false;}):null),
      OutlinedButton.icon(onPressed:editable&&dates.length<12?addDate:null,icon:const Icon(Icons.calendar_today),label:const Text('Add confirmed visit date')),
      for(final d in dates)ListTile(title:Text(d),trailing:IconButton(tooltip:'Remove date',onPressed:editable?()=>setState((){dates.remove(d);consent=false;}):null,icon:const Icon(Icons.close))),
      CheckboxListTile(value:consent,onChanged:busy?null:(v)=>setState(()=>consent=v==true),
        title:Text(role=='family'?'I have permission to store this private family care plan, using an alias rather than identifying details.':'I consent to storing these private visit dates in my account.')),
      FilledButton(onPressed:busy||!consent?null:save,child:Text(pending==null?'Save care plan':'Retry same plan')),
      const Divider(),
      OutlinedButton.icon(onPressed:busy?null:refresh,icon:const Icon(Icons.refresh),label:const Text('Load my care plans')),
      if(busy)const LinearProgressIndicator(),
      if(status.isNotEmpty)Semantics(liveRegion:true,child:Text(status)),
      for(final p in plans)Card(child:ExpansionTile(
        title:Text('${p['label']} · ${careKinds[p['kind']]}'),subtitle:Text('${(p['dates'] as List).length} recorded visit dates'),
        children:[for(final d in p['dates'] as List)ListTile(leading:const Icon(Icons.calendar_today),title:Text(d as String)),
          TextButton(onPressed:busy?null:()=>remove(p),child:const Text('Delete plan'))],
      )),
    ])),
  );
}
).hasMatch(id))throw const FormatException('Invalid plan ID');
    final ref=collection.doc(id);
    if(name=='savePrivateCarePlanV1'){
      if(data['consent']!=true)throw StateError('Consent required');
      final plan=parse(data);
      final payload=<String,dynamic>{
        'kind':plan['kind'],'role':plan['role'],'label':plan['label'],
        'dates':List<String>.from(plan['dates'] as List),'consent':true
      };
      final saved=await FirebaseFirestore.instance.runTransaction<Map<String,dynamic>>((tx) async {
        final existing=await tx.get(ref);
        if(!authorized)throw StateError('Session changed');
        if(existing.exists){
          final old=record(existing);
          if(old['kind']!=payload['kind']||old['role']!=payload['role']||
            old['label']!=payload['label']||
            (old['dates'] as List).join(',')!=(payload['dates'] as List).join(',')){
            throw StateError('Plan ID already used');
          }
          return old;
        }
        tx.set(ref,{...payload,'createdAt':FieldValue.serverTimestamp()});
        return plan;
      }).timeout(const Duration(seconds:20));
      if(!authorized)throw StateError('Session changed');
      return {'plan':saved};
    }
    if(name=='deletePrivateCarePlanV1'&&data['confirmed']==true){
      await ref.delete().timeout(const Duration(seconds:20));
      if(!authorized)throw StateError('Session changed');
      return {'deleted':true};
    }
    throw UnsupportedError('Unknown private plan operation');
  }
  Map<String,dynamic> parse(Object? value){
    if(value is! Map)throw const FormatException('Invalid plan');
    final p=Map<String,dynamic>.from(value),d=p['dates'];
    if(p['id'] is! String||!RegExp(r'^[a-f0-9]{48}$').hasMatch(p['id'] as String)||
      !careKinds.containsKey(p['kind'])||!['self','family'].contains(p['role'])||
      p['label'] is! String||!validCareLabel(p['label'] as String)||d is! List||
      d.isEmpty||d.length>12||!d.every(validCareDate)||d.toSet().length!=d.length)throw const FormatException('Invalid plan');
    return p;
  }
  String failure(Object e){
    if(e is FirebaseFunctionsException&&['unauthenticated','permission-denied'].contains(e.code))return 'Verify your email and sign in.';
    return 'Care plan action not confirmed. Check connection and try again.';
  }
  Future<void> refresh() async {
    if(busy||!authorized)return;
    setState((){busy=true;plans=[];status='';});
    try{
      final data=await call('listPrivateCarePlansV1',{}),raw=data['plans'];
      if(raw is! List||raw.length>100)throw const FormatException('Invalid plans');
      final parsed=raw.map(parse).toList();
      if(mounted&&authorized)setState((){plans=parsed;status=plans.isEmpty?'No saved care plans.':'Private care plans loaded.';});
    }catch(e){if(mounted)setState(()=>status=failure(e));}
    finally{if(mounted)setState(()=>busy=false);}
  }
  Future<void> addDate() async {
    if(!editable||dates.length>=12)return;
    final now=DateUtils.dateOnly(DateTime.now());
    final d=await showDatePicker(context:context,useRootNavigator:false,initialDate:now,firstDate:now,lastDate:now.add(const Duration(days:730)));
    if(d!=null&&mounted&&editable)setState((){
      final day=careDay(d);
      if(!dates.contains(day)){dates.add(day);dates.sort();consent=false;}
    });
  }
  Future<void> save() async {
    if(busy||!authorized||!consent)return;
    if(dates.isEmpty||(role=='family'&&!validCareLabel(label.text))){
      setState(()=>status='Add confirmed care dates and a family alias if needed.');return;
    }
    pending??={'id':careId(),'kind':kind,'role':role,'label':role=='self'?'Self':label.text.trim(),'dates':List<String>.from(dates),'consent':true};
    setState((){busy=true;status='';});
    FocusScope.of(context).unfocus();
    var ok=false;
    try{
      final r=await call('savePrivateCarePlanV1',pending!);
      final p=parse(r['plan']);
      if(p['id']!=pending!['id'])throw const FormatException('Unconfirmed save');
      if(mounted&&authorized)setState((){pending=null;dates.clear();label.clear();consent=false;status='Private care plan saved.';});
      ok=true;
    }catch(e){if(mounted)setState(()=>status='${failure(e)} Retry the same plan to avoid duplication.');}
    finally{if(mounted)setState(()=>busy=false);}
    if(ok&&mounted)await refresh();
  }
  Future<void> remove(Map<String,dynamic> p) async {
    if(busy||!authorized)return;
    final yes=await showDialog<bool>(context:context,useRootNavigator:false,builder:(ctx)=>AlertDialog(
      title:const Text('Delete care plan?'),content:const Text('Only your private planning record will be deleted. Existing hospital appointments are unaffected.'),
      actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('Cancel')),FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('Delete'))]));
    if(yes!=true||!mounted||!authorized||busy)return;
    setState((){busy=true;status='';});
    var ok=false;
    try{
      final r=await call('deletePrivateCarePlanV1',{'id':p['id'],'confirmed':true});
      if(r['deleted']!=true)throw const FormatException('Unconfirmed deletion');
      if(mounted&&authorized)setState(()=>plans.removeWhere((x)=>x['id']==p['id']));
      ok=true;
    }catch(e){if(mounted)setState(()=>status=failure(e));}
    finally{if(mounted)setState(()=>busy=false);}
    if(ok&&mounted)await refresh();
  }
  @override Widget build(BuildContext context)=>Scaffold(
    appBar:AppBar(title:const Text('Family and recurring care planner')),
    body:SafeArea(child:ListView(padding:const EdgeInsets.all(16),children:[
      const Text('Record dates already agreed with your healthcare provider. This planner does not calculate transfusion intervals, book appointments, send donor requests or provide emergency alerts.'),
      const SizedBox(height:12),
      DropdownButtonFormField<String>(initialValue:role,decoration:const InputDecoration(labelText:'Care for'),
        items:const [DropdownMenuItem(value:'self',child:Text('Myself')),DropdownMenuItem(value:'family',child:Text('Family member'))],
        onChanged:editable?(v)=>setState((){role=v!;label.clear();consent=false;}):null),
      if(role=='family')TextField(controller:label,enabled:editable,maxLength:40,
        decoration:const InputDecoration(labelText:'Private alias, e.g. Family member 1'),onChanged:(_)=>setState(()=>consent=false)),
      const SizedBox(height:8),
      DropdownButtonFormField<String>(initialValue:kind,decoration:const InputDecoration(labelText:'Visit type'),
        items:careKinds.entries.map((e)=>DropdownMenuItem(value:e.key,child:Text(e.value))).toList(),
        onChanged:editable?(v)=>setState((){kind=v!;consent=false;}):null),
      OutlinedButton.icon(onPressed:editable&&dates.length<12?addDate:null,icon:const Icon(Icons.calendar_today),label:const Text('Add confirmed visit date')),
      for(final d in dates)ListTile(title:Text(d),trailing:IconButton(tooltip:'Remove date',onPressed:editable?()=>setState((){dates.remove(d);consent=false;}):null,icon:const Icon(Icons.close))),
      CheckboxListTile(value:consent,onChanged:busy?null:(v)=>setState(()=>consent=v==true),
        title:Text(role=='family'?'I have permission to store this private family care plan, using an alias rather than identifying details.':'I consent to storing these private visit dates in my account.')),
      FilledButton(onPressed:busy||!consent?null:save,child:Text(pending==null?'Save care plan':'Retry same plan')),
      const Divider(),
      OutlinedButton.icon(onPressed:busy?null:refresh,icon:const Icon(Icons.refresh),label:const Text('Load my care plans')),
      if(busy)const LinearProgressIndicator(),
      if(status.isNotEmpty)Semantics(liveRegion:true,child:Text(status)),
      for(final p in plans)Card(child:ExpansionTile(
        title:Text('${p['label']} · ${careKinds[p['kind']]}'),subtitle:Text('${(p['dates'] as List).length} recorded visit dates'),
        children:[for(final d in p['dates'] as List)ListTile(leading:const Icon(Icons.calendar_today),title:Text(d as String)),
          TextButton(onPressed:busy?null:()=>remove(p),child:const Text('Delete plan'))],
      )),
    ])),
  );
}
