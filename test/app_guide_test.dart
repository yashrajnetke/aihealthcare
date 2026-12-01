import 'package:aihealthcare/app_guide.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('Marathi guide returns the selected destination', (tester) async {
    GuideDestination? selected;
    await tester.pumpWidget(MaterialApp(home: Builder(builder: (context) =>
      Scaffold(body: TextButton(child: const Text('Guide'), onPressed: () async {
        selected = await Navigator.of(context).push<GuideDestination>(
          MaterialPageRoute(builder: (_) => const AppGuide()),
        );
      })),
    )));
    await tester.tap(find.text('Guide'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('मराठी'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('रक्तपेढी शोधा'));
    await tester.pumpAndSettle();
    expect(selected, GuideDestination.facilities);
  });
}
