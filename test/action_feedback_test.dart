import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import '../lib/action_feedback.dart';

void main() {
  testWidgets('shows only nonempty action feedback', (tester) async {
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: Builder(
      builder: (context) => Column(children: [
        TextButton(onPressed: () => showActionFeedback(context, 'Request saved. No alert was sent.'), child: const Text('Save')),
        TextButton(onPressed: () => showActionFeedback(context, ''), child: const Text('Empty')),
      ]),
    ))));
    await tester.tap(find.text('Empty'));
    await tester.pump();
    expect(find.byType(SnackBar), findsNothing);
    await tester.tap(find.text('Save'));
    await tester.pump();
    expect(find.text('Status: Request saved. No alert was sent.'), findsOneWidget);
  });
}
