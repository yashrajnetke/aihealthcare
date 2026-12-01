import 'package:aihealthcare/auth_gate.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('Changing accounts removes the previous account detail route', (tester) async {
    Widget session(String uid) => MaterialApp(
      home: SignedInNavigation(
        key: ValueKey(uid),
        child: Builder(
          builder: (context) => Scaffold(
            body: TextButton(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => Scaffold(body: Text('Details for $uid')),
                ),
              ),
              child: Text('Account $uid'),
            ),
          ),
        ),
      ),
    );

    await tester.pumpWidget(session('first'));
    await tester.tap(find.text('Account first'));
    await tester.pumpAndSettle();
    expect(find.text('Details for first'), findsOneWidget);

    await tester.pumpWidget(session('second'));
    await tester.pumpAndSettle();
    expect(find.text('Details for first', skipOffstage: false), findsNothing);
    expect(find.text('Account second'), findsOneWidget);
  });
}
