import 'dart:math';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

typedef PrescriptionCall = Future<Map<String,dynamic>> Function(String,Map<String,dynamic>);
String prescriptionDate(DateTime value) =>
  '${value.year.toString().padLeft(4,'0')}-${value.month.toString().padLeft(2,'0')}-${value.day.toString().padLeft(2,'0')}';
String newPrescriptionId() {
  final r = Random.secure();
  return List.generate(24, (_) => r.nextInt(256).toRadixString(16).padLeft(2,'0')).join();
}
bool prescriptionText(String v, int max, {bool optional = false}) =>
  v.length <= max && (optional || v.trim().isNotEmpty) &&
  !RegExp(r'[\x00-\x08\x0b-\x1f\x7f]').hasMatch(v);
bool validPrescriptionId(Object? v) => v is String &&
  RegExp(r'^[A-Za-z0-9_-]{20,80}$').hasMatch(v) && !(v.startsWith('__') && v.endsWith('__'));

class PrescriptionRecords extends StatefulWidget {
  const PrescriptionRecords({super.key,this.callOverride});
  final PrescriptionCall? callOverride;
  @override State<PrescriptionRecords> createState() => _PrescriptionRecordsState();
}

class _PrescriptionRecordsState extends State<PrescriptionRecords> {
  final title = TextEditingController(), instructions = TextEditingController();
  late final String? owner = widget.callOverride != null ? 'test' : FirebaseAuth.instance.currentUser?.uid;
  bool get authorized => widget.callOverride != null || (owner != null && FirebaseAuth.instance.currentUser?.uid == owner);
  DateTime date = DateUtils.dateOnly(DateTime.now());
  bool busy = false, consent = false;
  String status = '';
  String? pendingId;
  Map<String,dynamic>? pendingData;
  List<Map<String,dynamic>> records = [];

  @override void dispose() { title.dispose(); instructions.dispose(); super.dispose(); }

  Future<Map<String,dynamic>> call(String name,Map<String,dynamic> args) async {
    if(!authorized) throw StateError('Session changed');
    final override = widget.callOverride;
    if(override != null) return override(name,args);
    final response = await FirebaseFunctions.instanceFor(region:'us-central1')
      .httpsCallable(name,options: HttpsCallableOptions(timeout:const Duration(seconds:35))).call<dynamic>(args);
    if(!authorized || response.data is! Map) throw StateError('Invalid response');
    return Map<String,dynamic>.from(response.data as Map);
  }
  String failure(Object e) {
    if(e is FirebaseFunctionsException) {
      if(e.code=='permission-denied'||e.code=='unauthenticated') return 'Sign in and verify your email.';
      if(e.code=='resource-exhausted') return 'Your record limit was reached.';
    }
    return 'Prescription record service unavailable or action not confirmed. Check your connection.';
  }

  Map<String,dynamic> parse(Object? raw) {
    if(raw is! Map) throw const FormatException('Invalid record');
    final r = Map<String,dynamic>.from(raw);
    final t = r['title'], note = r['instructions'], day = r['prescribedOn'];
    final parsed = day is String ? DateTime.tryParse(day) : null;
    if(!validPrescriptionId(r['id']) || t is! String || !prescriptionText(t,120) ||
      note is! String || !prescriptionText(note,500,optional:true) ||
      parsed == null || prescriptionDate(parsed) != day || r['source'] != 'self-reported') {
      throw const FormatException('Invalid record');
    }
    return r;
  }

  Future<void> refresh() async {
    if(busy||!authorized) return;
    setState((){busy=true;records=[];status='';});
    try {
      final data=await call('listPrescriptionRecordsV1',{});
      final raw=data['records'];
      if(raw is! List||raw.length>100) throw const FormatException('Invalid list');
      final result=raw.map(parse).toList();
      if(mounted&&authorized) setState((){records=result;status=result.isEmpty?'No saved records.':'Private records loaded.';});
    } catch(e) {if(mounted) setState(()=>status=failure(e));}
    finally {if(mounted) setState(()=>busy=false);}
  }

  Future<void> chooseDate() async {
    final picked=await showDatePicker(context:context,useRootNavigator:false,initialDate:date,
      firstDate:DateTime(1900),lastDate:DateUtils.dateOnly(DateTime.now()));
    if(picked!=null&&mounted) setState((){date=picked;consent=false;});
  }

  Future<void> save() async {
    if(busy||!authorized||!consent) return;
    if(!prescriptionText(title.text,120)||!prescriptionText(instructions.text,500,optional:true)) {
      setState(()=>status='Enter a title and valid instructions as written on your existing prescription.');return;
    }
    pendingId ??= newPrescriptionId();
    pendingData ??= {'requestId':pendingId,'title':title.text.trim(),
      'instructions':instructions.text.trim(),'prescribedOn':prescriptionDate(date),'consent':true};
    setState((){busy=true;status='';});
    FocusScope.of(context).unfocus();
    var saved=false;
    try {
      final response=await call('savePrescriptionRecordV1',pendingData!);
      final record=parse(response['record']);
      if(record['id']!=pendingId) throw const FormatException('Unconfirmed save');
      if(mounted&&authorized) setState((){
        pendingId=null;pendingData=null;title.clear();instructions.clear();consent=false;
        date=DateUtils.dateOnly(DateTime.now());status='Private record saved.';
      });
      saved=true;
    } catch(e) {if(mounted) setState(()=>status='${failure(e)} Retry the same record to avoid duplication.');}
    finally {if(mounted) setState(()=>busy=false);}
    if(saved&&mounted) await refresh();
  }

  Future<void> remove(Map<String,dynamic> row) async {
    if(busy||!authorized) return;
    final yes=await showDialog<bool>(context:context,useRootNavigator:false,builder:(ctx)=>AlertDialog(
      title:const Text('Delete private record?'),
      content:const Text('This deletes your self-reported record from AIHC. It does not change your clinician’s prescription.'),
      actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('Cancel')),
        FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('Delete'))],
    ));
    if(yes!=true||!mounted||!authorized||busy) return;
    setState((){busy=true;status='';});
    var removed=false;
    try {
      final response=await call('deletePrescriptionRecordV1',{'id':row['id'],'confirmed':true});
      if(response['deleted']!=true) throw const FormatException('Unconfirmed deletion');
      if(mounted&&authorized) setState(()=>records.removeWhere((r)=>r['id']==row['id']));
      removed=true;
    } catch(e) {if(mounted) setState(()=>status=failure(e));}
    finally {if(mounted) setState(()=>busy=false);}
    if(removed&&mounted) await refresh();
  }

  @override Widget build(BuildContext context) => Scaffold(
    appBar:AppBar(title:const Text('My prescription records')),
    body:SafeArea(child:ListView(padding:const EdgeInsets.all(16),children:[
      const Text('Save information from an existing prescription for your own reference. AIHC does not prescribe medicines, assess doses, or verify clinician instructions. Do not rely on this record for urgent or essential medication decisions.'),
      const SizedBox(height:16),
      TextField(controller:title,enabled:!busy&&pendingId==null,maxLength:120,
        decoration:const InputDecoration(labelText:'Prescription title'),
        onChanged:(_)=>setState(()=>consent=false)),
      TextField(controller:instructions,enabled:!busy&&pendingId==null,maxLength:500,maxLines:3,
        decoration:const InputDecoration(labelText:'Instructions as written (optional)'),
        onChanged:(_)=>setState(()=>consent=false)),
      OutlinedButton.icon(onPressed:busy||pendingId!=null?null:chooseDate,icon:const Icon(Icons.calendar_today),
        label:Text('Prescribed on: ${prescriptionDate(date)}')),
      CheckboxListTile(value:consent,onChanged:busy?null:(v)=>setState(()=>consent=v==true),
        title:const Text('I consent to storing this sensitive, self-reported information privately in my account.')),
      FilledButton(onPressed:busy||!consent?null:save,
        child:Text(pendingId==null?'Save private record':'Retry same record')),
      const Divider(),
      OutlinedButton.icon(onPressed:busy?null:refresh,icon:const Icon(Icons.refresh),label:const Text('Load my records')),
      if(busy) const LinearProgressIndicator(),
      if(status.isNotEmpty) Semantics(liveRegion:true,child:Text(status)),
      for(final row in records) Card(child:ExpansionTile(
        title:Text(row['title'] as String),subtitle:Text('${row['prescribedOn']} · Self-reported'),
        children:[Padding(padding:const EdgeInsets.all(12),child:Text((row['instructions'] as String).isEmpty
          ?'No instructions recorded.':row['instructions'] as String)),
          TextButton(onPressed:busy?null:()=>remove(row),child:const Text('Delete record'))],
      )),
    ])),
  );
}
