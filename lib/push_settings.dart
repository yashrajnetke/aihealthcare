import 'dart:async';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'care_screen_components.dart';
import 'dashboard_motion_icon.dart';
import 'action_feedback.dart';
import 'package:shared_preferences/shared_preferences.dart';

class PushPreferences {
  static const ownerKey='aihc_push_owner_v1',tokenKey='aihc_push_token_v1';
  static Future<void> _queue=Future<void>.value();
  static StreamSubscription<String>? _rotation;
  static Future<void> serial(Future<void> Function() task){
    final next=_queue.then((_)=>task());
    _queue=next.then<void>((_) {},onError:(Object _,StackTrace __){});
    return next;
  }
  static bool live(String uid)=>Firebase.apps.isNotEmpty&&Firebase.app().options.projectId=='aihc-81ac1'&&FirebaseAuth.instance.currentUser?.uid==uid;
  static Future<void> server(String name,String uid,String token)async{
    if(!live(uid))throw StateError('Session unavailable');
    final r=await FirebaseFunctions.instanceFor(region:'us-central1').httpsCallable(name,options:HttpsCallableOptions(timeout:const Duration(seconds:10))).call<dynamic>({'token':token,'consent':true});
    if(!live(uid)||r.data is! Map||r.data['enabled']!=(name=='registerNotificationDeviceV1'))throw StateError('Device registration unavailable');
  }
  static Future<void> bind(String uid,String token,SharedPreferences prefs)async{
    if(!live(uid))throw StateError('Session changed');
    final old=prefs.getString(tokenKey);
    if(old!=null&&old!=token&&prefs.getString(ownerKey)==uid){try{await server('unregisterNotificationDeviceV1',uid,old);}catch(_){}}
    await server('registerNotificationDeviceV1',uid,token);
    await prefs.setString(ownerKey,uid);await prefs.setString(tokenKey,token);
  }
  static Future<void> watch(String uid)async{
    await _rotation?.cancel();
    _rotation=FirebaseMessaging.instance.onTokenRefresh.listen((token){
      unawaited(serial(()async{
        final prefs=await SharedPreferences.getInstance();
        if(live(uid)&&prefs.getString(ownerKey)==uid)await bind(uid,token,prefs);
      }).catchError((Object _){}));
    });
  }
  static Future<void> restore(String uid)=>serial(()async{
    if(!live(uid))return;
    final prefs=await SharedPreferences.getInstance(),old=prefs.getString(ownerKey);
    if(old!=uid){
      if(old!=null){await prefs.remove(ownerKey);await prefs.remove(tokenKey);await FirebaseMessaging.instance.setAutoInitEnabled(false);await FirebaseMessaging.instance.deleteToken();}
      return;
    }
    final settings=await FirebaseMessaging.instance.getNotificationSettings();
    if(settings.authorizationStatus!=AuthorizationStatus.authorized&&settings.authorizationStatus!=AuthorizationStatus.provisional){await clear(uid,prefs);return;}
    final token=await FirebaseMessaging.instance.getToken();
    if(token!=null){await bind(uid,token,prefs);await watch(uid);}
  });
  static Future<void> enable(String uid)=>serial(()async{
    if(!live(uid))throw StateError('Session unavailable');
    final prefs=await SharedPreferences.getInstance();
    final settings=await FirebaseMessaging.instance.requestPermission();
    if(settings.authorizationStatus!=AuthorizationStatus.authorized&&settings.authorizationStatus!=AuthorizationStatus.provisional)throw StateError('Notification permission denied');
    if(!live(uid))throw StateError('Session changed');
    await FirebaseMessaging.instance.setAutoInitEnabled(true);
    final token=await FirebaseMessaging.instance.getToken();
    if(token==null)throw StateError('No device token');
    await bind(uid,token,prefs);await watch(uid);
  });
  static Future<void> clear(String uid,SharedPreferences prefs)async{
    final old=prefs.getString(tokenKey);
    await _rotation?.cancel();_rotation=null;
    await prefs.remove(ownerKey);await prefs.remove(tokenKey);
    if(!live(uid))return;
    bool serverFailed=false;
    if(old!=null){try{await server('unregisterNotificationDeviceV1',uid,old);}catch(_){serverFailed=true;}}
    await FirebaseMessaging.instance.setAutoInitEnabled(false);
    await FirebaseMessaging.instance.deleteToken();
    if(serverFailed)throw StateError('Local alerts disabled; server revocation could not be confirmed');
  }
  static Future<void> disable(String uid)=>serial(()async{
    if(!live(uid))return;
    await clear(uid,await SharedPreferences.getInstance());
  });
  static Future<void> logoutCleanup()async{
    final uid=FirebaseAuth.instance.currentUser?.uid;
    if(uid!=null){try{await disable(uid);}catch(_){}}
  }
}
class PushSettings extends StatefulWidget{
  const PushSettings({super.key,required this.uid});
  final String uid;
  @override State<PushSettings> createState()=>_PushSettingsState();
}
class _PushSettingsState extends State<PushSettings>{
  bool busy=false;
  String message='';
  Future<void> apply(bool enable)async{
    if(busy)return;
    setState((){busy=true;message='';});
    try{
      if(enable){await PushPreferences.enable(widget.uid);}else{await PushPreferences.disable(widget.uid);}
      if(mounted)setState(()=>message=enable?'Device registered for generic alerts. Delivery must be verified on this device.':'Device registration removed.');
    }catch(_){if(mounted)setState(()=>message='Could not confirm notification settings. Check Android permission and server access. You can disable notifications in Android settings.');}
    finally{if (mounted) { setState(() => busy = false); showActionFeedback(context, message); }}
  }
  @override Widget build(BuildContext context)=>Scaffold(
    appBar:AppBar(title:const Text('Push notifications')),
    body:SafeArea(child:ListView(padding:const EdgeInsets.all(20),children:[
      const CareBanner(eyebrow:'ACCOUNT SETTINGS',title:'Stay informed',description:'Manage generic update notifications.',icon:Icons.notifications_outlined),
        const SizedBox(height:14),
        const CareNotice(title:'Notification privacy',message:'Optional generic update alerts. No patient name, diagnosis, prescription or booking detail appears in the alert. Tap the app notification to open the app and check your authorized dashboard. Delivery is best effort, never emergency dispatch.'),
        const SizedBox(height:14),
      const SizedBox(height:16),
      FilledButton.icon(onPressed:busy?null:()=>apply(true),icon:const DashboardMotionIcon(Icons.notifications_outlined),label:const Text('Enable or renew notifications')),
      const SizedBox(height:12),
      OutlinedButton(onPressed:busy?null:()=>apply(false),child:const Text('Disable notifications on this device')),
      if(busy)const LinearProgressIndicator(),
      if(message.isNotEmpty)Semantics(liveRegion:true,child:Text(message)),
    ])));
}
