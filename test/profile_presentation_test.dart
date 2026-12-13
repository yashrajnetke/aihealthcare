import 'package:aihealthcare/profile.dart';
import 'package:aihealthcare/auth_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
void main(){
  test('Profile initials are derived only from the supplied name',(){
    expect(profileInitials(' Example Name '),'EN');
    expect(profileInitials(''),'?');
    expect(profileInitials('Example'),'E');
  });
  for(final brightness in Brightness.values){
    testWidgets('Profile summary fits large text in ${brightness.name}',(t)async{
      await t.binding.setSurfaceSize(const Size(320,640));
      addTearDown(()=>t.binding.setSurfaceSize(null));
      await t.pumpWidget(MaterialApp(theme:authTheme(ThemeData(brightness:brightness)),
        builder:(context,child)=>MediaQuery(data:MediaQuery.of(context).copyWith(textScaler:TextScaler.linear(2)),child:child!),
        home:const Scaffold(body:SingleChildScrollView(child:Column(children:[
          ProfileSummary(name:'Example patient with a long name',city:'Pune',bloodGroup:'O+'),
          ProfileReadOnly(icon:Icons.email_outlined,label:'Account email',value:'synthetic@example.test'),
        ])))));
      await t.pumpAndSettle();
      expect(find.text('Blood group: O+ (self-reported)'),findsOneWidget);
      expect(t.takeException(),isNull);
    });
  }
}
