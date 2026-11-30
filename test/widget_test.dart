import 'package:flutter_test/flutter_test.dart';
import 'package:aihealthcare/main.dart';
void main(){testWidgets('Welcome opens home',(t)async{await t.pumpWidget(const HealthApp());await t.tap(find.text('Get started'));await t.pumpAndSettle();expect(find.text('Donate blood, save lives'),findsOneWidget);});}
