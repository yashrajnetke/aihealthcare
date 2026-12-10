import 'dart:async';
import 'doctor_schedule.dart';
import 'spark_bank_review.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'appointment_communication.dart';
import 'clinical_records.dart';
import 'push_settings.dart';
import 'staging_firebase.dart';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_functions/cloud_functions.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    const localDev=bool.fromEnvironment('AIHC_LOCAL_DEV');
    if (aihcStaging) {
      if (localDev) throw StateError('Choose staging or local development');
      final staging = stagingFirebaseOptions();
      if (Firebase.apps.any((app) => app.name == '[DEFAULT]')) {
        final current = Firebase.app().options;
        if (current.projectId != staging.projectId || current.appId != staging.appId) {
          throw StateError('Unexpected Firebase staging project');
        }
      } else {
        await Firebase.initializeApp(options: staging);
      }
      FirebaseFirestore.instance.settings = const Settings(persistenceEnabled: false);
      runApp(const MasterApp());
      return;
    }
    if(localDev){
      if(!kDebugMode)throw StateError('Development mode is debug only');
      await Firebase.initializeApp(options:const FirebaseOptions(apiKey:'demo-local-only',appId:'1:123456789:android:1234567890abcdef',messagingSenderId:'123456789',projectId:'demo-aihealthcare'));
      await FirebaseAuth.instance.useAuthEmulator('10.0.2.2',9099);
      FirebaseFirestore.instance.settings = const Settings(persistenceEnabled: false);
      FirebaseFirestore.instance.useFirestoreEmulator('10.0.2.2',8080);
      FirebaseFunctions.instanceFor(region:'us-central1').useFunctionsEmulator('10.0.2.2',5001);
      runApp(const MasterApp());
      return;
    }
    const appId=String.fromEnvironment('FIREBASE_APP_ID');
    const apiKey=String.fromEnvironment('FIREBASE_API_KEY');
    const sender=String.fromEnvironment('FIREBASE_SENDER_ID');
    if(appId.isEmpty||apiKey.isEmpty||sender.isEmpty) throw StateError('Configuration required');
    await Firebase.initializeApp(options:const FirebaseOptions(apiKey:apiKey,appId:appId,messagingSenderId:sender,projectId:'aihc-81ac1'));
    // Staff review data should not be persisted to the device.
    FirebaseFirestore.instance.settings = const Settings(persistenceEnabled: false);
    runApp(const MasterApp());
  } catch (_) {
    runApp(MaterialApp(home:Scaffold(body:SafeArea(child:Center(child:Padding(padding:const EdgeInsets.all(24),child:Column(mainAxisSize:MainAxisSize.min,children:[const Icon(Icons.cloud_off,size:56),const Text('Secure connection unavailable',style:TextStyle(fontSize:22,fontWeight:FontWeight.bold)),const SizedBox(height:12),const Text('Check your connection or contact your administrator. No staff data has been loaded.',textAlign:TextAlign.center),const SizedBox(height:16),FilledButton(onPressed:()=>main(),child:const Text('Retry connection'))])))))));
  }
}
class MasterApp extends StatelessWidget {
  const MasterApp({super.key});
  @override Widget build(BuildContext context)=>MaterialApp(title:'AI Health Care Plus',
    builder:(context,child)=>(aihcStaging||const bool.fromEnvironment('AIHC_LOCAL_DEV'))&&kDebugMode?Banner(message:aihcStaging?'STAGING':'LOCAL DEV',location:BannerLocation.topEnd,child:child??const SizedBox.shrink()):child??const SizedBox.shrink(),
    debugShowCheckedModeBanner:false,
    theme:ThemeData(colorSchemeSeed:const Color(0xff00695c),useMaterial3:true,inputDecorationTheme:const InputDecorationTheme(border:OutlineInputBorder())),
    home:StreamBuilder<User?>(stream:FirebaseAuth.instance.authStateChanges(),builder:(context,snapshot){
      if(snapshot.connectionState==ConnectionState.waiting) return const Scaffold(body:Center(child:CircularProgressIndicator()));
      final user=snapshot.data;
      return user==null?const StaffLogin():StaffGate(key:ValueKey(user.uid),uid:user.uid);
    }));
}
Future<Map<String,dynamic>> api(String name, Map<String,dynamic> args,String owner) async {
  if(FirebaseAuth.instance.currentUser?.uid!=owner) throw StateError('Session changed');
  final result=await FirebaseFunctions.instanceFor(region:'us-central1').httpsCallable(name,options:HttpsCallableOptions(timeout:const Duration(seconds:20))).call<dynamic>(args);
  if(FirebaseAuth.instance.currentUser?.uid!=owner||result.data is! Map) throw StateError('Invalid session or response');
  return Map<String,dynamic>.from(result.data as Map);
}
List<Map<String,dynamic>> rows(Object? value){
  if(value is! List) throw StateError('Invalid response');
  return value.map((v)=>Map<String,dynamic>.from(v as Map)).toList();
}
class StaffLogin extends StatefulWidget {
  const StaffLogin({super.key});
  @override State<StaffLogin> createState()=>_StaffLoginState();
}
class _StaffLoginState extends State<StaffLogin>{
  final email=TextEditingController(),password=TextEditingController();
  bool busy=false; String error='';
  @override void dispose(){email.dispose();password.dispose();super.dispose();}
  Future<void> login() async {
    if(busy)return;
    if(email.text.trim().isEmpty||password.text.isEmpty){setState(()=>error='Enter your work email and password.');return;}
    setState((){busy=true;error='';});
    try{await FirebaseAuth.instance.signInWithEmailAndPassword(email:email.text.trim(),password:password.text);}
    on FirebaseAuthMultiFactorException catch(e){
      try {
        final hints=e.resolver.hints.where((h)=>h.factorId=='totp').toList();
        if(hints.isEmpty||!mounted) throw StateError('Authenticator enrollment required');
        String? code;
        String selected=hints.first.uid;
        final assertion=await showDialog<MultiFactorAssertion>(context:context,builder:(ctx)=>StatefulBuilder(builder:(context,setLocal)=>AlertDialog(
          title:const Text('Authenticator verification'),
          content:Column(mainAxisSize:MainAxisSize.min,children:[
            DropdownButton<String>(value:selected,items:hints.map((h)=>DropdownMenuItem(value:h.uid,child:Text(h.displayName??'Authenticator'))).toList(),onChanged:(v)=>setLocal(()=>selected=v!)),
            TextField(obscureText:true,keyboardType:TextInputType.number,decoration:const InputDecoration(labelText:'Authenticator code'),onChanged:(v)=>code=v),
          ]),actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('Cancel')),
            FilledButton(onPressed:()async{
              final value=code??'';
              if(!RegExp(r'^[0-9]{6}$').hasMatch(value))return;
              try{
                final a=await TotpMultiFactorGenerator.getAssertionForSignIn(selected,value);
                if(ctx.mounted)Navigator.pop(ctx,a);
              }catch(_){if(ctx.mounted)Navigator.pop(ctx);}
            },child:const Text('Verify'))])));
        if(assertion!=null)await e.resolver.resolveSignIn(assertion);
      }catch(_){if(mounted)setState(()=>error='Authenticator verification failed. Sign in again or contact your administrator.');}
    }
    catch(_){if(mounted)setState(()=>error='Sign-in failed. Contact your administrator.');}
    finally{if(mounted)setState(()=>busy=false);}
  }
  @override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:const Text('AI Health Care Plus')),body:ListView(padding:const EdgeInsets.all(24),children:[
    const Icon(Icons.local_hospital,size:56),const Text('Authorized hospital and blood bank staff only. Accounts are provisioned by administrators.'),
    const SizedBox(height:24),
    TextField(enabled:!busy,autofillHints:const [AutofillHints.email],controller:email,keyboardType:TextInputType.emailAddress,decoration:const InputDecoration(labelText:'Work email')),
    const SizedBox(height:16),
    TextField(enabled:!busy,autofillHints:const [AutofillHints.password],controller:password,obscureText:true,decoration:const InputDecoration(labelText:'Password')),
    const SizedBox(height:20),
    if(busy)const LinearProgressIndicator(),
    FilledButton(onPressed:busy?null:login,child:const Text('Staff sign in')),
    if(error.isNotEmpty)Text(error),
  ]));
}
class StaffGate extends StatefulWidget{
  const StaffGate({super.key,required this.uid});
  final String uid;
  @override State<StaffGate> createState()=>_StaffGateState();
}
class _StaffGateState extends State<StaffGate>{
  late Future<Map<String,dynamic>> access=api('getMasterProviderAccessV1',{},widget.uid);
  @override void initState(){super.initState();unawaited(PushPreferences.restore(widget.uid).catchError((Object _){}));}
  @override Widget build(BuildContext context)=>FutureBuilder<Map<String,dynamic>>(future:access,builder:(context,snapshot){
    final role=snapshot.data?['role'];
    final duty=snapshot.data?['duty'];
    if(snapshot.connectionState==ConnectionState.done&&((role=='hospital'&&['doctor','bedManager'].contains(duty))||(role=='bloodBank'&&duty=='stockManager'))){
      return StaffDashboard(uid:widget.uid,role:role as String,duty:duty as String);
    }
    return Scaffold(appBar:AppBar(title:const Text('Staff access'),actions:[IconButton(onPressed:()async{await PushPreferences.logoutCleanup();await FirebaseAuth.instance.signOut();},icon:const Icon(Icons.logout))]),
      body:Center(child:snapshot.connectionState!=ConnectionState.done?const CircularProgressIndicator():Column(mainAxisSize:MainAxisSize.min,children:[
        const Text('Approved staff membership could not be verified.'),
        OutlinedButton(onPressed:()=>Navigator.of(context).push(MaterialPageRoute<void>(builder:(_)=>const SparkBankReview(staff:true))),child:const Text('Open Spark bank review queue')),
        OutlinedButton(onPressed:()=>Navigator.of(context).push(MaterialPageRoute<void>(builder:(_)=>DoctorRegistration(uid:widget.uid))),child:const Text('Invited doctor registration')),
        OutlinedButton(onPressed:()=>Navigator.of(context).push(MaterialPageRoute<void>(builder:(_)=>CredentialReviewQueue(uid:widget.uid))),child:const Text('Authorized credential reviewer')),
        OutlinedButton(onPressed:()=>setState(()=>access=api('getMasterProviderAccessV1',{},widget.uid)),child:const Text('Retry'))
      ])));
  });
}
class StaffDashboard extends StatefulWidget{
  const StaffDashboard({super.key,required this.uid,required this.role,required this.duty});
  final String uid,role,duty;
  @override State<StaffDashboard> createState()=>_StaffDashboardState();
}
class _StaffDashboardState extends State<StaffDashboard>{
  String section='',message=''; bool busy=false;
  Timer? syncTimer;
  DateTime? lastSync;
  int failures=0;
  DateTime? retryAfter;
  @override void initState(){
    super.initState();
    section=widget.role=='bloodBank'?'Blood requests':widget.duty=='doctor'?'Appointments':'Bed requests';
    WidgetsBinding.instance.addPostFrameCallback((_){if(mounted)perform(reload);});
    syncTimer=Timer.periodic(const Duration(seconds:5),(_){
      if(!mounted||busy||FirebaseAuth.instance.currentUser?.uid!=widget.uid||WidgetsBinding.instance.lifecycleState!=AppLifecycleState.resumed||ModalRoute.of(context)?.isCurrent!=true)return;
      if(retryAfter?.isAfter(DateTime.now())==true)return;
      perform(reload);
    });
  }
  @override void dispose(){syncTimer?.cancel();super.dispose();}
  List<Map<String,dynamic>> data=[];
  bool get hospital=>widget.role=='hospital';
  Future<void> perform(Future<void> Function() work) async{
    if(busy)return;
    setState((){busy=true;message='';});
    try{await work();}
    catch(_){if(mounted)setState((){data=[];lastSync=null;failures++;retryAfter=DateTime.now().add(Duration(seconds:failures>=3?60:15));message='Live update unavailable. Refresh or contact your administrator.';});}
    finally{if(mounted)setState(()=>busy=false);}
  }
  Future<void> load(String name) => perform(() async {
    setState((){section=name;data=[];});
    await reload();
  });
  Future<void> reload() async{
    final grant=await api('getMasterProviderAccessV1',{},widget.uid);
    if(grant['role']!=widget.role||grant['duty']!=widget.duty)throw StateError('Staff authorization changed');
    final (endpoint,key,args)=switch(section){
      'Appointments'=>('listAppointmentsV1','appointments',<String,dynamic>{'providerView':true}),
      'Bed requests'=>('listAssignedHospitalBedRequestsV1','requests',<String,dynamic>{}),
      'Bed inventory'=>('listMasterBedsV1','beds',<String,dynamic>{}),
      'Blood requests'=>('listAssignedBloodRequestsV1','requests',<String,dynamic>{}),
      _=>('listMasterBloodStockV1','stock',<String,dynamic>{}),
    };
    final result=rows((await api(endpoint,args,widget.uid))[key]);
    if(mounted)setState((){data=result;lastSync=DateTime.now();failures=0;retryAfter=null;});
  }
  Future<bool> confirm(String label) async=>await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(
    title:Text(label),content:const Text('Confirm that you have reviewed the current physical or clinical workflow and are authorized to perform this action.'),
    actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('Back')),FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('Confirm'))]))==true;
  Future<void> change(Map<String,dynamic> row,String action) async{
    if(!await confirm(action)||!mounted)return;
    await perform(() async{
      if(section=='Appointments'){
        await api('updateAppointmentV1',{'id':row['id'],'action':action},widget.uid);
      }else if(section=='Blood requests'){
        await api('updateDirectedBloodRequestV1',{'id':row['id'],'action':action},widget.uid);
      }else if(section=='Bed inventory'){
        await api('reviewMasterBedV1',{'id':row['id'],'state':action,'updatedMs':row['updatedMs'],'reviewed':true},widget.uid);
      }else{
        await api('updateHospitalBedRequestV1',{'id':row['id'],'action':action,'reviewed':true},widget.uid);
      }
      await reload();
    });
  }
  Future<void> assign(Map<String,dynamic> row) async{
    await perform(()async{
      final offers=rows((await api('listAssignableHospitalBedsV1',{'type':row['type']},widget.uid))['beds']);
      if(!mounted)return;
      final selected=await showDialog<String>(context:context,builder:(ctx)=>SimpleDialog(title:const Text('Select physically reviewed bed'),children:[
        for(final bed in offers)SimpleDialogOption(onPressed:()=>Navigator.pop(ctx,bed['id'] as String),child:Text('Bed ${bed['id']}')),
        SimpleDialogOption(onPressed:()=>Navigator.pop(ctx),child:const Text('Back'))
      ]));
      if(selected==null||!mounted||!await confirm('Confirm admission reservation')||!mounted)return;
      await api('confirmHospitalBedV1',{'id':row['id'],'bedId':selected,'admissionReviewed':true},widget.uid);
      await reload();
    });
  }
  Future<void> stockEditor([Map<String,dynamic>? row]) async{
    final units=TextEditingController(text:row?['units']?.toString()??'');
    String group=row?['group'] as String? ?? 'O+';
    String component=row?['component'] as String? ?? 'redCells';
    final result=await showDialog<Map<String,dynamic>>(context:context,builder:(ctx)=>StatefulBuilder(builder:(context,setLocal)=>AlertDialog(
      title:const Text('Report verified stock count'),content:Column(mainAxisSize:MainAxisSize.min,children:[
        DropdownButton<String>(value:group,items:['A+','A-','B+','B-','AB+','AB-','O+','O-'].map((x)=>DropdownMenuItem(value:x,child:Text(x))).toList(),onChanged:row==null?(v)=>setLocal(()=>group=v!):null),
        DropdownButton<String>(value:component,items:['redCells','platelets','plasma','wholeBlood'].map((x)=>DropdownMenuItem(value:x,child:Text(x))).toList(),onChanged:row==null?(v)=>setLocal(()=>component=v!):null),
        TextField(controller:units,keyboardType:TextInputType.number,decoration:const InputDecoration(labelText:'Reported units')),
        const Text('Count only physically reviewed inventory. This is not compatibility, allocation or dispensing.')
      ]),actions:[TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('Back')),FilledButton(onPressed:(){
        final n=int.tryParse(units.text);
        if(n!=null&&n>=0&&n<=10000)Navigator.pop(ctx,{'group':group,'component':component,'units':n,'version':row?['version']??0,'reviewed':true});
      },child:const Text('Submit reviewed count'))])));
    units.dispose();
    if(result==null||!mounted)return;
    await perform(()async{await api('updateMasterBloodStockV1',result,widget.uid);await reload();});
  }
  @override Widget build(BuildContext context)=>Scaffold(
    appBar:AppBar(title:Text(hospital?'AIHC Plus · Hospital':'AIHC Plus · Blood bank'),actions:[IconButton(onPressed:()async{await PushPreferences.logoutCleanup();await FirebaseAuth.instance.signOut();},icon:const Icon(Icons.logout))]),
    body:ListView(padding:const EdgeInsets.all(16),children:[
      const Text('Use current server records and verified organization workflows. No emergency dispatch or clinical allocation is automated.'),
      if(widget.role=='bloodBank')OutlinedButton(onPressed:busy?null:()=>Navigator.of(context).push(MaterialPageRoute<void>(builder:(_)=>const SparkBankReview(staff:true))),child:const Text('Open Spark bank review queue')),
      OutlinedButton.icon(onPressed:busy?null:()=>Navigator.of(context).push(MaterialPageRoute<void>(builder:(_)=>PushSettings(uid:widget.uid))),icon:const Icon(Icons.notifications_outlined),label:const Text('Push notifications')),
      OutlinedButton.icon(onPressed:busy?null:()=>Navigator.of(context).push(MaterialPageRoute<void>(builder:(_)=>CredentialReviewQueue(uid:widget.uid))),icon:const Icon(Icons.verified_user_outlined),label:const Text('Authorized credential review')),
      if(widget.duty=='doctor')FilledButton.icon(onPressed:busy?null:()=>Navigator.of(context).push(MaterialPageRoute<void>(builder:(_)=>DoctorSchedule(api:(name,args)=>api(name,args,widget.uid)))),icon:const Icon(Icons.calendar_month),label:const Text('Consultation schedule')),
      Wrap(spacing:8,children:[for(final name in hospital?(widget.duty=='doctor'?['Appointments']:['Bed requests','Bed inventory']):['Blood requests','Blood stock'])
        ChoiceChip(label:Text(name),selected:section==name,onSelected:busy?null:(_)=>load(name))]),
      if(lastSync!=null)Text('Last server sync: '+TimeOfDay.fromDateTime(lastSync!).format(context)+' • auto-refresh every 5 seconds while open'),
      if(!busy&&lastSync!=null&&data.isEmpty)const Text('No matching server records.'),
      if(section.isNotEmpty)OutlinedButton(onPressed:busy?null:()=>load(section),child:const Text('Refresh')),
      if(section=='Blood stock')FilledButton(onPressed:busy?null:()=>stockEditor(),child:const Text('Report new stock category')),
      for(final row in data)Card(child:Padding(padding:const EdgeInsets.all(12),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
        Text(section=='Blood stock'?'${row['group']} · ${row['component']} · ${row['units']} reported units':'${row['id']} · ${row['state']}'),
        if(section=='Appointments')Text([row['providerName'],row['facility'],row['city']].whereType<String>().join(' · ')),
        if(section=='Appointments'&&row['startMs'] is num)Text(MaterialLocalizations.of(context).formatMediumDate(DateTime.fromMillisecondsSinceEpoch((row['startMs'] as num).toInt()).toLocal())+' · '+TimeOfDay.fromDateTime(DateTime.fromMillisecondsSinceEpoch((row['startMs'] as num).toInt()).toLocal()).format(context)),
        if(section=='Bed requests')Text([row['hospitalName'],row['type']].whereType<String>().join(' · ')),
        if(section=='Blood requests')Text([row['bankName'],row['bloodGroup'],row['component'],row['units']?.toString()].whereType<String>().join(' · ')),
        if(section=='Blood requests'&&row['state']=='requested')...[
          FilledButton(onPressed:busy?null:()=>change(row,'acknowledge'),child:const Text('Acknowledge review request')),
          OutlinedButton(onPressed:busy?null:()=>change(row,'decline'),child:const Text('Decline request'))],
        if(section=='Blood requests'&&row['state']=='acknowledged')OutlinedButton(onPressed:busy?null:()=>change(row,'close'),child:const Text('Close review request')),
        if(section=='Bed inventory')Text('Bed type: '+(row['type']?.toString()??'Unknown')),
        if(section=='Blood stock')Text('Updated: ${row['updatedMs']} (server milliseconds)'),
        if(section=='Appointments'&&row['state']=='requested')...[
          TextButton(onPressed:busy?null:()=>change(row,'confirm'),child:const Text('Confirm appointment')),
          TextButton(onPressed:busy?null:()=>change(row,'decline'),child:const Text('Decline'))],
        if(section=='Appointments'&&row['state']=='confirmed')OutlinedButton(onPressed:busy?null:()=>Navigator.of(context).push(MaterialPageRoute<void>(builder:(_)=>AppointmentCommunication(api:(name,args)=>api(name,args,widget.uid),appointmentId:row['id'] as String))),child:const Text('Appointment communication')),
        if(section=='Appointments'&&row['state']=='confirmed')OutlinedButton(onPressed:busy?null:()=>Navigator.of(context).push(MaterialPageRoute<void>(builder:(_)=>ClinicalRecords(api:(name,args)=>api(name,args,widget.uid),appointmentId:row['id'] as String))),child:const Text('Medical reports and prescriptions')),
        if(section=='Appointments'&&row['state']=='confirmed')TextButton(onPressed:busy?null:()=>change(row,'withdraw'),child:const Text('Withdraw')),
        if(section=='Bed requests'&&row['state']=='requested')...[
          FilledButton(onPressed:busy?null:()=>assign(row),child:const Text('Assign reviewed bed')),
          TextButton(onPressed:busy?null:()=>change(row,'decline'),child:const Text('Decline'))],
        if(section=='Bed requests'&&row['state']=='hospitalConfirmed')TextButton(onPressed:busy?null:()=>change(row,'admit'),child:const Text('Record admission')),
        if(section=='Bed requests'&&['hospitalConfirmed','admitted'].contains(row['state']))TextButton(onPressed:busy?null:()=>change(row,'release'),child:const Text('Release for physical review')),
        if(section=='Bed inventory'&&['available','needsReview','unavailable'].contains(row['state']))...[
          TextButton(onPressed:busy?null:()=>change(row,'available'),child:const Text('Verify available')),
          TextButton(onPressed:busy?null:()=>change(row,'unavailable'),child:const Text('Mark unavailable'))],
        if(section=='Blood stock')TextButton(onPressed:busy?null:()=>stockEditor(row),child:const Text('Update count')),
      ]))),
      if(busy)const LinearProgressIndicator(),
      if(message.isNotEmpty)Semantics(liveRegion:true,child:Text(message)),
    ]));
}

class DoctorRegistration extends StatefulWidget{
  const DoctorRegistration({super.key,required this.uid});
  final String uid;
  @override State<DoctorRegistration> createState()=>_DoctorRegistrationState();
}
class _DoctorRegistrationState extends State<DoctorRegistration>{
  final council=TextEditingController(),number=TextEditingController();
  bool consent=false,busy=false;
  String message='';
  @override void dispose(){council.dispose();number.dispose();super.dispose();}
  Future<void> submit(bool check) async{
    if(busy)return;
    setState(()=>busy=true);
    try{
      final r=await api(check?'getPlusDoctorRegistrationStatusV1':'submitPlusDoctorRegistrationV1',
        check?{}:{'council':council.text.trim(),'registrationNumber':number.text.trim(),'consent':consent},widget.uid);
      if(mounted)setState(()=>message='Registration status: ${r['status']}. Approval alone does not grant patient access.');
    }catch(_){if(mounted)setState(()=>message='Verification unavailable. A valid hospital invitation and authenticator sign-in are required.');}
    finally{if(mounted)setState(()=>busy=false);}
  }
  @override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:const Text('Doctor credential registration')),body:ListView(padding:const EdgeInsets.all(24),children:[
    const Text('Invitation only. Your professional registration must be independently verified by the hospital and platform reviewers. Do not upload identity documents or patient information here.'),
    TextField(controller:council,maxLength:80,decoration:const InputDecoration(labelText:'Medical registration council')),
    TextField(controller:number,maxLength:80,decoration:const InputDecoration(labelText:'Medical registration number')),
    CheckboxListTile(value:consent,onChanged:busy?null:(v)=>setState(()=>consent=v==true),title:const Text('I consent to credential verification for professional access.')),
    FilledButton(onPressed:busy||!consent?null:()=>submit(false),child:const Text('Submit for independent review')),
    OutlinedButton(onPressed:busy?null:()=>submit(true),child:const Text('Check verification status')),
    if(message.isNotEmpty)Semantics(liveRegion:true,child:Text(message)),
  ]));
}

class CredentialReviewQueue extends StatefulWidget{
  const CredentialReviewQueue({super.key,required this.uid});
  final String uid;
  @override State<CredentialReviewQueue> createState()=>_CredentialReviewQueueState();
}
class _CredentialReviewQueueState extends State<CredentialReviewQueue>{
  String role='',message='';
  bool busy=false;
  List<Map<String,dynamic>> records=[];
  @override void initState(){super.initState();WidgetsBinding.instance.addPostFrameCallback((_){if(mounted)load();});}
  Future<void> reload()async{
    final result=await api('listPlusCredentialReviewQueueV1',{},widget.uid);
    final next=rows(result['requests']);
    if(mounted)setState((){role=result['role'] as String;records=next;message=next.isEmpty?'No pending credential reviews.':'';});
  }
  Future<void> execute(Future<void> Function() work)async{
    if(busy)return;
    setState(()=>busy=true);
    try{await work();}
    catch(_){if(mounted)setState((){role='';records=[];message='Reviewer access or service unavailable. Contact your administrator.';});}
    finally{if(mounted)setState(()=>busy=false);}
  }
  Future<void> load()=>execute(reload);
  Future<void> review(Map<String,dynamic> row,String decision)async{
    if(busy)return;
    String evidence='';
    bool checked=false;
    final platform=role=='platformCredentialReviewer';
    final now=DateTime.now();
    DateTime until=now.add(const Duration(days:90));
    final data=await showDialog<Map<String,dynamic>>(context:context,builder:(ctx)=>StatefulBuilder(builder:(context,setLocal)=>AlertDialog(
      title:Text(decision=='approve'?'Approve verified credentials?':'Reject credentials?'),
      content:SingleChildScrollView(child:Column(mainAxisSize:MainAxisSize.min,children:[
        const Text('Verify the registration independently through the approved professional registry and record the evidence reference. Do not enter confidential documents or patient information.'),
        const SizedBox(height:12),
        TextField(maxLength:128,decoration:const InputDecoration(labelText:'Internal evidence reference'),onChanged:(v)=>setLocal(()=>evidence=v.trim())),
        if(platform&&decision=='approve')OutlinedButton(onPressed:()async{
          final date=await showDatePicker(context:context,initialDate:until,firstDate:now.add(const Duration(days:1)),lastDate:now.add(const Duration(days:364)));
          if(date!=null&&context.mounted)setLocal(()=>until=date);
        },child:Text('Re-verification: '+MaterialLocalizations.of(context).formatMediumDate(until))),
        CheckboxListTile(value:checked,onChanged:(v)=>setLocal(()=>checked=v==true),title:const Text('I independently reviewed this credential and evidence.')),
      ])),actions:[
        TextButton(onPressed:()=>Navigator.pop(ctx),child:const Text('Back')),
        FilledButton(onPressed:checked&&RegExp(r'^[A-Za-z0-9_-]{1,128}$').hasMatch(evidence)?()=>Navigator.pop(ctx,{'subjectUid':row['subjectUid'],'decision':decision,'evidenceRef':evidence,'validUntilMs':until.millisecondsSinceEpoch}):null,child:const Text('Submit review'))
      ])));
    if(data==null||!mounted)return;
    await execute(()async{
      final result=await api('reviewPlusDoctorRegistrationV1',data,widget.uid);
      await reload();
      if(mounted)setState(()=>message='Server recorded: '+(result['status'] as String)+'. Approval is not an access grant.');
    });
  }
  @override Widget build(BuildContext context)=>Scaffold(
    appBar:AppBar(title:const Text('Credential review')),
    body:SafeArea(child:ListView(padding:const EdgeInsets.all(16),children:[
      const Text('Authorized reviewers only. Hospital and platform approval must be independent.'),
      if(role.isNotEmpty)Text(role=='hospitalCredentialReviewer'?'Hospital review queue':'Platform review queue'),
      OutlinedButton(onPressed:busy?null:load,child:const Text('Refresh review queue')),
      for(final row in records)Card(child:Padding(padding:const EdgeInsets.all(16),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
        Text(row['council']?.toString()??'Council unavailable',style:Theme.of(context).textTheme.titleMedium),
        Text('Registration: '+(row['registrationNumber']?.toString()??'')),
        Text('Organization: '+(row['organizationId']?.toString()??'')),
        Text('Account reference: '+(row['subjectUid']?.toString()??'')),
        Wrap(spacing:8,children:[
          FilledButton(onPressed:busy?null:()=>review(row,'approve'),child:const Text('Approve')),
          OutlinedButton(onPressed:busy?null:()=>review(row,'reject'),child:const Text('Reject')),
        ]),
      ]))),
      if(busy)const LinearProgressIndicator(),
      if(message.isNotEmpty)Semantics(liveRegion:true,child:Text(message))
    ])));
}
