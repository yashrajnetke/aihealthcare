import 'package:flutter/material.dart';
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

  String _title(ThemeMode mode) => switch (mode) {
    ThemeMode.system => 'Follow device',
    ThemeMode.light => 'Light',
    ThemeMode.dark => 'Dark',
  };

  String _description(ThemeMode mode) => switch (mode) {
    ThemeMode.system => 'Match your phone’s appearance automatically.',
    ThemeMode.light => 'Bright surfaces and clear, dark text.',
    ThemeMode.dark => 'Dark surfaces and clear, light text.',
  };

  IconData _icon(ThemeMode mode) => switch (mode) {
    ThemeMode.system => Icons.brightness_auto_outlined,
    ThemeMode.light => Icons.light_mode_outlined,
    ThemeMode.dark => Icons.dark_mode_outlined,
  };

  Widget _preview(BuildContext context, ThemeMode mode) {
    final brightness = switch (mode) {
      ThemeMode.system => MediaQuery.platformBrightnessOf(context),
      ThemeMode.light => Brightness.light,
      ThemeMode.dark => Brightness.dark,
    };
    final colors = ColorScheme.fromSeed(
      seedColor: Theme.of(context).colorScheme.primary,
      brightness: brightness,
    );
    return Semantics(
      label: 'Current appearance preview: ${_title(mode)}',
      child: ExcludeSemantics(
        child: Container(
          decoration: BoxDecoration(
            color: colors.surface,
            border: Border.all(color: colors.outlineVariant),
            borderRadius: BorderRadius.circular(20),
          ),
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text('AI Health Care', style: Theme.of(context).textTheme.titleMedium
                  ?.copyWith(color: colors.onSurface, fontWeight: FontWeight.bold)),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: colors.primaryContainer,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text('Your health, your way',
                  style: TextStyle(color: colors.onPrimaryContainer)),
              ),
              const SizedBox(height: 12),
              Align(
                alignment: Alignment.centerLeft,
                child: DecoratedBox(
                  decoration: BoxDecoration(color: colors.primary,
                      borderRadius: BorderRadius.circular(24)),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                    child: Text('Sample action', style: TextStyle(color: colors.onPrimary)),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final controller = ThemeScope.maybeOf(context);
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Scaffold(
      appBar: AppBar(title: const Text('Appearance')),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 600),
            child: ListView(padding: const EdgeInsets.all(20), children: [
              Text('App theme', style: theme.textTheme.headlineSmall
                  ?.copyWith(fontWeight: FontWeight.bold)),
              const SizedBox(height: 8),
              const Text('Saved on this device only. No account or health information is stored.'),
              const SizedBox(height: 20),
              if (controller == null) const Text('Appearance settings unavailable.')
              else ...[
                Text('Current preview', style: theme.textTheme.titleMedium),
                const SizedBox(height: 8),
                _preview(context, controller.mode),
                const SizedBox(height: 24),
                Text('Choose your appearance', style: theme.textTheme.titleMedium),
                const SizedBox(height: 12),
                for (final choice in ThemeMode.values)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Card(
                      margin: EdgeInsets.zero,
                      elevation: 0,
                      color: controller.mode == choice ? colors.secondaryContainer : null,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                        side: BorderSide(color: controller.mode == choice
                            ? colors.primary : colors.outlineVariant),
                      ),
                      child: ListTile(
                        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                        enabled: !controller.busy,
                        selected: controller.mode == choice,
                        selectedColor: colors.onSecondaryContainer,
                        leading: Icon(_icon(choice)),
                        title: Text(_title(choice)),
                        subtitle: Text(_description(choice)),
                        trailing: Icon(controller.mode == choice
                            ? Icons.check_circle : Icons.radio_button_unchecked),
                        onTap: controller.busy ? null : () => controller.select(choice),
                      ),
                    ),
                  ),
                if (controller.busy) ...[
                  const LinearProgressIndicator(semanticsLabel: 'Saving or loading appearance'),
                  const SizedBox(height: 8),
                  const Text('Saving or loading appearance…'),
                ],
                if (controller.error.isNotEmpty)
                  Semantics(liveRegion: true, child: Text(controller.error,
                    style: TextStyle(color: colors.error))),
              ],
            ]),
          ),
        ),
      ),
    );
  }
}
