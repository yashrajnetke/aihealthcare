import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:aihealthcare/app_preferences.dart';

class MemoryStore implements ThemePreferenceStore {
  String? saved;
  bool fail = false;
  @override
  Future<String?> read() async => saved;
  @override
  Future<void> write(String value) async {
    if (fail) throw StateError('write failed');
    saved = value;
  }
}

void main() {
  test('appearance is restored and saved', () async {
    final store = MemoryStore()..saved = 'dark';
    final controller = AppThemeController(store);
    await controller.restore();
    expect(controller.mode, ThemeMode.dark);
    await controller.select(ThemeMode.light);
    expect(store.saved, 'light');
    expect(controller.mode, ThemeMode.light);
    controller.dispose();
  });
  test('failed write preserves previous selected theme', () async {
    final store = MemoryStore()..fail = true;
    final controller = AppThemeController(store);
    await controller.select(ThemeMode.dark);
    expect(controller.mode, ThemeMode.system);
    expect(controller.error, isNotEmpty);
    expect(controller.busy, false);
    controller.dispose();
  });
  test('unknown stored values use system theme', () {
    expect(parseThemePreference('invalid'), ThemeMode.system);
    expect(parseThemePreference(null), ThemeMode.system);
  });
  testWidgets('appearance preview and selection update on a narrow large-text screen', (tester) async {
    await tester.binding.setSurfaceSize(const Size(320, 640));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final store = MemoryStore();
    final controller = AppThemeController(store);
    addTearDown(controller.dispose);
    await tester.pumpWidget(ThemeScope(
      controller: controller,
      child: MaterialApp(
        theme: ThemeData(useMaterial3: true, brightness: Brightness.dark),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(textScaler: TextScaler.linear(1.6)),
          child: child!,
        ),
        home: const AppearanceSettings(),
      ),
    ));
    expect(find.bySemanticsLabel('Current appearance preview: Follow device'), findsOneWidget);
    final dark = find.widgetWithText(ListTile, 'Dark');
    await tester.scrollUntilVisible(dark, 150);
    await tester.pumpAndSettle();
    await tester.tap(dark);
    await tester.pumpAndSettle();
    expect(store.saved, 'dark');
    expect(tester.widget<ListTile>(dark).selected, isTrue);
    await tester.scrollUntilVisible(
      find.text('Current preview'), -150);
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel('Current appearance preview: Dark'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
