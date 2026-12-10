import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import 'staff_queue_access.dart';

/// Separate opt-in pilot. Firestore rules, not this UI, authorize every operation.
class SparkBankReview extends StatefulWidget {
  const SparkBankReview({super.key, required this.staff});
  final bool staff;
  @override
  State<SparkBankReview> createState() => _SparkBankReviewState();
}

class _SparkBankReviewState extends State<SparkBankReview> with WidgetsBindingObserver {
  final bankInput=TextEditingController();
  final unitsInput=TextEditingController(text:'1');
  late final String? owner=FirebaseAuth.instance.currentUser?.uid;
  bool get authorized=>owner!=null&&FirebaseAuth.instance.currentUser?.uid==owner;
  String? bank;
  String name='',group='O+',component='redCells',message='';
  bool consent=false,busy=false;
  static const queuePageSize = 25;
  static const openStates = ['requested', 'acknowledged'];
  static const historyStates = ['declined', 'closed', 'canceled'];
  bool showHistory = false;
  int queueRevision = 0;
  final queueCursors = <DocumentSnapshot<Map<String,dynamic>>>[];
  Stream<QuerySnapshot<Map<String,dynamic>>>? queue;
  Stream<DocumentSnapshot<Map<String,dynamic>>>? personal;
  static const groups=['A+','A-','B+','B-','AB+','AB-','O+','O-'];
  static const components={'redCells':'Red cells','platelets':'Platelets','plasma':'Plasma','wholeBlood':'Whole blood'};
  CollectionReference<Map<String,dynamic>> reviews(String code)=>FirebaseFirestore.instance
    .collection('sparkBankDirectoryV1').doc(code).collection('reviews');

  final staffAccess = StaffQueueAccess();
  StreamSubscription<User?>? _accountListener;
  bool _foreground = true;

  @override
  void initState() {
    super.initState();
    if (!widget.staff) return;
    WidgetsBinding.instance.addObserver(this);
    final lifecycle = WidgetsBinding.instance.lifecycleState;
    _foreground = lifecycle == null || lifecycle == AppLifecycleState.resumed;
    _accountListener = FirebaseAuth.instance.authStateChanges().listen((user) {
      if (user?.uid != owner) staffAccess.suspend();
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (!widget.staff || !mounted) return;
    final foreground = state == AppLifecycleState.resumed;
    if (foreground == _foreground) return;
    setState(() {
      _foreground = foreground;
      queueRevision++;
    });
    if (!_foreground) {
      staffAccess.suspend();
    } else if (bank != null && authorized) {
      _watchStaffAccess(bank!);
    }
  }

  @override
  void dispose() {
    if (widget.staff) WidgetsBinding.instance.removeObserver(this);
    unawaited(_accountListener?.cancel());
    staffAccess.dispose();
    bankInput.dispose();
    unitsInput.dispose();
    super.dispose();
  }

  Future<void> _verifyStaffAccess(String code) async {
    if (!mounted || !_foreground || !authorized || bank != code) {
      throw StateError('Staff session unavailable');
    }
    final proof = await reviews(code).limit(1).get(const GetOptions(source: Source.server));
    if (!mounted || !_foreground || !authorized || bank != code ||
        proof.metadata.isFromCache || proof.metadata.hasPendingWrites) {
      throw StateError('Staff access not confirmed by the server');
    }
  }

  void _watchStaffAccess(String code) {
    if (_foreground && authorized && bank == code) {
      staffAccess.start(() => _verifyStaffAccess(code));
    }
  }

  // Call with a verified selected bank inside setState. Use one bounded
  // listener; changing the revision drops snapshots from an old page or bank.
  void watchQueue(String code) {
    var query = reviews(code)
        .where('state', whereIn: showHistory ? historyStates : openStates)
        .orderBy(showHistory ? 'updatedAt' : 'createdAt', descending: true);
    // The snapshot cursor includes Firestore's document-ID tie-breaker.
    if (queueCursors.isNotEmpty) {
      query = query.startAfterDocument(queueCursors.last);
    }
    queueRevision++;
    queue = query.limit(queuePageSize + 1)
        .snapshots(includeMetadataChanges: true);
  }

  void switchQueue(String code, {required bool history}) {
    if (busy || !authorized || bank != code) return;
    setState(() {
      showHistory = history;
      queueCursors.clear();
      watchQueue(code);
    });
  }

  void nextQueuePage(String code, DocumentSnapshot<Map<String,dynamic>> cursor) {
    if (busy || !authorized || bank != code) return;
    setState(() {
      queueCursors.add(cursor);
      watchQueue(code);
    });
  }

  void previousQueuePage(String code) {
    if (busy || !authorized || bank != code || queueCursors.isEmpty) return;
    setState(() {
      queueCursors.removeLast();
      watchQueue(code);
    });
  }

  Future<void> connect()async{
    if(busy||!authorized)return;
    final code=bankInput.text.trim();
    if(!RegExp(r'^[A-Za-z0-9_-]{1,128}$').hasMatch(code)){
      setState(()=>message='Enter the bank code provided by your facility.');return;
    }
    if(widget.staff) staffAccess.suspend();
    setState((){busy=true;message='';bank=null;queue=null;personal=null;consent=false;});
    try{
      final result=await FirebaseFirestore.instance.collection('sparkBankDirectoryV1').doc(code)
        .get(const GetOptions(source:Source.server)).timeout(const Duration(seconds:15));
      final label=result.data()?['name'];
      if(!authorized||!result.exists||label is! String||label.trim().isEmpty||label.length>150)
        throw StateError('Bank unavailable');
      if(mounted)setState((){
        bank=code;name=label;
        if(widget.staff){
          showHistory = false;
          queueCursors.clear();
          watchQueue(code);
        }else{
          personal=reviews(code).doc(owner!).snapshots(includeMetadataChanges:true);
        }
      });
      if (mounted && widget.staff) _watchStaffAccess(code);
    }catch(_){if(mounted)setState(()=>message='Bank verification failed. Confirm the code and your account.');}
    finally{if(mounted)setState(()=>busy=false);}
  }

  Future<bool> confirm(String action)async=>await showDialog<bool>(context:context,useRootNavigator:false,
    builder:(ctx)=>AlertDialog(title:Text(action),content:const Text('Confirm this review action. It does not reserve, allocate or dispense blood. Contact the treating hospital directly for urgent needs.'),
      actions:[TextButton(onPressed:()=>Navigator.pop(ctx,false),child:const Text('Back')),
        FilledButton(onPressed:()=>Navigator.pop(ctx,true),child:const Text('Confirm'))]))==true;

  Future<void> send()async{
    final code=bank,n=int.tryParse(unitsInput.text),uid=owner;
    if(busy||widget.staff||code==null||uid==null||!authorized||!consent||n==null||n<1||n>20)return;
    if(!await confirm('Send blood bank review request?')||!mounted||!authorized||bank!=code||busy||!consent)return;
    setState((){busy=true;message='';});
    try{
      final ref=reviews(code).doc(uid);
      await FirebaseFirestore.instance.runTransaction<void>((tx)async{
        final existing=await tx.get(ref);
        if(!authorized||existing.exists)throw StateError('Existing request or changed session');
        tx.set(ref,{'bloodGroup':group,'component':component,'units':n,'consent':true,
          'state':'requested','createdAt':FieldValue.serverTimestamp(),'updatedAt':FieldValue.serverTimestamp()});
      }).timeout(const Duration(seconds:20));
      if(mounted&&authorized)setState((){consent=false;message='Review request recorded. This is not a blood reservation.';});
    }catch(_){if(mounted)setState(()=>message='Request not confirmed. Check the server status before retrying.');}
    finally{if(mounted)setState(()=>busy=false);}
  }

  Future<void> change(DocumentSnapshot<Map<String,dynamic>> row,String state)async{
    final code = bank;
    bool stillAllowed() => authorized && bank == code && code != null &&
        (!widget.staff || (_foreground && staffAccess.allowed));
    if (busy || !stillAllowed() || !await confirm('Mark request '+state+'?') ||
        !mounted || busy || !stillAllowed()) return;
    setState((){busy=true;message='';});
    try{
      // Transactions require a live server round trip. Do not queue review
      // actions offline or silently apply them to a row whose state changed.
      await FirebaseFirestore.instance.runTransaction<void>((transaction) async {
        final current = await transaction.get(row.reference);
        if (!mounted || !stillAllowed() ||
            current.data()?['state'] != row.data()?['state']) {
          throw StateError('Review or staff session changed');
        }
        transaction.update(row.reference, {'state':state,'updatedAt':FieldValue.serverTimestamp()});
      }, timeout: const Duration(seconds: 20), maxAttempts: 3);
      if(mounted&&stillAllowed())setState(()=>message='Review status updated.');
    }catch(_){if(mounted)setState(()=>message='Update not confirmed. Check the live status and staff access.');}
    finally{if(mounted)setState(()=>busy=false);}
  }

  Widget record(DocumentSnapshot<Map<String,dynamic>> row){
    final d=row.data()!,state=d['state'];
    return Card(child:Padding(padding:const EdgeInsets.all(12),child:Column(crossAxisAlignment:CrossAxisAlignment.start,children:[
      Text('Review status: '+state.toString()),
      Text('${d['bloodGroup']} · ${d['component']} · ${d['units']} requested units'),
      if(widget.staff&&state=='requested')...[
        FilledButton(onPressed:busy?null:()=>change(row,'acknowledged'),child:const Text('Acknowledge review')),
        OutlinedButton(onPressed:busy?null:()=>change(row,'declined'),child:const Text('Decline request'))],
      if(widget.staff&&state=='acknowledged')OutlinedButton(onPressed:busy?null:()=>change(row,'closed'),child:const Text('Close review')),
      if(!widget.staff&&['requested','acknowledged'].contains(state))OutlinedButton(onPressed:busy?null:()=>change(row,'canceled'),child:const Text('Cancel request')),
    ])));
  }

  Widget staffQueue(String code) =>
      StreamBuilder<QuerySnapshot<Map<String,dynamic>>>(
    key: ValueKey(queueRevision),
    stream: _foreground ? queue : null,
    builder: (context, snapshot) => ListenableBuilder(
      listenable: staffAccess,
      builder: (context, child) {
        if (staffAccess.allowed && _foreground) {
          return staffQueueContents(code, snapshot);
        }
        if (staffAccess.state == StaffQueueAccessState.denied) {
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Staff access could not be confirmed. No requests are shown.'),
              OutlinedButton(
                onPressed: busy ? null : () {
                  switchQueue(code, history: showHistory);
                  _watchStaffAccess(code);
                },
                child: const Text('Check staff access'),
              ),
            ],
          );
        }
        return const Text('Checking current staff access.');
      },
    ),
  );

  Widget staffQueueContents(
    String code,
    AsyncSnapshot<QuerySnapshot<Map<String,dynamic>>> snapshot,
  ) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Wrap(
        spacing: 8,
        children: [
          ChoiceChip(
            label: const Text('Action needed'),
            selected: !showHistory,
            onSelected: busy ? null : (_) => switchQueue(code, history: false),
          ),
          ChoiceChip(
            label: const Text('History'),
            selected: showHistory,
            onSelected: busy ? null : (_) => switchQueue(code, history: true),
          ),
        ],
      ),
      Builder(
        builder: (context) {
          if (snapshot.hasError) {
            return const Text('Queue unavailable. Check your staff access or ask your facility administrator.');
          }
          final result = snapshot.data;
          if (result == null || result.metadata.isFromCache ||
              result.metadata.hasPendingWrites) {
            return const Text('Waiting for verified server queue.');
          }
          final rows = result.docs.take(queuePageSize).toList();
          final hasMore = result.docs.length > queuePageSize;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('Page ${queueCursors.length + 1}'),
              if (rows.isEmpty)
                Text(showHistory ? 'No review history on this page.'
                    : 'No actionable requests on this page.'),
              for (final row in rows)
                KeyedSubtree(key: ValueKey(row.id), child: record(row)),
              if (queueCursors.isNotEmpty || hasMore)
                Wrap(
                  spacing: 8,
                  children: [
                    if (queueCursors.isNotEmpty) ...[
                      OutlinedButton(
                        onPressed: busy ? null : () => switchQueue(code, history: showHistory),
                        child: const Text('Latest'),
                      ),
                      OutlinedButton(
                        onPressed: busy ? null : () => previousQueuePage(code),
                        child: const Text('Previous'),
                      ),
                    ],
                    if (hasMore)
                      OutlinedButton(
                        onPressed: busy ? null : () => nextQueuePage(code, rows.last),
                        child: const Text('Next'),
                      ),
                  ],
                ),
            ],
          );
        },
      ),
    ],
  );

  Widget form()=>Column(crossAxisAlignment:CrossAxisAlignment.stretch,children:[
    DropdownButtonFormField<String>(initialValue:group,decoration:const InputDecoration(labelText:'Blood group'),
      items:groups.map((g)=>DropdownMenuItem(value:g,child:Text(g))).toList(),
      onChanged:busy?null:(v)=>setState((){group=v!;consent=false;})),
    DropdownButtonFormField<String>(initialValue:component,decoration:const InputDecoration(labelText:'Component'),
      items:components.entries.map((e)=>DropdownMenuItem(value:e.key,child:Text(e.value))).toList(),
      onChanged:busy?null:(v)=>setState((){component=v!;consent=false;})),
    TextField(controller:unitsInput,enabled:!busy,keyboardType:TextInputType.number,decoration:const InputDecoration(labelText:'Requested units (1–20)'),onChanged:(_)=>setState(()=>consent=false)),
    CheckboxListTile(value:consent,onChanged:busy?null:(v)=>setState(()=>consent=v==true),
      title:const Text('I agree to share these request details with the selected verified bank.')),
    FilledButton(onPressed:busy||!consent?null:send,child:const Text('Send review request')),
  ]);

  @override
  Widget build(BuildContext context)=>Scaffold(appBar:AppBar(title:const Text('Spark bank review')),
    body:StreamBuilder<User?>(stream:FirebaseAuth.instance.authStateChanges(),builder:(context,auth){
      if(!authorized||auth.data?.uid!=owner)return const Center(child:Text('Verified account required.'));
      return ListView(padding:const EdgeInsets.all(16),children:[
        const Text('Opt-in pilot. One review record per patient per bank. No emergency dispatch, stock guarantee, reservation or push alerts. Contact your treating hospital directly for urgent needs.'),
        if(widget.staff)const Text('Only assigned staff with a current approved authenticator session may read or update this queue.'),
        TextField(controller:bankInput,enabled:!busy,decoration:const InputDecoration(labelText:'Verified facility code'),onChanged:(_){
          if(widget.staff) staffAccess.suspend();
          setState((){bank=null;queue=null;personal=null;consent=false;});
        }),
        OutlinedButton(onPressed:busy?null:connect,child:const Text('Open verified bank')),
        if(busy)const LinearProgressIndicator(),
        if(message.isNotEmpty)Semantics(liveRegion:true,child:Text(message)),
        if(bank!=null)Text(name,style:Theme.of(context).textTheme.titleLarge),
        if(widget.staff&&queue!=null&&bank!=null)staffQueue(bank!),
        if(!widget.staff&&personal!=null)StreamBuilder<DocumentSnapshot<Map<String,dynamic>>>(key:ValueKey(bank),stream:personal,builder:(context,s){
          if(s.hasError)return const Text('Review unavailable. Check your verified account.');
          if(!s.hasData||s.data!.metadata.isFromCache||s.data!.metadata.hasPendingWrites)return const Text('Waiting for verified server status.');
          return s.data!.exists?record(s.data!):form();
        }),
      ]);
    }));
}
