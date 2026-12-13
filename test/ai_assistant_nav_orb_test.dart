import 'package:aihealthcare/ai_assistant_nav_orb.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('Center AI orb keeps the five destinations and original tap action',(t) async {
    var selected=0;
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await t.pumpWidget(MaterialApp(
      home:StatefulBuilder(builder:(context,update)=>Scaffold(
        bottomNavigationBar:NavigationBar(height:68,selectedIndex:selected,
          onDestinationSelected:(index)=>update(()=>selected=index),
          destinations:const [
            NavigationDestination(icon:Icon(Icons.home_outlined),label:'Home'),
            NavigationDestination(icon:Icon(Icons.explore_outlined),label:'Explore'),
            NavigationDestination(icon:AiAssistantNavOrb(),label:'AI Assistant'),
            NavigationDestination(icon:Icon(Icons.assignment_outlined),label:'Activity'),
            NavigationDestination(icon:Icon(Icons.person_outline),label:'Profile'),
          ])))));
    await t.pump(const Duration(milliseconds:600));
    expect(find.byType(AiAssistantNavOrb),findsOneWidget);
    expect(find.byType(NavigationDestination),findsNWidgets(5));
    await t.tap(find.text('AI Assistant'));
    await t.pump(const Duration(milliseconds:300));
    expect(selected,2);
    await t.tap(find.text('Profile'));
    await t.pump(const Duration(milliseconds:300));
    expect(selected,4);
    expect(t.takeException(),isNull);
    await t.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('Orb animation repeats and stops for reduced motion or inactive app',(t) async {
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    Widget view(bool reduce)=>MaterialApp(
      home:MediaQuery(data:MediaQueryData(disableAnimations:reduce),
        child:const Scaffold(body:Center(child:AiAssistantNavOrb()))));
    await t.pumpWidget(view(false));
    await t.pump(const Duration(milliseconds:400));
    expect(t.binding.transientCallbackCount,greaterThan(0));
    await t.pump(const Duration(milliseconds:2400));
    await t.pump(const Duration(milliseconds:300));
    expect(t.binding.transientCallbackCount,greaterThan(0));
    await t.pumpWidget(view(true));
    await t.pumpAndSettle();
    expect(t.binding.transientCallbackCount,0);
    await t.pumpWidget(view(false));
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    await t.pump();
    expect(t.binding.transientCallbackCount,0);
    await t.pumpWidget(const SizedBox.shrink());
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
  });
}
