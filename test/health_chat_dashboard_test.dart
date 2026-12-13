import 'package:aihealthcare/health_chat.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main(){
  testWidgets('Chat requires fresh consent and sends only approved question',(t)async{
    await t.binding.setSurfaceSize(const Size(400,800));
    addTearDown(()=>t.binding.setSurfaceSize(null));
    final requests=<Map<String,dynamic>>[];
    await t.pumpWidget(MaterialApp(home:MediaQuery(data:const MediaQueryData(size:Size(400,800),disableAnimations:true),
      child:Scaffold(body:HealthChat(request:(payload)async{
        requests.add(payload);return {'answer':'Example education response.'};
      })))));
    final question=find.byKey(const ValueKey('ai-question'));
    final consent=find.byKey(const ValueKey('ai-consent'));
    final send=find.byKey(const ValueKey('ai-send'));
    await t.ensureVisible(question);await t.enterText(question,'What is wellness?');
    await t.pumpAndSettle();
    expect(t.widget<IconButton>(send).onPressed,isNull);
    await t.ensureVisible(consent);await t.tap(consent);await t.pumpAndSettle();
    await t.enterText(question,'What is preventive health?');await t.pumpAndSettle();
    expect(t.widget<IconButton>(send).onPressed,isNull);
    await t.ensureVisible(consent);await t.tap(consent);await t.pumpAndSettle();
    await t.ensureVisible(send);await t.tap(send);await t.pumpAndSettle();
    expect(requests.single['question'],'What is preventive health?');
    expect(requests.single['consent'],isTrue);
    expect(requests.single.containsKey('previous'),isFalse);
    expect(find.text('Example education response.'),findsOneWidget);
    expect(t.widget<IconButton>(send).onPressed,isNull);
    await t.pumpWidget(const SizedBox.shrink());
  });
  for(final brightness in Brightness.values){
    testWidgets('Chat fits small screens and enlarged text in ${brightness.name}',(t)async{
      await t.binding.setSurfaceSize(const Size(320,640));
      addTearDown(()=>t.binding.setSurfaceSize(null));
      await t.pumpWidget(MaterialApp(theme:ThemeData(brightness:brightness),builder:(context,child)=>MediaQuery(
        data:MediaQuery.of(context).copyWith(disableAnimations:true,textScaler:TextScaler.linear(2)),child:child!),
        home:Scaffold(body:HealthChat(request:(_)async=>null))));
      await t.pumpAndSettle();
      final field=find.byKey(const ValueKey('ai-question'));
      await t.scrollUntilVisible(field,180,scrollable:find.byType(Scrollable).first);await t.pumpAndSettle();
      expect(field.hitTestable(),findsOneWidget);
      expect(t.takeException(),isNull);
    });
  }
}
