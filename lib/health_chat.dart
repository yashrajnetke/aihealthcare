import 'package:flutter/material.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'auth_theme.dart';
import 'ai_assistant_nav_orb.dart';
import 'care_screen_components.dart';

typedef HealthQuestionCall = Future<Object?> Function(Map<String,dynamic> payload);

Future<Object?> _requestEducation(Map<String,dynamic> payload) async {
  final call = FirebaseFunctions.instanceFor(region:'us-central1').httpsCallable(
    'healthEducationV1', options:HttpsCallableOptions(timeout:const Duration(seconds:50)));
  return (await call.call<dynamic>(payload)).data;
}

class HealthChat extends StatefulWidget {
  const HealthChat({super.key,this.request = _requestEducation});
  final HealthQuestionCall request;
  @override State<HealthChat> createState()=>_HealthChatState();
}

class _HealthChatState extends State<HealthChat> {
  final question=TextEditingController();
  final focus=FocusNode();
  final conversation=ScrollController();
  bool busy=false,confirming=false;
  bool get locked=>busy||confirming;
  String error='',language='en',mode='general';
  String? pendingQuestion;
  static const modes=<String,String>{
    'app_guide':'Help using AI Health Care',
    'general':'General health education',
    'symptoms':'Understand symptoms',
    'report_terms':'Understand medical report terms',
    'prevention':'Preventive health',
    'specialty':'Understand doctor specialties',
  };
  static const languages={'en':'English','mr':'मराठी','hi':'हिन्दी'};
  final messages=<({String question,String answer})>[];
  bool get canInclude=>messages.isNotEmpty&&messages.last.answer.length<=4000;
  bool get canSend=>!locked&&question.text.trim().length>=3&&question.text.trim().length<=1500;

  @override void dispose(){
    focus.dispose();question.dispose();conversation.dispose();super.dispose();
  }

  void scrollLatest(){
    WidgetsBinding.instance.addPostFrameCallback((_){
      if(!mounted||!conversation.hasClients)return;
      final position=conversation.position;
      if(MediaQuery.disableAnimationsOf(context)){
        conversation.jumpTo(position.maxScrollExtent);
      }else{
        conversation.animateTo(position.maxScrollExtent,duration:const Duration(milliseconds:250),curve:Curves.easeOut);
      }
    });
  }

  Future<void> send() async {
    if(!canSend)return;
    final value=question.text.trim();
    final replyLanguage=language, educationMode=mode;
    final previous=canInclude?messages.last:null;
    var sharePrevious=false;
    focus.unfocus();
    setState((){confirming=true;error='';});
    bool? approved;
    try {
      approved=await showDialog<bool>(context:context,builder:(context)=>
        StatefulBuilder(builder:(context,update)=>AlertDialog(
          title:const Text('Confirm before sending'),
          scrollable:true,
          content:Column(mainAxisSize:MainAxisSize.min,crossAxisAlignment:CrossAxisAlignment.start,children:[
            const Text('Send this question to Google Gemini through the app server. Do not include names, contact information or personal medical records.'),
            const SizedBox(height:12),
            Text(value),
            const SizedBox(height:12),
            Text('Reply language: ${languages[replyLanguage]}'),
            Text('Topic: ${modes[educationMode]}'),
            if(previous!=null)CheckboxListTile(
              key:const ValueKey('ai-previous-consent'),
              contentPadding:EdgeInsets.zero,controlAffinity:ListTileControlAffinity.leading,
              title:const Text('Include my previous question and answer for this follow-up'),
              value:sharePrevious,onChanged:(v)=>update(()=>sharePrevious=v==true)),
            const SizedBox(height:8),
            const Text('General education only. AI may make mistakes. Not for diagnosis or treatment. For urgent symptoms or blood needs, contact emergency services or your treating hospital.'),
          ]),
          actions:[
            TextButton(onPressed:()=>Navigator.pop(context,false),child:const Text('Cancel')),
            FilledButton(key:const ValueKey('ai-confirm-send'),
              onPressed:()=>Navigator.pop(context,true),child:const Text('Agree and send')),
          ],
        )));
    } finally {
      if(mounted)setState(()=>confirming=false);
    }
    if(!mounted||approved!=true)return;
    if(question.text.trim()!=value||language!=replyLanguage||mode!=educationMode||busy)return;
    final payload=<String,dynamic>{
      'question':value,'consent':true,'language':replyLanguage,'mode':educationMode,
      if(sharePrevious&&previous!=null)...{'includePrevious':true,'previous':{'question':previous.question,'answer':previous.answer}},
    };
    setState((){busy=true;error='';pendingQuestion=value;});
    scrollLatest();
    try{
      final data=await widget.request(payload);
      if(data is! Map||data['answer'] is! String||(data['answer'] as String).trim().isEmpty){
        throw StateError('Invalid answer');
      }
      if(!mounted)return;
      setState((){
        messages.add((question:value,answer:data['answer'] as String));
        if(messages.length>10)messages.removeAt(0);
        question.clear();
      });
    }on FirebaseFunctionsException catch(e){
      if(mounted)setState(()=>error=switch(e.code){
        'permission-denied'||'unauthenticated'=>'Sign in and verify your email first.',
        'resource-exhausted'=>'Usage limit reached. Try later.',
        'deadline-exceeded'||'unavailable'=>'No answer was received. Check your connection and tap send to retry.',
        'failed-precondition'||'not-found'||'unimplemented'=>'The AI server is not configured or deployed. Please contact the app administrator.',
        'invalid-argument'=>'The question could not be accepted. Review its content and try again.',
        _=>'AI service unavailable. No answer was received.',
      });
    }catch(_){
      if(mounted)setState(()=>error='AI service unavailable. No answer was received.');
    }finally{
      if(mounted){setState((){busy=false;pendingQuestion=null;});scrollLatest();}
    }
  }

  void chooseTopic(String value,{String? suggestion}){
    if(locked)return;
    setState((){
      mode=value;error='';
      if(suggestion!=null&&question.text.trim().isEmpty){
        question.text=suggestion;
        question.selection=TextSelection.collapsed(offset:suggestion.length);
      }
    });
  }

  Widget welcome(BuildContext context){
    final t=Theme.of(context),c=t.colorScheme;
    final shortcuts=<({String label,String mode,IconData icon,String? suggestion})>[
      (label:'General health',mode:'general',icon:Icons.favorite_outline,suggestion:null),
      (label:'Blood donation',mode:'general',icon:Icons.bloodtype_outlined,suggestion:'What should I know about blood donation?'),
      (label:'Healthy lifestyle',mode:'prevention',icon:Icons.directions_walk,suggestion:null),
      (label:'Health education',mode:'general',icon:Icons.menu_book_outlined,suggestion:null),
    ];
    return Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
      Center(child:SizedBox(width:106,height:90,child:FittedBox(child:const AiAssistantNavOrb()))),
      const SizedBox(height:12),
      Text('How can I help you today?',textAlign:TextAlign.center,style:t.textTheme.headlineSmall),
      const SizedBox(height:8),
      Text('Understand your health and explore wellness topics with AIHC.',textAlign:TextAlign.center,style:t.textTheme.bodyMedium?.copyWith(color:c.onSurfaceVariant)),
      const SizedBox(height:20),
      LayoutBuilder(builder:(context,limits){
        final columns=limits.maxWidth<270||MediaQuery.textScalerOf(context).scale(14)>18?1:2;
        final width=(limits.maxWidth-(columns-1)*10)/columns;
        return Wrap(spacing:10,runSpacing:10,children:[
          for(final item in shortcuts)
            SizedBox(width:width,child:OutlinedButton(
              onPressed:locked?null:()=>chooseTopic(item.mode,suggestion:item.suggestion),
              style:OutlinedButton.styleFrom(padding:const EdgeInsets.all(13)),
              child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
                Icon(item.icon,color:c.primary,size:26),const SizedBox(height:8),
                Text(item.label,style:t.textTheme.titleSmall),
              ]))),
        ]);
      }),
    ]);
  }

  Widget bubble(BuildContext context,String label,String content,{required bool user}){
    final t=Theme.of(context),c=t.colorScheme;
    return Padding(padding:const EdgeInsets.only(bottom:12),child:Align(
      alignment:user?Alignment.centerRight:Alignment.centerLeft,
      child:ConstrainedBox(constraints:const BoxConstraints(maxWidth:620),
        child:DecoratedBox(decoration:BoxDecoration(color:user?c.primaryContainer:c.surface,
          borderRadius:BorderRadius.circular(18),border:Border.all(color:c.outlineVariant)),
          child:Padding(padding:const EdgeInsets.all(14),child:Column(
            crossAxisAlignment:CrossAxisAlignment.start,mainAxisSize:MainAxisSize.min,children:[
              Row(mainAxisSize:MainAxisSize.min,children:[
                Icon(user?Icons.person_outline:Icons.auto_awesome,size:18,color:c.primary),
                const SizedBox(width:8),Flexible(child:Text(label,style:t.textTheme.labelLarge)),
              ]),
              const SizedBox(height:8),
              if(user)Text(content,style:t.textTheme.bodyMedium)
              else SelectableText(content,style:t.textTheme.bodyMedium),
            ]))))));
  }

  Widget settings(BuildContext context){
    Widget languageField()=>DropdownButtonFormField<String>(isDense: false, itemHeight: null, 
      isExpanded:true,initialValue:language,decoration:const InputDecoration(labelText:'AI reply language'),
      items:languages.entries.map((e)=>DropdownMenuItem(value:e.key,child:Text(e.value))).toList(),
      onChanged:locked?null:(v){if(v!=null)setState((){language=v;error='';});});
    Widget topicField()=>DropdownButtonFormField<String>(isDense: false, 
      key:ValueKey(mode),isExpanded:true,itemHeight:null,initialValue:mode,
      decoration:const InputDecoration(labelText:'Education topic'),
      items:modes.entries.map((e)=>DropdownMenuItem(value:e.key,child:Text(e.value))).toList(),
      onChanged:locked?null:(v){if(v!=null)chooseTopic(v);});
    return Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
      LayoutBuilder(builder:(context,limits)=>limits.maxWidth>=560&&MediaQuery.textScalerOf(context).scale(14)<=18
        ?Row(children:[Expanded(child:languageField()),const SizedBox(width:10),Expanded(flex:2,child:topicField())])
        :Column(children:[languageField(),const SizedBox(height:10),topicField()])),
      if(mode=='report_terms')const Padding(padding:EdgeInsets.only(top:10),child:Text('Type a medical term or a non-identifying question about a measurement. Do not paste a full medical report or patient details.')),
      if(mode=='symptoms')const Padding(padding:EdgeInsets.only(top:10),child:Text('Not a diagnostic or triage service. If symptoms are severe or urgent, seek medical care immediately.')),
    ]);
  }

  List<Widget> history(BuildContext context)=>[
    if(messages.isEmpty&&pendingQuestion==null)welcome(context),
    const SizedBox(height:14),
    const CareNotice(title:'Health information only',message:'General education only. AI may make mistakes. For urgent symptoms or blood needs contact emergency services or your treating hospital. Do not rely on this chat for diagnosis or treatment.'),
    const SizedBox(height:14),
    settings(context),
    const SizedBox(height:14),
    for(final message in messages)...[
      bubble(context,'You',message.question,user:true),
      bubble(context,'AI Health Assistant',message.answer,user:false),
    ],
    if(pendingQuestion!=null)...[
      bubble(context,'You',pendingQuestion!,user:true),
      Padding(padding:const EdgeInsets.all(10),child:Semantics(liveRegion:true,child:const Text('Waiting for AI response…'))),
      const LinearProgressIndicator(),
    ],
    if(messages.isNotEmpty)Align(alignment:Alignment.centerRight,child:TextButton(
      onPressed:locked?null:()=>setState((){messages.clear();error='';}),
      child:const Text('Clear conversation'))),
    const SizedBox(height:12),
  ];

  Widget composer(BuildContext context){
    final t=Theme.of(context),c=t.colorScheme;
    return Material(color:c.surface,
      shape:RoundedRectangleBorder(borderRadius:BorderRadius.circular(18),side:BorderSide(color:c.outlineVariant)),
      clipBehavior:Clip.antiAlias,
      child:Padding(padding:const EdgeInsets.all(10),child:Column(mainAxisSize:MainAxisSize.min,
        crossAxisAlignment:CrossAxisAlignment.stretch,children:[
          Row(crossAxisAlignment:CrossAxisAlignment.start,children:[
            Expanded(child:TextField(key:const ValueKey('ai-question'),controller:question,focusNode:focus,
              enabled:!locked,maxLength:1500,minLines:1,maxLines:3,
              keyboardType:TextInputType.multiline,textInputAction:TextInputAction.newline,
              scrollPadding:const EdgeInsets.all(12),
              onChanged:(_)=>setState(()=>error=''),
              decoration:const InputDecoration(hintText:'Ask a general health question...',contentPadding:EdgeInsets.all(12)))),
            const SizedBox(width:8),
            IconButton.filled(key:const ValueKey('ai-send'),tooltip:'Send question',
              onPressed:canSend?send:null,icon:const Icon(Icons.arrow_upward),
              style:IconButton.styleFrom(backgroundColor:c.primary,foregroundColor:c.onPrimary,
                minimumSize:const Size(48,48))),
          ]),
          if(error.isNotEmpty)Semantics(liveRegion:true,child:Text(error,style:t.textTheme.bodySmall?.copyWith(color:c.error)))
          else if(!busy)Text('Review privacy consent before sending.',style:t.textTheme.bodySmall?.copyWith(color:c.onSurfaceVariant)),
        ])));
  }

  @override Widget build(BuildContext context){
    final base=authTheme(Theme.of(context));
    final c=base.brightness==Brightness.dark?base.colorScheme.copyWith(
      surface:const Color(0xff1b2430),surfaceContainerLowest:const Color(0xff10151d),
      outlineVariant:const Color(0xff303b49),primaryContainer:const Color(0xff382334)):base.colorScheme;
    final theme=base.copyWith(colorScheme:c,inputDecorationTheme:base.inputDecorationTheme.copyWith(fillColor:c.surface));
    return Theme(data:theme,child:ColoredBox(color:c.surfaceContainerLowest,
      child:LayoutBuilder(builder:(context,limits){
        // Keep the input in the SAME widget tree when Android resizes the view.
        // Moving it between a ListView and Column loses the active IME session.
        final keyboard=MediaQuery.viewInsetsOf(context).bottom>0;
        final height=limits.maxHeight;
        final composerLimit=height.isFinite
          ? (keyboard||height<240?height:height*.65)
          : 300.0;
        return Column(children:[
          Expanded(child:ListView(controller:conversation,padding:const EdgeInsets.all(16),
            keyboardDismissBehavior:ScrollViewKeyboardDismissBehavior.onDrag,children:history(context))),
          ConstrainedBox(constraints:BoxConstraints(maxHeight:composerLimit),
            child:SingleChildScrollView(
              padding:const EdgeInsets.fromLTRB(16,0,16,10),
              child:composer(context))),
        ]);
      })));
  }
}
