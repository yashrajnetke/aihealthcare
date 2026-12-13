import 'dart:async';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'action_feedback.dart';
import 'care_backend_safety.dart';
import 'auth_theme.dart';
import 'care_screen_components.dart';
import 'dashboard_motion_icon.dart';
import 'location_field.dart';
import 'appointment_communication.dart';
import 'clinical_records.dart';

class Appointments extends StatefulWidget {
  const Appointments({super.key, this.providerView = false,this.donation=false});
  final bool providerView,donation;
  @override State<Appointments> createState() => _AppointmentsState();
}
class _AppointmentsState extends State<Appointments> {
  final city = TextEditingController();
  late final String? owner = FirebaseAuth.instance.currentUser?.uid;
  bool get authorized => owner != null && FirebaseAuth.instance.currentUser?.uid == owner;
  bool busy = false;
  bool reviewing = false, requiresRefresh = false;
  final locationKey = GlobalKey<LocationFieldState>();
  String message = '';
  List<Map<String,dynamic>> slots = [], appointments = [];

  Timer? syncTimer;
  DateTime? lastSync, retryAfter;
  int failures=0;
  @override void initState() {
    super.initState(); refresh();
    if(!widget.providerView)syncTimer=Timer.periodic(const Duration(seconds:5),(_){
      if(!mounted||busy||reviewing||!authorized||WidgetsBinding.instance.lifecycleState!=AppLifecycleState.resumed||ModalRoute.of(context)?.isCurrent!=true)return;
      if(retryAfter?.isAfter(DateTime.now())==true)return;
      refresh(automatic:true);
    });
  }
  @override void dispose() { syncTimer?.cancel(); city.dispose(); super.dispose(); }

  Future<Map<String,dynamic>> call(String name, Map<String,dynamic> args) async {
    if (!authorized) throw StateError('Session changed');
    final response = await FirebaseFunctions.instanceFor(region:'us-central1')
      .httpsCallable(name,options: HttpsCallableOptions(timeout:const Duration(seconds:35))).call<dynamic>(args);
    if (!authorized || response.data is! Map) throw StateError('Invalid response');
    return Map<String,dynamic>.from(response.data as Map);
  }
  List<Map<String,dynamic>> rows(Object? value, {bool slots = false}) =>
    validatedAppointmentRows(value, slots: slots);
  String failure(Object error) {
    if (error is FirebaseFunctionsException) {
      return switch (error.code) {
        'permission-denied' || 'unauthenticated' => widget.providerView
          ? 'This account is not authorized as a provider.' : 'Sign in and verify your email.',
        'failed-precondition' => 'This slot or action is no longer available. Refresh.',
        'resource-exhausted' => 'Daily request limit reached. Try later.',
        'unavailable' || 'deadline-exceeded' => 'Appointment service could not be reached. Check connection or contact the clinic directly.',
        'not-found' || 'unimplemented' => 'Live booking is not available in this configuration. Contact the clinic directly.',
        _ => 'Appointment service unavailable. Contact the clinic directly.',
      };
    }
    return 'Appointment service unavailable. Contact the clinic directly.';
  }
  Future<void> refresh({bool automatic=false}) async {
    if (busy || reviewing || !authorized) return;
    setState(() { busy=true; if(!automatic){message='';appointments=[];} });
    try {
      final data=await call('listAppointmentsV1',{'providerView':widget.providerView,if(widget.donation)'kind':'donation'});
      if (mounted && authorized) setState(() {
        appointments=rows(data['appointments']);
        requiresRefresh=false;
        lastSync=DateTime.now(); failures=0; retryAfter=null;
        message=appointments.isEmpty?'No appointments returned.':'';
      });
    } catch(error) {
      if(mounted && authorized) setState((){appointments=[];slots=[];lastSync=null;failures++;retryAfter=DateTime.now().add(appointmentRetryDelay(failures));message=failure(error);});
    } finally {
      if(mounted) setState(()=>busy=false);
    }
  }
  Future<void> search() async {
    final area=city.text.trim();
    if(busy || reviewing || requiresRefresh || !authorized) return;
    if(!validCareText(area, 100)) {
      setState(()=>message='Enter a valid city.');
      return;
    }
    if (locationKey.currentState?.locating == true || locationKey.currentState?.choosingCountry == true) {
      setState(() => message = 'Finish the location lookup before searching.');
      return;
    }
    FocusScope.of(context).unfocus();
    setState(() {busy=true; slots=[]; message='';});
    try {
      final data=await call('listAppointmentSlotsV1',{'city':area,if(widget.donation)'kind':'donation'});
      if(mounted && authorized) setState(() {
        slots=rows(data['slots'], slots: true);
        message=slots.isEmpty?'No configured available slots returned. Contact a clinic directly.':'Available slots loaded.';
      });
    } catch(error) {
      if(mounted) setState(()=>message=failure(error));
    } finally {
      if (mounted) { setState(() => busy = false); showActionFeedback(context, message); }
    }
  }
  String date(Map<String,dynamic> row) {
    final at=DateTime.fromMillisecondsSinceEpoch((row['startMs'] as num).toInt()).toLocal();
    return '${MaterialLocalizations.of(context).formatMediumDate(at)} · ${TimeOfDay.fromDateTime(at).format(context)}';
  }
  Future<void> act(Map<String,dynamic> row,String action) async {
    if(busy || reviewing || requiresRefresh || !authorized) return;
    final request=action=='request';
    setState(() => reviewing = true);
    final withdrawing=action=='withdraw';
    bool? agreed;
    try { agreed=await showDialog<bool>(context:context,useRootNavigator:false,builder:(context)=>AlertDialog(
      title:Text(request?'Request appointment?':withdrawing?'Withdraw confirmed appointment?':'Confirm $action?'),
      content:Text(request
        ? 'Request this slot at ${row['facility']}? Your account identifier and slot selection will be stored for authorized provider review. A request is not a confirmed appointment.'
        : withdrawing ? 'This cancels the confirmed appointment and removes the slot from availability. Contact the patient through your approved clinic process; this app does not send a cancellation notification.'
        : 'Apply this change to the selected appointment?'),
      actions:[
        TextButton(onPressed:()=>Navigator.pop(context,false),child:const Text('Back')),
        FilledButton(onPressed:()=>Navigator.pop(context,true),child:const Text('Continue')),
      ]));
    } finally { if(mounted) setState(() => reviewing = false); }
    if(!mounted || agreed!=true || busy || requiresRefresh || !authorized) return;
    setState((){busy=true;message='';});
    try {
      final data=await call(request?'requestAppointmentV1':'updateAppointmentV1',
        request?{'slotId':row['id'],'consent':true}:{'id':row['id'],'action':action});
      final state=data['state'];
      if(!['requested','confirmed','declined','canceled','providerCanceled'].contains(state)) throw StateError('Invalid state');
      if(mounted && authorized) setState(() {
        if(request) slots.removeWhere((s)=>s['id']==row['id']);
        message=state=='requested'?'Request saved. Await provider confirmation.':state=='providerCanceled'?'Appointment withdrawn by provider.':'Server status: $state';
      });
      try {
        final updated=await call('listAppointmentsV1',{'providerView':widget.providerView,if(widget.donation)'kind':'donation'});
        if(mounted && authorized) setState(()=>appointments=rows(updated['appointments']));
      } catch(_) {
        if(mounted && authorized) setState(() {appointments=[];slots=[];requiresRefresh=true;message+=' — Refresh to view the latest list.';});
      }
    } catch(error) {
      if(mounted && authorized) setState(() {
        slots=[]; appointments=[]; requiresRefresh=true;
        message='${failure(error)} Action not confirmed. Refresh requests before retrying.';
      });
    } finally {
      if (mounted) { setState(() => busy = false); showActionFeedback(context, message); }
    }
  }
  Future<void> publishSlot() async {
    if(busy || reviewing || !authorized) return;
    final now=DateTime.now();
    final day=await showDatePicker(context:context,initialDate:now,firstDate:now,lastDate:now.add(const Duration(days:90)));
    if(day==null||!mounted||!authorized)return;
    final time=await showTimePicker(context:context,initialTime:TimeOfDay.now());
    if(time==null||!mounted||busy||!authorized)return;
    final at=DateTime(day.year,day.month,day.day,time.hour,time.minute);
    if(!at.isAfter(DateTime.now())){setState(()=>message='Choose a future time.');return;}
    setState((){busy=true;message='';});
    try{final r=await call('publishDonationSlotV1',{'startMs':at.millisecondsSinceEpoch});
      if(mounted&&authorized)setState(()=>message='Donation screening slot at ${date({'startMs':at.millisecondsSinceEpoch})}: ${r['state']}.');
    }catch(e){if(mounted)setState(()=>message=failure(e));}finally{if (mounted) { setState(() => busy = false); showActionFeedback(context, message); }}
  }
  Future<void> verify(Map<String,dynamic> row) async {
    if(busy || reviewing || requiresRefresh || !authorized) return;
    String? group;
    final agreed=await showDialog<bool>(context:context,useRootNavigator:false,builder:(c)=>StatefulBuilder(builder:(c,update)=>AlertDialog(
      title:const Text('Verify completed donation'),content:Column(mainAxisSize:MainAxisSize.min,children:[
        Text('Match booking ${row['id']} with the donor at your facility. Only confirm after the donation has taken place.'),
        DropdownButtonFormField<String>(isDense: false, isExpanded: true, itemHeight: null, decoration:const InputDecoration(labelText:'Blood group verified by staff'),
          items:[for(final g in ['A+','A-','B+','B-','O+','O-','AB+','AB-'])DropdownMenuItem(value:g,child:Text(g))],onChanged:(g)=>update(()=>group=g)),
      ]),actions:[TextButton(onPressed:()=>Navigator.pop(c,false),child:const Text('Back')),
      FilledButton(onPressed:group==null?null:()=>Navigator.pop(c,true),child:const Text('Confirm donation'))])));
    if(agreed!=true||!mounted||busy||requiresRefresh||!authorized)return;
    setState((){busy=true;message='';});
    try{final response=await call('verifyCompletedDonationV1',{'id':row['id'],'group':group,'attest':true});
      if(response['state']!='completed') throw StateError('Invalid completion response');
      if(mounted && authorized)setState(()=>message='Donation completion recorded by server.');}
    catch(e){if(mounted && authorized)setState((){appointments=[];slots=[];requiresRefresh=true;message='${failure(e)} Completion not confirmed. Refresh requests before retrying.';});return;}
    finally{if (mounted) { setState(() => busy = false); showActionFeedback(context, message); }}
    if(mounted&&authorized)await refresh();
  }
  Widget tile(Map<String,dynamic> row,{required bool available}) {
    final state=row['state'];
    final future=(row['startMs'] as num)>DateTime.now().millisecondsSinceEpoch;
    return Card(child:Padding(padding:const EdgeInsets.all(12),child:Column(
      crossAxisAlignment:CrossAxisAlignment.stretch,children:[
        Text(row['providerName'] as String,style:Theme.of(context).textTheme.titleMedium),
        Text('${row['facility']} · ${row['city']}'),
        Text(date(row)),
        if(!available&&row['kind']=='donation')SelectableText('Donation booking: ${row['id']}'),
        if(!available&&!future&&widget.providerView&&row['kind']=='donation'&&state=='confirmed')
          FilledButton(onPressed:busy?null:()=>verify(row),child:const Text('Record completed donation')),
        if(!available) Text(state=='providerCanceled'?'Status: Canceled by provider — contact the clinic.':'Status: $state'),
        if(available) FilledButton(onPressed:busy||reviewing||requiresRefresh||!future?null:()=>act(row,'request'),child:const Text('Request slot')),
        if(!available && future && widget.providerView && state=='requested') ...[
          FilledButton(onPressed:busy||reviewing||requiresRefresh?null:()=>act(row,'confirm'),child:const Text('Confirm appointment')),
          OutlinedButton(onPressed:busy||reviewing||requiresRefresh?null:()=>act(row,'decline'),child:const Text('Decline')),
        ],
        if(!available && !widget.providerView && ['confirmed','canceled','providerCanceled'].contains(state))
          OutlinedButton(onPressed:busy?null:()=>Navigator.of(context).push(MaterialPageRoute<void>(builder:(_)=>AppointmentCommunication(api:call,appointmentId:row['id'] as String))),child:const Text('Appointment communication')),
        if(!available && !widget.providerView && ['confirmed','canceled','providerCanceled'].contains(state))
          OutlinedButton(onPressed:busy?null:()=>Navigator.of(context).push(MaterialPageRoute<void>(builder:(_)=>ClinicalRecords(api:call,appointmentId:row['id'] as String))),child:const Text('Medical reports and prescriptions')),
        if(!available && future && widget.providerView && state=='confirmed')
          OutlinedButton(onPressed:busy||reviewing||requiresRefresh?null:()=>act(row,'withdraw'),child:const Text('Withdraw appointment')),
        if(!available && future && !widget.providerView && ['requested','confirmed'].contains(state))
          OutlinedButton(onPressed:busy||reviewing||requiresRefresh?null:()=>act(row,'cancel'),child:const Text('Cancel appointment')),
      ])));
  }
  @override Widget build(BuildContext context) {
    final theme = authTheme(Theme.of(context));
    if (!authorized) return Scaffold(appBar: AppBar(title: const Text('Appointments')),
      body: const Center(child: Text('Sign in again to access appointments.')));
    final title = widget.donation ? (widget.providerView ? 'Manage donation sessions' : 'Donation appointments')
      : (widget.providerView ? 'Provider appointments' : 'Appointments');
    return Theme(data: theme, child: Scaffold(
      backgroundColor: theme.colorScheme.surfaceContainerLowest,
      appBar: AppBar(title: Text(title), backgroundColor: theme.colorScheme.surfaceContainerLowest,
        foregroundColor: theme.colorScheme.onSurface),
      body: SafeArea(child: ListView(padding: const EdgeInsets.all(20), children: [
        CareBanner(eyebrow: 'YOUR HEALTHCARE', title: title,
          description: 'Review appointment requests and provider decisions.', icon: Icons.calendar_month_outlined),
        const SizedBox(height: 14),
        const CareNotice(title: 'Before booking', message: 'For non-urgent care only. A requested slot is not confirmed until the authorized provider accepts it. Contact the clinic directly for urgent care.'),
        const SizedBox(height: 16),
        if(widget.donation) const Text('Book a screening visit at a participating blood bank. Bring your booking reference. Staff will verify any completed donation.'),
        if(widget.donation && widget.providerView) FilledButton(onPressed: busy ? null : publishSlot, child: const Text('Publish a donation slot')),
        if(!widget.providerView) ...[
          const CareSectionTitle('Find available slots'),
          const SizedBox(height: 10),
          LocationField(key: locationKey, controller: city, enabled: !busy, label: 'City', premium: true,
            onChanged: (_) => setState(() => slots = [])),
          const SizedBox(height: 12),
          FilledButton.icon(onPressed: busy || reviewing || requiresRefresh ? null : search, icon: const DashboardMotionIcon(Icons.search),
            label: const Text('Find available slots')),
          for(final slot in slots) tile(slot, available: true),
        ],
        const SizedBox(height: 20),
        const Divider(),
        CareSectionTitle(widget.providerView ? 'Assigned requests' : 'My appointment requests'),
        const SizedBox(height: 10),
        OutlinedButton.icon(onPressed: busy || reviewing ? null : () => refresh(),
          icon: const DashboardMotionIcon(Icons.refresh), label: const Text('Refresh requests')),
        if(!widget.providerView && lastSync != null) Text('Last server sync: '+TimeOfDay.fromDateTime(lastSync!).format(context)+' • auto-refresh every 5 seconds while open'),
        for(final row in appointments) tile(row, available: false),
        if(busy) const LinearProgressIndicator(),
        if(message.isNotEmpty) ...[
          const SizedBox(height: 10),
          Semantics(liveRegion: true, child: CareNotice(title: 'Appointment status', message: message)),
        ],
        const SizedBox(height: 12),
        const Text('Only a bounded set of server records is shown. No payment or emergency dispatch is provided.'),
      ])),
    ));
  }
}
