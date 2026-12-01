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
}
