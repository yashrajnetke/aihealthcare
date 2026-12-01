import 'package:flutter/material.dart';
import 'auth_gate.dart';
import 'backend.dart';
import 'profile.dart';
import 'account_verification.dart';
import 'donation_history.dart';
import 'donors.dart';
import 'blood_requests.dart';
import 'blood_bank_finder.dart';
void main()=>runApp(const HealthApp());
class HealthApp extends StatelessWidget {
 const HealthApp({super.key});
 @override Widget build(BuildContext context)=>MaterialApp(title:'AI Health Care',theme:ThemeData(colorSchemeSeed:const Color(0xffd93259),useMaterial3:true),home:const AuthGate(child: Shell()));
}
class Shell extends StatefulWidget {
 const Shell({super.key});
 @override State<Shell> createState()=>_ShellState();
}
class _ShellState extends State<Shell>{
 int page=-1;
 @override Widget build(BuildContext context){
 if(page<0)return Scaffold(body:Center(child:Column(mainAxisSize:MainAxisSize.min,children:[const Icon(Icons.favorite,color:Colors.pink,size:100),const Text('AI HEALTH CARE',style:TextStyle(fontSize:30,fontWeight:FontWeight.bold)),const Text('Every drop matters'),FilledButton(onPressed:()=>setState(()=>page=0),child:const Text('Get started'))])));
 final screens=<Widget>[
 Column(crossAxisAlignment:CrossAxisAlignment.start,children:[const Text('Donate blood, save lives',style:TextStyle(fontSize:28,fontWeight:FontWeight.bold)),const Text('Blood donation and personal health tools. Confirm availability with your hospital.'),for(final entry in ['Find donors','Emergency request','AI assistant','Profile']) Card(child:ListTile(title:Text(entry),trailing:const Icon(Icons.chevron_right),onTap:()=>setState(()=>page=['Find donors','Emergency request','AI assistant','Profile'].indexOf(entry)+1))),Card(child:ListTile(leading:const Icon(Icons.map_outlined),title:const Text('Find blood banks and hospitals'),trailing:const Icon(Icons.chevron_right),onTap:()=>Navigator.of(context).push(MaterialPageRoute<void>(builder:(_)=>const BloodBankFinder()))))]),
 const DonorDirectory(),
 const BloodRequests(),
 const Column(children:[Icon(Icons.smart_toy,size:64),Text('AI Health Assistant'),Text('AI service not connected. Consult qualified medical professionals.')]),
 Column(children:[const Icon(Icons.person,size:64),const Text('Your profile'),const AccountVerification(),const ProfileEditor(),FilledButton(onPressed:() async {try {await HealthBackend().logout();} catch (_) {if(context.mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content:Text('Sign out failed. Try again.')));}},child:const Text('Sign out')),ListTile(title:const Text('Donation history'),trailing:const Icon(Icons.chevron_right),onTap:()=>Navigator.of(context).push(MaterialPageRoute<void>(builder:(_)=>const DonationHistory()))),const ListTile(title:Text('Smartwatch'),subtitle:Text('Not available yet'))])
 ];
 return Scaffold(appBar:AppBar(title:const Text('AI Health Care')),body:ListView(padding:const EdgeInsets.all(20),children:[screens[page]]),bottomNavigationBar:NavigationBar(selectedIndex:page,onDestinationSelected:(v)=>setState(()=>page=v),destinations:const [NavigationDestination(icon:Icon(Icons.home),label:'Home'),NavigationDestination(icon:Icon(Icons.bloodtype),label:'Donors'),NavigationDestination(icon:Icon(Icons.emergency),label:'Request'),NavigationDestination(icon:Icon(Icons.chat),label:'AI Chat'),NavigationDestination(icon:Icon(Icons.person),label:'Profile')]));
 }
}
