import 'package:aihealthcare/auth_theme.dart';
import 'package:aihealthcare/app_guide.dart';
import 'package:aihealthcare/emergency_assistance.dart';
import 'package:aihealthcare/official_health_services.dart';
import 'package:aihealthcare/care_screen_components.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main(){
  for(final brightness in Brightness.values){
    testWidgets('Secondary care screens support narrow layout and large text in ${brightness.name}',(t)async{
      await t.binding.setSurfaceSize(const Size(320,640));
      addTearDown(()=>t.binding.setSurfaceSize(null));
      for(final screen in <Widget>[const AppGuide(),const EmergencyAssistance(),const OfficialHealthServices()]){
        await t.pumpWidget(MaterialApp(key:ValueKey(screen.runtimeType),theme:authTheme(ThemeData(brightness:brightness)),
          builder:(context,child)=>MediaQuery(data:MediaQuery.of(context).copyWith(textScaler:TextScaler.linear(2)),child:child!),
          home:screen));
        await t.pumpAndSettle();
        expect(find.byType(CareBanner).evaluate().isNotEmpty||find.byType(CareNotice).evaluate().isNotEmpty,isTrue);
        expect(t.takeException(),isNull);
      }
    });
  }
}
