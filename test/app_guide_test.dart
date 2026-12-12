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
    await tester.ensureVisible(find.text('रक्तपेढी शोधा'));
    await tester.tap(find.text('रक्तपेढी शोधा'));
    await tester.pumpAndSettle();
    expect(selected, GuideDestination.facilities);
  });

  testWidgets('search finds translated feature and returns its route', (tester) async {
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
    await tester.enterText(find.byType(TextField), 'कुटुंब आरोग्य नियोजन');
    await tester.pumpAndSettle();
    expect(find.text('Family care planner'),findsOneWidget);
    await tester.tap(find.text('Family care planner'));
    await tester.pumpAndSettle();
    expect(selected, GuideDestination.carePlanner);
  });
  testWidgets('unmatched search shows empty state without opening anything', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: AppGuide()));
    await tester.enterText(find.byType(TextField), 'not-a-feature-123');
    await tester.pumpAndSettle();
    expect(find.text('No matching features.'), findsOneWidget);
    expect(find.byType(ListTile), findsNothing);
  });
  testWidgets('clear search restores feature list', (tester) async {
    await tester.pumpWidget(const MaterialApp(home: AppGuide()));
    await tester.enterText(find.byType(TextField), 'not-a-feature-123');
    await tester.pumpAndSettle();
    expect(find.text('No matching features.'), findsOneWidget);
    await tester.tap(find.byTooltip('Clear search'));
    await tester.pumpAndSettle();
    expect(find.text('No matching features.'), findsNothing);
    expect(find.text('13 available options'), findsOneWidget);
    expect(find.text('Find donors'), findsOneWidget);
  });
}
