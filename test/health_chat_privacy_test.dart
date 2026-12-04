import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:aihealthcare/health_chat.dart';

void main() {
  Future<void> openChat(WidgetTester tester) async {
    await tester.pumpWidget(const MaterialApp(
      home: Scaffold(body: SingleChildScrollView(child: HealthChat())),
    ));
    await tester.pumpAndSettle();
  }

  Finder getClearButton() => find.widgetWithText(
    TextButton, 'Clear local conversation and draft',
  );
  Finder getSendButton() => find.widgetWithText(FilledButton, 'Send question');

  Future<void> tapVisible(WidgetTester tester, Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.tap(finder);
    await tester.pumpAndSettle();
  }

  testWidgets('clear removes unsent text and revokes consent without a request',
      (tester) async {
    await openChat(tester);
    await tester.enterText(find.byType(TextField), 'Synthetic private draft');
    await tapVisible(tester, find.byType(CheckboxListTile));
    expect(tester.widget<CheckboxListTile>(find.byType(CheckboxListTile)).value, isTrue);
    expect(tester.widget<FilledButton>(getSendButton()).onPressed, isNotNull);

    await tapVisible(tester, getClearButton());
    expect(tester.widget<TextField>(find.byType(TextField)).controller!.text, isEmpty);
    expect(tester.widget<CheckboxListTile>(find.byType(CheckboxListTile)).value, isFalse);
    expect(tester.widget<FilledButton>(getSendButton()).onPressed, isNull);
    expect(find.text('Clears this screen only, not information already sent to the AI service.'), findsOneWidget);
  });

  testWidgets('clear also removes a local validation error', (tester) async {
    await openChat(tester);
    await tester.enterText(find.byType(TextField), 'ab');
    await tapVisible(tester, find.byType(CheckboxListTile));
    await tapVisible(tester, getSendButton());
    expect(find.text('Enter a question between 3 and 1500 characters.'), findsOneWidget);

    await tapVisible(tester, getClearButton());
    expect(find.text('Enter a question between 3 and 1500 characters.'), findsNothing);
    expect(tester.widget<TextField>(find.byType(TextField)).controller!.text, isEmpty);
    expect(tester.widget<CheckboxListTile>(find.byType(CheckboxListTile)).value, isFalse);
    expect(tester.widget<FilledButton>(getSendButton()).onPressed, isNull);
  });
}
