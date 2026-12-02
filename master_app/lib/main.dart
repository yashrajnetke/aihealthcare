import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_functions/cloud_functions.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  try {
    const appId=String.fromEnvironment('FIREBASE_APP_ID');
    const apiKey=String.fromEnvironment('FIREBASE_API_KEY');
    const sender=String.fromEnvironment('FIREBASE_SENDER_ID');
    if(appId.isEmpty||apiKey.isEmpty||sender.isEmpty) throw StateError('Configuration required');
    await Firebase.initializeApp(options:const FirebaseOptions(apiKey:apiKey,appId:appId,messagingSenderId:sender,projectId:'aihc-81ac1'));
    runApp(const MasterApp());
  } catch (_) {
    runApp(const MaterialApp(home:Scaffold(body:Center(child:Text('AI Health Care Plus Firebase configuration required.')))));
  }
}
class MasterApp extends StatelessWidget {
  const MasterApp({super.key});
  @override Widget build(BuildContext context)=>MaterialApp(title:'AI Health Care Plus',
    theme:ThemeData(colorSchemeSeed:const Color(0xff00695c),useMaterial3:true),
    home:StreamBuilder<User?>(stream:FirebaseAuth.instance.authStateChanges(),builder:(context,snapshot){
      if(snapshot.connectionState==ConnectionState.waiting) return const Scaffold(body:Center(child:CircularProgressIndicator()));
      final user=snapshot.data;
      return user==null?const StaffLogin():StaffGate(key:ValueKey(user.uid),uid:user.uid);
    }));
}
Future<Map<String,dynamic>> api(String name, Map<String,dynamic> args,String owner) async {
  if(FirebaseAuth.instance.currentUser?.uid!=owner) throw StateError('Session changed');
  final result=await FirebaseFunctions.instanceFor(region:'us-central1').httpsCallable(name).call<dynamic>(args);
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
              if(!RegExp(r'^[0-9]{6}
    finally{if(mounted)setState(()=>busy=false);}
  }
  @override Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:const Text('AI Health Care Plus')),body:ListView(padding:const EdgeInsets.all(24),children:[
    const Icon(Icons.local_hospital,size:56),const Text('Authorized hospital and blood bank staff only. Accounts are provisioned by administrators.'),
    TextField(controller:email,keyboardType:TextInputType.emailAddress,decoration:const InputDecoration(labelText:'Work email')),
    TextField(controller:password,obscureText:true,decoration:const InputDecoration(labelText:'Password')),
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
  @override Widget build(BuildContext context)=>FutureBuilder<Map<String,dynamic>>(future:access,builder:(context,snapshot){
    final role=snapshot.data?['role'];
    if(snapshot.connectionState==ConnectionState.done&&['hospital','bloodBank'].contains(role)){
      return StaffDashboard(uid:widget.uid,role:role as String,duty:snapshot.data!['duty'] as String);
    }
    return Scaffold(appBar:AppBar(title:const Text('Staff access'),actions:[IconButton(onPressed:()=>FirebaseAuth.instance.signOut(),icon:const Icon(Icons.logout))]),
      body:Center(child:snapshot.connectionState!=ConnectionState.done?const CircularProgressIndicator():Column(mainAxisSize:MainAxisSize.min,children:[
        const Text('Access denied until authenticator verification, staff approval and applicable medical credentials are current.'),
        OutlinedButton(onPressed:()=>Navigator.of(context).push(MaterialPageRoute<void>(builder:(_)=>DoctorRegistration(uid:widget.uid))),child:const Text('Invited doctor registration')),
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
  List<Map<String,dynamic>> data=[];
  bool get hospital=>widget.role=='hospital';
  Future<void> perform(Future<void> Function() work) async{
    if(busy)return;
    setState((){busy=true;message='';});
    try{await work();}
    catch(_){if(mounted)setState((){data=[];message='Could not verify the operation. Refresh or contact your administrator.';});}
    finally{if(mounted)setState(()=>busy=false);}
  }
  Future<void> load(String name) => perform(() async {
    setState((){section=name;data=[];});
    await reload();
  });
  Future<void> reload() async{
    final (endpoint,key,args)=switch(section){
      'Appointments'=>('listAppointmentsV1','appointments',<String,dynamic>{'providerView':true}),
      'Bed requests'=>('listAssignedHospitalBedRequestsV1','requests',<String,dynamic>{}),
      'Bed inventory'=>('listMasterBedsV1','beds',<String,dynamic>{}),
      _=>('listMasterBloodStockV1','stock',<String,dynamic>{}),
    };
    final result=rows((await api(endpoint,args,widget.uid))[key]);
    if(mounted)setState(()=>data=result);
  }
  Future<bool> confirm(String label) async=>await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(
    title:Text(label),content:const Text('Confirm that you have reviewed the current physical or clinical workflow and are authorized to perform this action.'),
    actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('Back')),FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('Confirm'))]))==true;
  Future<void> change(Map<String,dynamic> row,String action) async{
    if(!await confirm(action)||!mounted)return;
    await perform(() async{
      if(section=='Appointments'){
        await api('updateAppointmentV1',{'id':row['id'],'action':action},widget.uid);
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
    appBar:AppBar(title:Text(hospital?'AIHC Plus · Hospital':'AIHC Plus · Blood bank'),actions:[IconButton(onPressed:()=>FirebaseAuth.instance.signOut(),icon:const Icon(Icons.logout))]),
    body:ListView(padding:const EdgeInsets.all(16),children:[
      const Text('Use current server records and verified organization workflows. No emergency dispatch or clinical allocation is automated.'),
      Wrap(spacing:8,children:[for(final name in hospital?(widget.duty=='doctor'?['Appointments']:['Bed requests','Bed inventory']):['Blood stock'])
        ChoiceChip(label:Text(name),selected:section==name,onSelected:busy?null:(_)=>load(name))]),
      if(section.isNotEmpty)OutlinedButton(onPressed:busy?null:()=>load(section),child:const Text('Refresh')),
      if(section=='Blood stock')FilledButton(onPressed:busy?null:()=>stockEditor(),child:const Text('Report new stock category')),
      for(final row in data)Card(child:Padding(padding:const EdgeInsets.all(12),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
        Text(section=='Blood stock'?'${row['group']} · ${row['component']} · ${row['units']} reported units':'${row['id']} · ${row['state']}'),
        if(section=='Blood stock')Text('Updated: ${row['updatedMs']} (server milliseconds)'),
        if(section=='Appointments'&&row['state']=='requested')...[
          TextButton(onPressed:busy?null:()=>change(row,'confirm'),child:const Text('Confirm appointment')),
          TextButton(onPressed:busy?null:()=>change(row,'decline'),child:const Text('Decline'))],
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
).hasMatch(value))return;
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
    TextField(controller:email,keyboardType:TextInputType.emailAddress,decoration:const InputDecoration(labelText:'Work email')),
    TextField(controller:password,obscureText:true,decoration:const InputDecoration(labelText:'Password')),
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
  @override Widget build(BuildContext context)=>FutureBuilder<Map<String,dynamic>>(future:access,builder:(context,snapshot){
    final role=snapshot.data?['role'];
    if(snapshot.connectionState==ConnectionState.done&&['hospital','bloodBank'].contains(role)){
      return StaffDashboard(uid:widget.uid,role:role as String);
    }
    return Scaffold(appBar:AppBar(title:const Text('Staff access'),actions:[IconButton(onPressed:()=>FirebaseAuth.instance.signOut(),icon:const Icon(Icons.logout))]),
      body:Center(child:snapshot.connectionState!=ConnectionState.done?const CircularProgressIndicator():Column(mainAxisSize:MainAxisSize.min,children:[
        const Text('Approved staff membership could not be verified.'),
        OutlinedButton(onPressed:()=>setState(()=>access=api('getMasterProviderAccessV1',{},widget.uid)),child:const Text('Retry'))
      ])));
  });
}
class StaffDashboard extends StatefulWidget{
  const StaffDashboard({super.key,required this.uid,required this.role});
  final String uid,role;
  @override State<StaffDashboard> createState()=>_StaffDashboardState();
}
class _StaffDashboardState extends State<StaffDashboard>{
  String section='',message=''; bool busy=false;
  List<Map<String,dynamic>> data=[];
  bool get hospital=>widget.role=='hospital';
  Future<void> perform(Future<void> Function() work) async{
    if(busy)return;
    setState((){busy=true;message='';});
    try{await work();}
    catch(_){if(mounted)setState((){data=[];message='Could not verify the operation. Refresh or contact your administrator.';});}
    finally{if(mounted)setState(()=>busy=false);}
  }
  Future<void> load(String name) => perform(() async {
    setState((){section=name;data=[];});
    await reload();
  });
  Future<void> reload() async{
    final (endpoint,key,args)=switch(section){
      'Appointments'=>('listAppointmentsV1','appointments',<String,dynamic>{'providerView':true}),
      'Bed requests'=>('listAssignedHospitalBedRequestsV1','requests',<String,dynamic>{}),
      'Bed inventory'=>('listMasterBedsV1','beds',<String,dynamic>{}),
      _=>('listMasterBloodStockV1','stock',<String,dynamic>{}),
    };
    final result=rows((await api(endpoint,args,widget.uid))[key]);
    if(mounted)setState(()=>data=result);
  }
  Future<bool> confirm(String label) async=>await showDialog<bool>(context:context,builder:(ctx)=>AlertDialog(
    title:Text(label),content:const Text('Confirm that you have reviewed the current physical or clinical workflow and are authorized to perform this action.'),
    actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('Back')),FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('Confirm'))]))==true;
  Future<void> change(Map<String,dynamic> row,String action) async{
    if(!await confirm(action)||!mounted)return;
    await perform(() async{
      if(section=='Appointments'){
        await api('updateAppointmentV1',{'id':row['id'],'action':action},widget.uid);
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
    appBar:AppBar(title:Text(hospital?'AIHC Plus · Hospital':'AIHC Plus · Blood bank'),actions:[IconButton(onPressed:()=>FirebaseAuth.instance.signOut(),icon:const Icon(Icons.logout))]),
    body:ListView(padding:const EdgeInsets.all(16),children:[
      const Text('Use current server records and verified organization workflows. No emergency dispatch or clinical allocation is automated.'),
      Wrap(spacing:8,children:[for(final name in hospital?['Appointments','Bed requests','Bed inventory']:['Blood stock'])
        ChoiceChip(label:Text(name),selected:section==name,onSelected:busy?null:(_)=>load(name))]),
      if(section.isNotEmpty)OutlinedButton(onPressed:busy?null:()=>load(section),child:const Text('Refresh')),
      if(section=='Blood stock')FilledButton(onPressed:busy?null:()=>stockEditor(),child:const Text('Report new stock category')),
      for(final row in data)Card(child:Padding(padding:const EdgeInsets.all(12),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
        Text(section=='Blood stock'?'${row['group']} · ${row['component']} · ${row['units']} reported units':'${row['id']} · ${row['state']}'),
        if(section=='Blood stock')Text('Updated: ${row['updatedMs']} (server milliseconds)'),
        if(section=='Appointments'&&row['state']=='requested')...[
          TextButton(onPressed:busy?null:()=>change(row,'confirm'),child:const Text('Confirm appointment')),
          TextButton(onPressed:busy?null:()=>change(row,'decline'),child:const Text('Decline'))],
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
