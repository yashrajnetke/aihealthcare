import 'package:flutter/material.dart';
import 'care_screen_components.dart';
import 'dashboard_motion_icon.dart';
import 'package:shared_preferences/shared_preferences.dart';

abstract class ThemePreferenceStore {
  Future<String?> read();
  Future<void> write(String value);
}

class DeviceThemePreferenceStore implements ThemePreferenceStore {
  final SharedPreferencesAsync _preferences = SharedPreferencesAsync();
  static const key = 'aihealthcare_theme_v1';
  @override
  Future<String?> read() => _preferences.getString(key);
  @override
  Future<void> write(String value) => _preferences.setString(key, value);
}

ThemeMode parseThemePreference(String? value) => switch (value) {
  'light' => ThemeMode.light,
  'dark' => ThemeMode.dark,
  _ => ThemeMode.system,
};

class AppThemeController extends ChangeNotifier {
  AppThemeController(this.store);
  final ThemePreferenceStore store;
  ThemeMode mode = ThemeMode.system;
  bool busy = false;
  bool _disposed = false;
  String error = '';

  Future<void> restore() async {
    if (busy || _disposed) return;
    busy = true;
    notifyListeners();
    try {
      final saved = await store.read().timeout(const Duration(seconds: 5));
      if (!_disposed) mode = parseThemePreference(saved);
    } catch (_) {
      if (!_disposed) error = 'Could not load saved appearance. Using system theme.';
    } finally {
      if (!_disposed) { busy = false; notifyListeners(); }
    }
  }

  Future<void> select(ThemeMode next) async {
    if (busy || _disposed || mode == next) return;
    busy = true;
    error = '';
    notifyListeners();
    try {
      await store.write(next.name);
      if (!_disposed) mode = next;
    } catch (_) {
      if (!_disposed) error = 'Could not save appearance. Try again.';
    } finally {
      if (!_disposed) { busy = false; notifyListeners(); }
    }
  }

  @override
  void dispose() { _disposed = true; super.dispose(); }
}

class ThemeScope extends InheritedNotifier<AppThemeController> {
  const ThemeScope({super.key, required AppThemeController controller, required super.child})
      : super(notifier: controller);
  static AppThemeController? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<ThemeScope>()?.notifier;
}

class AppearanceSettings extends StatelessWidget {
  const AppearanceSettings({super.key});
  @override
  Widget build(BuildContext context) {
    final controller = ThemeScope.maybeOf(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Appearance')),
      body: SafeArea(child: ListView(padding: const EdgeInsets.all(20), children: [
        const CareBanner(eyebrow:'ACCOUNT SETTINGS',title:'App theme',description:'Choose a comfortable appearance.',icon:Icons.palette_outlined),
        const SizedBox(height:14),
        const CareNotice(title:'Device preference',message:'Saved on this device only. No account or health information is stored.'),
        const SizedBox(height: 16),
        if (controller == null) const Text('Appearance settings unavailable.')
        else ...[
          for (final choice in ThemeMode.values)
            Card(child: ListTile(
              enabled: !controller.busy,
              selected: controller.mode == choice,
              leading: DashboardMotionIcon(switch (choice) {
                ThemeMode.system => Icons.brightness_auto_outlined,
                ThemeMode.light => Icons.light_mode_outlined,
                ThemeMode.dark => Icons.dark_mode_outlined,
              }),
              title: Text(switch (choice) {
                ThemeMode.system => 'Follow device',
                ThemeMode.light => 'Light',
                ThemeMode.dark => 'Dark',
              }),
              trailing: Icon(controller.mode == choice ? Icons.check_circle : Icons.radio_button_unchecked),
              onTap: controller.busy ? null : () => controller.select(choice),
            )),
          if (controller.busy) const Text('Saving or loading appearance…'),
          if (controller.error.isNotEmpty) Semantics(liveRegion: true, child: Text(controller.error)),
        ],
      ])),
    );
  }
}
