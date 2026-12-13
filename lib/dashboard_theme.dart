import 'package:flutter/material.dart';

/// Dashboard-only design tokens. Keep the original brand seed; Inter is bundled
/// locally with its OFL license. No network fonts or new dependencies.
ThemeData dashboardTheme(ThemeData base) {
  final dark = base.brightness == Brightness.dark;
  final seed = ColorScheme.fromSeed(
    seedColor: const Color(0xffd93259), brightness: base.brightness);
  final colors = seed.copyWith(
    primary: dark ? const Color(0xffffb4c8) : const Color(0xffb51f49),
    onPrimary: dark ? const Color(0xff421024) : Colors.white,
    primaryContainer: dark ? const Color(0xff512235) : const Color(0xfffce8ef),
    onPrimaryContainer: dark ? const Color(0xffffd9e3) : const Color(0xff17212b),
    secondaryContainer: dark ? const Color(0xff303b49) : const Color(0xffe9edf3),
    onSecondaryContainer: dark ? const Color(0xfff2f4f8) : const Color(0xff17212b),
    surface: dark ? const Color(0xff242c37) : Colors.white,
    onSurface: dark ? const Color(0xfff2f4f8) : const Color(0xff17212b),
    onSurfaceVariant: dark ? const Color(0xffb9c3d0) : const Color(0xff59636f),
    surfaceContainerLowest: dark ? const Color(0xff141922) : const Color(0xfff8f9fc),
    surfaceContainerLow: dark ? const Color(0xff1d2530) : const Color(0xfff1f3f6),
    outline: dark ? const Color(0xff8491a0) : const Color(0xff737e8a),
    outlineVariant: dark ? const Color(0xff485666) : const Color(0xffd8dee6),
    error: dark ? const Color(0xffffb4ab) : const Color(0xffb91c1c),
    onError: dark ? const Color(0xff690005) : Colors.white,
    errorContainer: dark ? const Color(0xff5e2020) : const Color(0xfffee2e2),
    onErrorContainer: dark ? const Color(0xffffdad6) : const Color(0xff8b1919),
  );
  final t = base.textTheme.apply(fontFamily: 'Inter', bodyColor: colors.onSurface, displayColor: colors.onSurface);
  final text = t.copyWith(
    headlineSmall: t.headlineSmall?.copyWith(fontSize: 26, fontWeight: FontWeight.w700, height: 1.2),
    titleLarge: t.titleLarge?.copyWith(fontSize: 22, fontWeight: FontWeight.w700, height: 1.25),
    titleMedium: t.titleMedium?.copyWith(fontSize: 19, fontWeight: FontWeight.w600, height: 1.3),
    titleSmall: t.titleSmall?.copyWith(fontSize: 16, fontWeight: FontWeight.w600, height: 1.3),
    bodyMedium: t.bodyMedium?.copyWith(fontSize: 14, height: 1.45),
    bodySmall: t.bodySmall?.copyWith(fontSize: 13, height: 1.4),
    labelLarge: t.labelLarge?.copyWith(fontSize: 14, fontWeight: FontWeight.w600),
    labelMedium: t.labelMedium?.copyWith(fontSize: 13, fontWeight: FontWeight.w500, height: 1.3),
    labelSmall: t.labelSmall?.copyWith(fontSize: 12, fontWeight: FontWeight.w600),
  );
  return base.copyWith(
    colorScheme: colors,
    textTheme: text,
    scaffoldBackgroundColor: colors.surfaceContainerLowest,
    filledButtonTheme: FilledButtonThemeData(style: FilledButton.styleFrom(
      backgroundColor: colors.primary, foregroundColor: colors.onPrimary,
      textStyle: text.labelLarge,
      minimumSize: const Size(48, 48))),
    navigationBarTheme: base.navigationBarTheme.copyWith(
      labelTextStyle: WidgetStateProperty.resolveWith((states) =>
        text.labelSmall?.copyWith(color: states.contains(WidgetState.selected)
          ? colors.primary : colors.onSurfaceVariant)),
      iconTheme: WidgetStateProperty.resolveWith((states) =>
        IconThemeData(color: states.contains(WidgetState.selected)
          ? colors.primary : colors.onSurfaceVariant)),
    ),
  );
}
