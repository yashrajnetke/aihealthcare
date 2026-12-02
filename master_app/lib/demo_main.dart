// Standalone offline UI sandbox. Never imports or initializes Firebase.
// All credentials and records here are public synthetic test fixtures.
import 'package:flutter/material.dart';

const demoEmail = 'developer@aihc.test';
const demoPassword = 'AIHC-Demo-2026!';
void main() => runApp(const DemoApp());

class DemoApp extends StatelessWidget {
  const DemoApp({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'AI Health Care Plus Demo', debugShowCheckedModeBanner: false,
    theme: ThemeData(useMaterial3: true, colorSchemeSeed: const Color(0xff087f8c),
      inputDecorationTheme: const InputDecorationTheme(border: OutlineInputBorder())),
    home: const DemoSession(),
  );
}

class DemoRecord {
  DemoRecord(this.title, this.detail, this.status, this.next);
  final String title, detail;
  String status;
  final List<String> next;
}
class DemoModule {
  DemoModule(this.name, this.icon, this.records);
  final String name;
  final IconData icon;
  final List<DemoRecord> records;
}
class DemoRole {
  DemoRole(this.name, this.icon, this.modules);
  final String name;
  final IconData icon;
  final List<DemoModule> modules;
}
DemoRecord record(String t,String d,String s,List<String> n)=>DemoRecord(t,d,s,n);
List<DemoRole> seedDemo() => [
  DemoRole('Hospital', Icons.local_hospital, [
    DemoModule('Bed inventory', Icons.bed, [
      for(final type in ['General','ICU','Oxygen','Pediatric'])
        record('$type · DEMO-01','Synthetic hospital • physically reviewed fixture','Available',['Unavailable','Needs review','Available']),
      record('General · DEMO-02','Synthetic hospital • bed 02','Needs review',['Available','Unavailable']),
    ]),
    DemoModule('Emergency bed requests', Icons.emergency, [
      record('DEMO-REQ-01','Test patient 01 • General • no real dispatch','Requested',['Reserved','Declined','Admitted','Released for review']),
      record('DEMO-REQ-02','Test patient 02 • ICU','Requested',['Reserved','Declined','Admitted','Released for review']),
    ]),
    DemoModule('Admission and discharge',Icons.medical_services,[
      record('DEMO-ADM-01','Test patient 03 • general ward','Admitted',['Discharged']),
    ]),
    DemoModule('Doctor management',Icons.people,[
      record('Test Doctor 01','General medicine • synthetic clinician','Active',['Inactive','Active']),
    ]),
    DemoModule('Appointment management',Icons.calendar_month,[
      record('DEMO-APT-01','Test patient 01 • general consultation • 10:30','Requested',['Confirmed','Declined','Completed']),
    ]),
  ]),
  DemoRole('Doctor',Icons.medical_services,[
    DemoModule('Appointment requests',Icons.calendar_today,[
      record('DEMO-APT-02','Test patient 02 • consultation • 11:30','Requested',['Confirmed','Declined','Completed']),
    ]),
    DemoModule('Patient history',Icons.history,[
      record('Test patient 01','Synthetic ID DEMO-P01 • age 35 • example follow-up','Sample record',[]),
    ]),
    DemoModule('Prescription management',Icons.description,[
      record('DEMO-RX-01','Empty sample prescription template • no medication or dosage','Draft',['Reviewed in demo','Archived']),
    ]),
    DemoModule('Medical reports',Icons.assignment,[
      record('DEMO-RPT-01','Synthetic report metadata • no real clinical results','Pending review',['Reviewed in demo']),
    ]),
    DemoModule('Consultation schedule',Icons.schedule,[
      record('Demo slot 10:30','General consultation • 30 min','Open',['Closed','Open']),
      record('Demo slot 11:30','Follow-up • 30 min','Open',['Closed','Open']),
    ]),
  ]),
  DemoRole('Blood Bank',Icons.bloodtype,[
    DemoModule('Blood stock management',Icons.inventory_2,[
      for(final group in ['A+','A-','B+','B-','AB+','AB-','O+','O-'])
        for(final component in ['Red cells','Platelets','Plasma','Whole blood'])
          record('$group · $component','Synthetic stock count • not available for transfusion','0 units',['0 units','5 units','10 units','15 units']),
    ]),
    DemoModule('Emergency blood requests',Icons.emergency,[
      record('DEMO-BR-01','Test hospital • O+ • 2 reported units • no real dispatch','Requested',['Acknowledged','Closed']),
    ]),
    DemoModule('Donor management',Icons.people_alt,[
      record('Test donor 01','DEMO-D01 • O+ • fictional contact details withheld','Pending review',['Reviewed in demo','Inactive']),
    ]),
    DemoModule('Blood reservations',Icons.bookmark,[
      record('DEMO-RES-01','Synthetic request • no compatibility or allocation decision','Requested',['Demo reserved','Cancelled']),
    ]),
    DemoModule('Donation appointments',Icons.event,[
      record('DEMO-DON-01','Test donor 02 • 14:00 • no real appointment','Requested',['Confirmed','Cancelled','Completed']),
    ]),
  ]),
  DemoRole('Administration',Icons.admin_panel_settings,[
    DemoModule('Hospital approvals',Icons.local_hospital,[
      record('Synthetic hospital 01','DEMO-H01 • test organization','Pending',['Demo approved','Demo rejected']),
    ]),
    DemoModule('Doctor verification',Icons.verified_user,[
      record('Test Doctor 01','TEST MEDICAL COUNCIL • DEMO-0001 • fictional credential','Pending hospital review',['Demo hospital reviewed','Demo platform reviewed','Demo rejected']),
    ]),
    DemoModule('Blood bank approvals',Icons.bloodtype,[
      record('Synthetic blood bank 01','DEMO-B01 • test organization','Pending',['Demo approved','Demo rejected']),
    ]),
    DemoModule('User management',Icons.manage_accounts,[
      record('Developer tester',demoEmail+' • offline-only account','Active',['Disabled in demo','Active']),
    ]),
    DemoModule('Security and audit logs',Icons.security,[]),
    DemoModule('System monitoring',Icons.monitor_heart,[
      record('Offline demo engine','No backend connection • no real data access','Local only',[]),
      record('Production Firebase','Not connected in this build','Isolated',[]),
    ]),
  ]),
];

class DemoSession extends StatefulWidget {
  const DemoSession({super.key});
  @override State<DemoSession> createState()=>_DemoSessionState();
}
class _DemoSessionState extends State<DemoSession>{
  final email=TextEditingController(text:demoEmail);
  final password=TextEditingController(text:demoPassword);
  bool signedIn=false, hide=true;
  String error='';
  List<DemoRole> roles=seedDemo();
  final audit=<String>[];
  @override void dispose(){email.dispose();password.dispose();super.dispose();}
  void login(){
    setState((){
      signedIn=email.text.trim()==demoEmail && password.text==demoPassword;
      error=signedIn?'':'Use the supplied offline demo credentials.';
      if(signedIn)audit.add('Developer demo login');
    });
  }
  void logout(){setState((){signedIn=false;password.clear();error='';});}
  void reset(){setState((){roles=seedDemo();audit.clear();});}
  @override Widget build(BuildContext context){
    if(signedIn)return DemoHome(roles:roles,audit:audit,onLogout:logout,onReset:reset);
    return Scaffold(appBar:AppBar(title:const Text('AI Health Care Plus Demo')),body:SafeArea(child:ListView(
      padding:const EdgeInsets.all(24),children:[
        const DemoNotice(),
        const SizedBox(height:28),const Icon(Icons.health_and_safety,size:76,color:Color(0xff087f8c)),
        const SizedBox(height:12),Text('Developer access',style:Theme.of(context).textTheme.headlineMedium),
        const Text('Explore every role without staff verification. These credentials are for this offline sandbox only.'),
        const SizedBox(height:24),
        TextField(key:const Key('demo-email'),controller:email,decoration:const InputDecoration(labelText:'Demo email'),keyboardType:TextInputType.emailAddress),
        const SizedBox(height:16),
        TextField(key:const Key('demo-password'),controller:password,obscureText:hide,
          decoration:InputDecoration(labelText:'Demo password',suffixIcon:IconButton(onPressed:()=>setState(()=>hide=!hide),icon:Icon(hide?Icons.visibility:Icons.visibility_off)))),
        const SizedBox(height:20),
        FilledButton(onPressed:login,child:const Text('Enter developer dashboard')),
        if(error.isNotEmpty)Text(error),
      ],
    )));
  }
}
class DemoNotice extends StatelessWidget{
  const DemoNotice({super.key});
  @override Widget build(BuildContext context)=>Container(
    padding:const EdgeInsets.all(12),
    decoration:BoxDecoration(color:Theme.of(context).colorScheme.tertiaryContainer,borderRadius:BorderRadius.circular(12)),
    child:const Row(children:[Icon(Icons.science_outlined),SizedBox(width:8),Expanded(child:Text('OFFLINE DEMO • fictional data only • no Firebase access'))]));
}
class DemoHome extends StatelessWidget{
  const DemoHome({super.key,required this.roles,required this.audit,required this.onLogout,required this.onReset});
  final List<DemoRole> roles;
  final List<String> audit;
  final VoidCallback onLogout,onReset;
  @override Widget build(BuildContext context)=>Scaffold(
    appBar:AppBar(title:const Text('Developer dashboard'),actions:[IconButton(tooltip:'Sign out',onPressed:onLogout,icon:const Icon(Icons.logout))]),
    body:ListView(padding:const EdgeInsets.all(16),children:[
      const DemoNotice(),const SizedBox(height:20),
      Text('Choose a workspace',style:Theme.of(context).textTheme.headlineSmall),
      const Text('Test all roles without changing a real staff account.'),
      const SizedBox(height:12),
      for(final role in roles)Card(child:ListTile(
        leading:Icon(role.icon,size:34,color:Theme.of(context).colorScheme.primary),
        title:Text(role.name),subtitle:Text('${role.modules.length} modules • synthetic records'),
        trailing:const Icon(Icons.chevron_right),
        onTap:()=>Navigator.push(context,MaterialPageRoute<void>(builder:(_)=>DemoWorkspace(role:role,audit:audit))))),
      const SizedBox(height:12),
      OutlinedButton(onPressed:()async{
        final result=await showDialog<bool>(context:context,builder:(c)=>AlertDialog(title:const Text('Reset demo data?'),content:const Text('Restore the original local test fixtures.'),actions:[TextButton(onPressed:()=>Navigator.pop(c,false),child:const Text('Cancel')),FilledButton(onPressed:()=>Navigator.pop(c,true),child:const Text('Reset'))]));
        if(result==true)onReset();
      },child:const Text('Reset demo data'))
    ]));
}
class DemoWorkspace extends StatelessWidget{
  const DemoWorkspace({super.key,required this.role,required this.audit});
  final DemoRole role;
  final List<String> audit;
  @override Widget build(BuildContext context)=>Scaffold(
    appBar:AppBar(title:Text('${role.name} dashboard')),
    body:ListView(padding:const EdgeInsets.all(16),children:[
      const DemoNotice(),const SizedBox(height:16),
      for(final module in role.modules)Card(child:ListTile(leading:Icon(module.icon),title:Text(module.name),trailing:const Icon(Icons.chevron_right),
        onTap:()=>Navigator.push(context,MaterialPageRoute<void>(builder:(_)=>DemoModulePage(module:module,audit:audit))))),
    ]));
}
class DemoModulePage extends StatefulWidget{
  const DemoModulePage({super.key,required this.module,required this.audit});
  final DemoModule module;
  final List<String> audit;
  @override State<DemoModulePage> createState()=>_DemoModulePageState();
}
class _DemoModulePageState extends State<DemoModulePage>{
  Future<void> edit(DemoRecord row) async{
    final selected=await showDialog<String>(context:context,builder:(c)=>SimpleDialog(
      title:const Text('Choose demo state'),
      children:[for(final state in row.next)SimpleDialogOption(onPressed:()=>Navigator.pop(c,state),child:Text(state))],
    ));
    if(!mounted||selected==null)return;
    setState((){
      widget.audit.add('${widget.module.name}: ${row.title} — ${row.status} → $selected');
      row.status=selected;
    });
  }
  @override Widget build(BuildContext context)=>Scaffold(
    appBar:AppBar(title:Text(widget.module.name)),
    body:ListView(padding:const EdgeInsets.all(16),children:[
      const DemoNotice(),const SizedBox(height:12),
      if(widget.module.name=='Security and audit logs')...[
        if(widget.audit.isEmpty)const Text('No local activity yet.'),
        for(final entry in widget.audit.reversed)Card(child:ListTile(leading:const Icon(Icons.history),title:Text(entry))),
      ]else
        for(final row in widget.module.records)Card(child:Padding(padding:const EdgeInsets.all(16),child:Column(
          crossAxisAlignment:CrossAxisAlignment.start,children:[
            Text(row.title,style:Theme.of(context).textTheme.titleMedium),
            const SizedBox(height:6),Text(row.detail),const SizedBox(height:8),
            Chip(label:Text(row.status)),
            if(row.next.isNotEmpty)Align(alignment:Alignment.centerRight,child:OutlinedButton(onPressed:()=>edit(row),child:const Text('Update demo state'))),
          ],
        ))),
    ]));
}
