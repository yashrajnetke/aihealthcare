import 'dart:async';
import 'package:aihealthcare/health_chat.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Widget chatApp(HealthQuestionCall request,{double scale=1,Brightness brightness=Brightness.light}) =>
  MaterialApp(theme:ThemeData(brightness:brightness),builder:(context,child)=>MediaQuery(
    data:MediaQuery.of(context).copyWith(disableAnimations:true,textScaler:TextScaler.linear(scale)),child:child!),
    home:Scaffold(body:HealthChat(request:request)));

final question=find.byKey(const ValueKey('ai-question'));
final send=find.byKey(const ValueKey('ai-send'));
final confirm=find.byKey(const ValueKey('ai-confirm-send'));

void main(){
  testWidgets('Keyboard resizing preserves the same editable field and typing focus',(t)async{
    await t.binding.setSurfaceSize(const Size(400,800));
    addTearDown(()=>t.binding.setSurfaceSize(null));
    await t.pumpWidget(chatApp((_)async=>null));
    await t.tap(question);
    await t.showKeyboard(question);
    await t.enterText(question,'What is');
    await t.pump();
    final editable=find.descendant(of:question,matching:find.byType(EditableText));
    final state=t.state<EditableTextState>(editable);
    expect(state.widget.focusNode.hasFocus,isTrue);
    t.view.viewInsets=FakeViewPadding(bottom:250*t.view.devicePixelRatio);
    addTearDown(t.view.resetViewInsets);
    await t.pumpAndSettle();
    expect(t.state<EditableTextState>(editable),same(state));
    expect(state.widget.focusNode.hasFocus,isTrue);
    t.testTextInput.enterText('What is wellness?');
    await t.pumpAndSettle();
    expect(t.widget<TextField>(question).controller!.text,'What is wellness?');
    expect(t.widget<IconButton>(send).onPressed,isNotNull);
    expect(question.hitTestable(),findsOneWidget);
    expect(t.takeException(),isNull);
  });

  testWidgets('Typing never sends data; each request requires explicit consent',(t)async{
    await t.binding.setSurfaceSize(const Size(400,800));
    addTearDown(()=>t.binding.setSurfaceSize(null));
    final requests=<Map<String,dynamic>>[];
    await t.pumpWidget(chatApp((payload)async{
      requests.add(payload);return {'answer':'Example education response.'};
    }));
    await t.enterText(question,'What is wellness?');
    await t.pumpAndSettle();
    expect(requests,isEmpty);
    await t.tap(send);await t.pumpAndSettle();
    expect(confirm,findsOneWidget);
    expect(requests,isEmpty);
    await t.tap(find.text('Cancel'));await t.pumpAndSettle();
    expect(t.widget<TextField>(question).controller!.text,'What is wellness?');
    await t.enterText(question,'What is preventive health?');await t.pumpAndSettle();
    await t.tap(send);await t.pumpAndSettle();
    await t.tap(confirm);await t.pumpAndSettle();
    expect(requests.single['question'],'What is preventive health?');
    expect(requests.single['consent'],isTrue);
    expect(requests.single.containsKey('previous'),isFalse);
    expect(find.text('Example education response.'),findsOneWidget);
    expect(t.widget<IconButton>(send).onPressed,isNull);
    await t.enterText(question,'How can I stay active?');await t.pumpAndSettle();
    await t.tap(send);await t.pumpAndSettle();
    expect(requests.length,1);
    await t.tap(confirm);await t.pumpAndSettle();
    expect(requests.length,2);
    expect(requests.last.containsKey('previous'),isFalse);
    expect(t.takeException(),isNull);
  });

  testWidgets('Failed requests preserve draft and retry requires fresh consent',(t)async{
    await t.binding.setSurfaceSize(const Size(400,800));
    addTearDown(()=>t.binding.setSurfaceSize(null));
    var calls=0;
    final pending=Completer<Object?>();
    await t.pumpWidget(chatApp((_) {calls++;return calls==1?pending.future:Future.value({'answer':'Retry response.'});}));
    await t.enterText(question,'What is wellness?');await t.pumpAndSettle();
    await t.tap(send);await t.pumpAndSettle();
    await t.tap(confirm);await t.pump();
    await t.pump(const Duration(milliseconds:300));
    expect(calls,1);
    expect(t.widget<IconButton>(send).onPressed,isNull);
    pending.completeError(StateError('offline'));
    await t.pumpAndSettle();
    expect(t.widget<TextField>(question).controller!.text,'What is wellness?');
    expect(t.widget<TextField>(question).enabled,isTrue);
    expect(find.text('AI service unavailable. No answer was received.'),findsOneWidget);
    await t.tap(send);await t.pumpAndSettle();
    expect(calls,1);
    await t.tap(confirm);await t.pumpAndSettle();
    expect(calls,2);
    expect(find.text('Retry response.'),findsOneWidget);
    expect(t.takeException(),isNull);
  });

  for(final brightness in Brightness.values){
    testWidgets('Chat composer fits 320dp with enlarged text in ${brightness.name}',(t)async{
      await t.binding.setSurfaceSize(const Size(320,640));
      addTearDown(()=>t.binding.setSurfaceSize(null));
      await t.pumpWidget(chatApp((_)async=>null,scale:2,brightness:brightness));
      await t.pumpAndSettle();
      await t.ensureVisible(question);await t.pumpAndSettle();
      expect(question.hitTestable(),findsOneWidget);
      await t.enterText(question,'General health question');await t.pumpAndSettle();
      expect(t.widget<TextField>(question).controller!.text,'General health question');
      expect(t.takeException(),isNull);
    });
  }
}
