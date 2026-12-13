import 'dart:math';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'care_screen_components.dart';
import 'dashboard_motion_icon.dart';
import 'action_feedback.dart';
import 'package:flutter/services.dart';

typedef BloodCall = Future<Map<String, dynamic>> Function(String, Map<String, dynamic>);
const bloodGroups = ['A+','A-','B+','B-','AB+','AB-','O+','O-'];
const bloodComponents = {'redCells':'Red cells','platelets':'Platelets','plasma':'Plasma','wholeBlood':'Whole blood'};
bool bloodId(Object? value) => value is String && RegExp(r'^[A-Za-z0-9_-]{1,128}$').hasMatch(value);
int? bloodUnits(String value) {
  final n = int.tryParse(value.trim());
  return n != null && n >= 1 && n <= 20 ? n : null;
}
String newBloodRequestId() {
  final random = Random.secure();
  return List.generate(24, (_) => random.nextInt(256).toRadixString(16).padLeft(2,'0')).join();
}

class BloodCoordination extends StatefulWidget {
  const BloodCoordination({super.key, this.providerView = false, this.callOverride});
  final bool providerView;
  final BloodCall? callOverride;
  @override State<BloodCoordination> createState() => _BloodCoordinationState();
}

class _BloodCoordinationState extends State<BloodCoordination> {
  late final String? owner = widget.callOverride != null ? 'test' : FirebaseAuth.instance.currentUser?.uid;
  bool get authorized => widget.callOverride != null || (owner != null && FirebaseAuth.instance.currentUser?.uid == owner);
  final units = TextEditingController();
  String? facilityId, facilityName, group, component, pendingId;
  Map<String,dynamic>? pendingDetails;
  bool busy = false, attest = false;
  String status = '';
  List<Map<String,dynamic>> requests = [];

  @override void dispose() { units.dispose(); super.dispose(); }

  Future<Map<String,dynamic>> call(String name, Map<String,dynamic> data) async {
    if (!authorized) throw StateError('Session changed');
    final override = widget.callOverride;
    if (override != null) return override(name,data);
    final response = await FirebaseFunctions.instanceFor(region:'us-central1')
      .httpsCallable(name,options: HttpsCallableOptions(timeout:const Duration(seconds:35))).call<dynamic>(data);
    if (!authorized || response.data is! Map) throw StateError('Invalid response');
    return Map<String,dynamic>.from(response.data as Map);
  }
  String failure(Object e) {
    if (e is FirebaseFunctionsException) {
      if (e.code == 'permission-denied' || e.code == 'unauthenticated') {
        return widget.providerView ? 'Verified, authorized hospital staff required.' : 'Sign in and verify your email.';
      }
      if (e.code == 'resource-exhausted') return 'Too many requests. Try again later.';
      if (e.code == 'failed-precondition') return 'Request is no longer available. Refresh.';
    }
    return 'Blood coordination service unavailable or action not confirmed. Contact the hospital directly.';
  }

  List<Map<String,dynamic>> parseRows(Object? value) {
    if (value is! List || value.length > 50) throw const FormatException('Invalid requests');
    return value.map((v) {
      if (v is! Map) throw const FormatException('Invalid request');
      final r = Map<String,dynamic>.from(v);
      final n = r['units'], confirmed = r['confirmedUnits'], expiry = r['expiresAtMs'];
      if (!bloodId(r['requestId']) || !bloodGroups.contains(r['bloodGroup']) ||
          !bloodComponents.containsKey(r['component']) || n is! int || n < 1 || n > 20 ||
          confirmed is! int || confirmed < 0 || confirmed > n || expiry is! int ||
          expiry <= 0 || expiry > 8640000000000000) throw const FormatException('Invalid request');
      if (widget.providerView) {
        if (!['open','expired','canceled','fulfilled'].contains(r['state']) ||
            r['offerCount'] is! int || (r['offerCount'] as int) < 0) throw const FormatException('Invalid provider record');
      } else {
        if (r['facilityName'] is! String || (r['facilityName'] as String).trim().isEmpty ||
            r['city'] is! String || !['none','offered'].contains(r['response'])) throw const FormatException('Invalid donor record');
      }
      return r;
    }).toList();
  }

  Future<void> refresh() async {
    if (busy || !authorized) return;
    setState(() { busy = true; requests = []; status = ''; });
    try {
      if (widget.providerView) {
        final assignment = await call('getHospitalResourceAssignmentV1', {});
        if (!bloodId(assignment['facilityId']) || assignment['name'] is! String) throw const FormatException('Invalid assignment');
        if (!mounted || !authorized) return;
        final nextId = assignment['facilityId'] as String;
        if (facilityId != null && nextId != facilityId) {
          pendingId = null; pendingDetails = null; attest = false;
          units.clear(); group = null; component = null;
        }
        facilityId = nextId; facilityName = assignment['name'] as String;
      }
      final data = await call(widget.providerView ? 'listAssignedHospitalBloodRequestsV1' : 'listEligibleHospitalBloodRequestsV1', {});
      final parsed = parseRows(data['requests']);
      if (mounted && authorized) setState(() {
        requests = parsed;
        status = parsed.isEmpty ? 'No requests returned. This does not establish blood availability.'
          : data['truncated'] == true ? 'Limited results. Contact the hospital directly.' : 'Latest server response loaded.';
      });
    } catch (e) {
      if (mounted) setState(() { status = failure(e); if (widget.providerView) { facilityId = null; facilityName = null; } });
    } finally { if (mounted) setState(() => busy = false); }
  }

  Future<void> create() async {
    if (busy || !authorized || facilityId == null || !attest) return;
    final n = bloodUnits(units.text);
    if (n == null || !bloodGroups.contains(group) || !bloodComponents.containsKey(component)) {
      setState(() => status = 'Select blood group, component and 1–20 requested units.');
      return;
    }
    final details = {'facilityId':facilityId,'bloodGroup':group,'component':component,'units':n};
    // Freeze the request identifier and input after any ambiguous submission.
    // Retry the same request instead of creating another record.
    pendingId ??= newBloodRequestId();
    pendingDetails ??= details;
    if (pendingDetails!.entries.any((e) => details[e.key] != e.value)) {
      setState(() => status = 'Retry the original request before creating a new one.');
      return;
    }
    setState(() { busy = true; status = ''; });
    var success = false;
    try {
      final result = await call('createHospitalBloodRequestV1', {'requestId':pendingId,'details':pendingDetails,'attest':true});
      if (result['requestId'] != pendingId || !['open','fulfilled','canceled'].contains(result['state'])) throw const FormatException('Unconfirmed creation');
      if (!mounted || !authorized) return;
      setState(() { pendingId = null; pendingDetails = null; attest = false; group = null; component = null; units.clear(); status = 'Hospital request recorded by server.'; });
      success = true;
    } catch (e) {
      if (mounted) setState(() => status = '${failure(e)} Retry the same request to avoid duplication.');
    } finally { if (mounted) { setState(() => busy = false); showActionFeedback(context, status); } }
    if (success && mounted) await refresh();
  }

  Future<bool> confirm(String title, String body) async =>
    await showDialog<bool>(context:context,useRootNavigator:false,builder:(ctx)=>AlertDialog(
      title:Text(title),content:Text(body),actions:[
        TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('Cancel')),
        FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('Confirm')),
      ])) == true;

  Future<void> update(Map<String,dynamic> row, String action, {int? confirmed}) async {
    if (busy || !authorized) return;
    final provider = widget.providerView;
    final ok = await confirm(provider ? 'Confirm hospital update' : 'Confirm volunteer response',
      provider ? 'Record only units actually confirmed by your authorized hospital. Do not infer fulfilment from volunteer offers.'
        : action == 'offer' ? 'Offer to volunteer? Your account identifier and response will be stored for coordination. This is not medical eligibility or a confirmed donation. Contact the hospital directly.'
        : 'Withdraw your volunteer offer?');
    if (!mounted || !authorized || !ok || busy) return;
    setState(() { busy = true; status = ''; });
    var success = false;
    try {
      final result = await call(provider?'updateHospitalBloodRequestV1':'respondHospitalBloodRequestV1', {
        'requestId':row['requestId'],'action':action,
        if (provider) 'attest':true,
        if (provider && confirmed != null) 'confirmedUnits':confirmed,
        if (!provider && action=='offer') 'consent':true,
      });
      if (!(provider ? ['open','fulfilled','canceled'] : ['offered','withdrawn']).contains(result['state'])) throw const FormatException('Unconfirmed update');
      if(mounted && authorized) setState(()=>status='Server confirmed the update.');
      success = true;
    } catch(e) { if (mounted) setState(() => status = failure(e)); }
    finally { if (mounted) { setState(() => busy = false); showActionFeedback(context, status); } }
    if (success && mounted) await refresh();
  }

  Future<void> chooseConfirmed(Map<String,dynamic> row) async {
    final current = row['confirmedUnits'] as int, total = row['units'] as int;
    final selected = await showDialog<int>(context:context,useRootNavigator:false,builder:(ctx)=>SimpleDialog(
      title:const Text('Total hospital-confirmed units'),
      children:[for (var i=current+1;i<=total;i++) SimpleDialogOption(onPressed:()=>Navigator.pop(ctx,i),child:Text('$i of $total'))],
    ));
    if (selected != null && mounted) await update(row,'record',confirmed:selected);
  }

  Widget tile(Map<String,dynamic> row) {
    final expiry = DateTime.fromMillisecondsSinceEpoch(row['expiresAtMs'] as int);
    final active = expiry.isAfter(DateTime.now()) && (!widget.providerView || row['state']=='open');
    return Card(child:Padding(padding:const EdgeInsets.all(12),child:Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
      Text('${row['bloodGroup']} · ${bloodComponents[row['component']]}',style:Theme.of(context).textTheme.titleMedium),
      if (!widget.providerView) Text('${row['facilityName']} · ${row['city']}'),
      Text('Hospital-confirmed units: ${row['confirmedUnits']} of ${row['units']}'),
      Text('Expires: ${expiry.toLocal()}'),
      if (widget.providerView) ...[
        Text('Status: ${row['state']} · Volunteer offers: ${row['offerCount']}'),
        if (active) FilledButton(onPressed:busy?null:()=>chooseConfirmed(row),child:const Text('Record confirmed units')),
        if (active) OutlinedButton(onPressed:busy?null:()=>update(row,'cancel'),child:const Text('Cancel request')),
      ] else ...[
        if (row['response']=='offered') const Text('Volunteer offer recorded; not a confirmed donation.'),
        if (row['response']=='offered') OutlinedButton(onPressed:busy?null:()=>update(row,'withdraw'),child:const Text('Withdraw offer')),
        if (active && row['response']=='none') FilledButton(onPressed:busy?null:()=>update(row,'offer'),child:const Text('Offer to volunteer')),
      ],
    ])));
  }

  @override Widget build(BuildContext context) => Scaffold(
    appBar:AppBar(title:Text(widget.providerView?'Manage hospital blood requests':'Hospital blood requests')),
    body:SafeArea(child:ListView(padding:const EdgeInsets.all(16),children:[
      const CareBanner(eyebrow: 'HOSPITAL BLOOD CARE', title: 'Hospital requirements', description: 'Review hospital-approved blood requirements.', icon: Icons.volunteer_activism_outlined),
      const SizedBox(height: 14),
      const CareNotice(title: 'Urgent blood needs', urgent: true, message: 'For urgent blood needs, contact the treating hospital or blood bank immediately. This feature does not reserve blood, confirm compatibility, or dispatch emergency help.'),
      const SizedBox(height: 12),
      const SizedBox(height:12),
      FilledButton.icon(onPressed:busy?null:refresh,icon:const DashboardMotionIcon(Icons.refresh),label:Text(widget.providerView?'Load authorized hospital':'Find matching requests')),
      if (widget.providerView && facilityId != null) ...[
        Text(facilityName??'',style:Theme.of(context).textTheme.titleLarge),
        const Text('Publish only a hospital-approved blood component requirement. Do not enter patient details.'),
        DropdownButtonFormField<String>(isDense: false, itemHeight: null, key:ValueKey(group),initialValue:group,isExpanded:true,decoration:const InputDecoration(labelText:'Blood group'),
          items:bloodGroups.map((g)=>DropdownMenuItem(value:g,child:Text(g))).toList(),
          onChanged:busy||pendingId!=null?null:(v)=>setState((){group=v;attest=false;})),
        DropdownButtonFormField<String>(isDense: false, isExpanded: true, itemHeight: null, key:ValueKey(component),initialValue:component,decoration:const InputDecoration(labelText:'Blood component'),
          items:bloodComponents.entries.map((e)=>DropdownMenuItem(value:e.key,child:Text(e.value))).toList(),
          onChanged:busy||pendingId!=null?null:(v)=>setState((){component=v;attest=false;})),
        TextField(controller:units,enabled:!busy&&pendingId==null,keyboardType:TextInputType.number,
          inputFormatters:[FilteringTextInputFormatter.digitsOnly,LengthLimitingTextInputFormatter(2)],
          decoration:const InputDecoration(labelText:'Units requested'),onChanged:(_)=>setState(()=>attest=false)),
        CheckboxListTile(value:attest,onChanged:busy?null:(v)=>setState(()=>attest=v==true),
          title:const Text('I confirm this requirement is approved by my hospital.')),
        FilledButton(onPressed:busy||!attest?null:create,child:Text(pendingId==null?'Publish hospital request':'Retry same request')),
      ],
      if (!widget.providerView) const Text('Matching is based on your recently updated self-reported donor city and blood group. A qualified healthcare professional must assess eligibility.'),
      if(busy) const LinearProgressIndicator(),
      if(status.isNotEmpty) Semantics(liveRegion:true,child:Text(status)),
      for(final row in requests) tile(row),
    ])),
  );
}
