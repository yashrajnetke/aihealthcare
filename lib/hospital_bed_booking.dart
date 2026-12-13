import 'dart:async';
import 'dart:math';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'care_screen_components.dart';
import 'dashboard_motion_icon.dart';
import 'action_feedback.dart';
import 'package:url_launcher/url_launcher.dart';
import 'hospital_booking_ticket.dart';

/// Isolated patient flow. Enable navigation only after the partner backend is deployed.
class HospitalBedBooking extends StatefulWidget {
  const HospitalBedBooking({super.key});
  @override
  State<HospitalBedBooking> createState() => _HospitalBedBookingState();
}

class _HospitalBedBookingState extends State<HospitalBedBooking> {
  final city = TextEditingController();
  final random = Random.secure();
  final tokens = <String,String>{};
  late final String? owner = FirebaseAuth.instance.currentUser?.uid;
  bool get authorized => owner != null && FirebaseAuth.instance.currentUser?.uid == owner;
  String category = 'general', message = '';
  bool busy = false;
  List<Map<String,dynamic>> hospitals = [], requests = [];
  static const categories = {'general':'General', 'icu':'ICU', 'oxygen':'Oxygen', 'pediatric':'Pediatric'};

  @override
  void initState() {
    super.initState(); refresh();
    timer=Timer.periodic(const Duration(seconds:5),(_){
      if(!mounted||busy||!authorized||WidgetsBinding.instance.lifecycleState!=AppLifecycleState.resumed||ModalRoute.of(context)?.isCurrent!=true)return;
      if(retryAfter?.isAfter(DateTime.now())==true)return;
      refresh();
    });
  }
  Timer? timer;
  DateTime? retryAfter;
  @override
  void dispose() { timer?.cancel(); city.dispose(); super.dispose(); }

  Future<Map<String,dynamic>> call(String name, Map<String,dynamic> data) async {
    if (!authorized) throw StateError('Session changed');
    final result = await FirebaseFunctions.instanceFor(region:'us-central1')
      .httpsCallable(name,options:HttpsCallableOptions(timeout:const Duration(seconds:35))).call<dynamic>(data);
    if (!authorized || result.data is! Map) throw StateError('Invalid response');
    return Map<String,dynamic>.from(result.data as Map);
  }

  List<Map<String,dynamic>> rows(Object? value, {required bool booking}) {
    if (value is! List) throw StateError('Invalid list');
    return value.map((item) {
      if (item is! Map) throw StateError('Invalid row');
      final row = Map<String,dynamic>.from(item);
      if (row['hospitalId'] is! String || row['hospitalName'] is! String ||
          row['phone'] is! String || !RegExp(r'^\+?[0-9]{7,15}$').hasMatch(row['phone'] as String) ||
          !categories.containsKey(row['type']) ||
          (booking && (row['id'] is! String || row['state'] is! String))) {
        throw StateError('Invalid row');
      }
      return row;
    }).toList();
  }

  Future<void> execute(Future<void> Function() work, {bool notify = false}) async {
    if (busy || !authorized) return;
    setState(() { busy = true; message = ''; });
    try { await work(); }
    catch (_) {
      if (mounted) setState(() {
        retryAfter=DateTime.now().add(const Duration(seconds:30));
        hospitals = []; requests = [];
        message = 'Could not verify current status. Refresh or contact the hospital directly.';
      });
    } finally {
      if (mounted) { setState(() { busy = false; }); if (notify && authorized) showActionFeedback(context, message); }
    }
  }

  Future<void> search() async {
    final area = city.text.trim();
    if (area.isEmpty || area.length > 100) {
      setState(() { message = 'Enter a valid city.'; hospitals = []; });
      return;
    }
    await execute(() async {
      setState(() { hospitals = []; });
      final result = await call('listHospitalBedOffersV1', {'city':area,'type':category});
      final data = rows(result['hospitals'],booking:false);
      if (mounted && authorized) setState(() {
        hospitals = data;
        message = data.isEmpty ? 'No verified hospital results returned. Contact local emergency services or a hospital.' : 'Hospital results loaded.';
      });
    }, notify: true);
  }

  Future<void> refresh() => execute(() async {
    final result = await call('listHospitalBedRequestsV1', {});
    final data = rows(result['requests'],booking:true);
    if (mounted && authorized) setState(() { requests = data; retryAfter=null; });
  });

  Future<void> request(Map<String,dynamic> row) async {
    if (busy || !authorized) return;
    final consent = await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(
      title:const Text('Send hospital bed request?'),
      content:Text('Share your account identifier and selected bed category with authorized staff at ${row['hospitalName']}? This does not guarantee admission. Do not delay emergency care.'),
      actions:[
        TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('Back')),
        FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('Send request')),
      ]));
    if (!mounted || consent != true || !authorized || busy) return;
    final key = '${row['hospitalId']}:${row['type']}';
    final token = tokens.putIfAbsent(key,()=>List.generate(24,(_)=>random.nextInt(256).toRadixString(16).padLeft(2,'0')).join());
    await execute(() async {
      await call('requestHospitalBedV1', {'hospitalId':row['hospitalId'],'type':row['type'],'token':token,'consent':true});
      tokens.remove(key);
      if (mounted && authorized) setState(() => message='Request acknowledged by server. Admission is not confirmed.');
      try {
      final result=await call('listHospitalBedRequestsV1',{});
      final data=rows(result['requests'],booking:true);
      if (mounted && authorized) setState(() {
        requests=data; hospitals=[];
        message='Request returned by server. Review its status and contact the hospital.';
      });
      } catch (_) { if (mounted && authorized) setState(() { requests=[]; hospitals=[]; message='Request acknowledged by server. Status refresh failed; refresh or contact the hospital.'; }); }
    }, notify: true);
  }

  Future<void> cancel(Map<String,dynamic> row) async {
    final agreed=await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(
      title:const Text('Cancel pending request?'),
      content:const Text('This cancels your unanswered request, not a confirmed admission.'),
      actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('Back')),
        FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('Cancel request'))]));
    if (!mounted || agreed!=true || !authorized) return;
    await execute(() async {
      await call('updateHospitalBedRequestV1',{'id':row['id'],'action':'cancel'});
      if(mounted && authorized) setState(()=>message='Cancellation acknowledged by server.');
      try {
        final result=await call('listHospitalBedRequestsV1',{});
        final data=rows(result['requests'],booking:true);
        if(mounted && authorized) setState(()=>requests=data);
      } catch (_) { if(mounted && authorized) setState(() { requests=[]; message='Cancellation acknowledged. Refresh failed; check the current status.'; }); }
    }, notify: true);
  }

  Future<void> dial(String phone) async {
    try {
      final opened=await launchUrl(Uri(scheme:'tel',path:phone),mode:LaunchMode.externalApplication);
      if (!opened) throw StateError('No dialer');
    } catch (_) {
      if(mounted) setState(()=>message='Open your phone app and dial $phone directly.');
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar:AppBar(title:const Text('Hospital bed booking')),
    body:SafeArea(child:ListView(padding:const EdgeInsets.all(20),children:[
      const CareBanner(eyebrow:'HOSPITAL CARE',title:'Request a bed review',description:'Check reported availability and request staff review.',icon:Icons.bed_outlined),
        const SizedBox(height:14),
        const CareNotice(title:'Urgent care',message:'Emergency? Call emergency services immediately. Do not wait for a booking or travel based only on an app status.',urgent:true),
        const SizedBox(height:14),
      FilledButton.icon(onPressed:()=>dial('112'),icon:const DashboardMotionIcon(Icons.phone),style:FilledButton.styleFrom(backgroundColor:Theme.of(context).colorScheme.error,foregroundColor:Theme.of(context).colorScheme.onError),label:const Text('Open 112 dialer (India)')),
      if(!authorized) const Text('Sign in with a verified account to request a bed.'),
      const SizedBox(height:12),
      const CareSectionTitle('Search hospitals'),
      const SizedBox(height:10),
      TextField(controller:city,enabled:!busy&&authorized,decoration:const InputDecoration(labelText:'City'),
        onChanged:(_)=>setState(()=>hospitals=[])),
      const SizedBox(height:12),
      Wrap(spacing:8,runSpacing:8,children:categories.entries.map((entry)=>ChoiceChip(
        label:Text(entry.value),selected:category==entry.key,
        onSelected:busy||!authorized?null:(_)=>setState((){category=entry.key;hospitals=[];}))).toList()),
      const SizedBox(height:12),
      FilledButton(onPressed:busy||!authorized?null:search,child:const Text('Check hospital availability')),
      for(final row in hospitals) Card(child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
        ListTile(title:Text(row['hospitalName'] as String),
          subtitle:Text(row['availability']=='reportedAvailable'
            ? 'Recently reported available — reconfirm directly'
            : 'Availability unknown — contact hospital')),
        OutlinedButton(onPressed:()=>dial(row['phone'] as String),child:const Text('Call hospital')),
        FilledButton(onPressed:busy?null:()=>request(row),child:const Text('Request bed review')),
      ])),
      const Divider(),
      Text('My requests',style:Theme.of(context).textTheme.titleLarge),
      OutlinedButton(onPressed:busy||!authorized?null:refresh,child:const Text('Refresh current status')),
      for(final row in requests) ...[
        HospitalBookingTicket(reference:row['id'] as String,facility:row['hospitalName'] as String,
          service:categories[row['type']]!,status:row['state'] as String,isBed:true),
        OutlinedButton(onPressed:()=>dial(row['phone'] as String),child:const Text('Contact hospital')),
        if(row['state']=='requested') OutlinedButton(onPressed:busy?null:()=>cancel(row),child:const Text('Cancel pending request')),
      ],
      if(busy) const LinearProgressIndicator(),
      if(message.isNotEmpty) Semantics(liveRegion:true,child:Text(message)),
      const Text('No emergency dispatch or payment is provided. Always confirm admission with the hospital.'),
    ])),
  );
}
