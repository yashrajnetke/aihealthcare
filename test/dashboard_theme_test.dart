import 'dart:math' as math;
import 'package:aihealthcare/dashboard_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

double contrast(Color a, Color b) {
  final x = a.computeLuminance();
  final y = b.computeLuminance();
  return (math.max(x, y) + 0.05) / (math.min(x, y) + 0.05);
}

void main() {
  for (final brightness in Brightness.values) {
    test('Dashboard ${brightness.name} text and action colors meet 4.5:1', () {
      final theme = dashboardTheme(ThemeData(brightness: brightness));
      final c = theme.colorScheme;
      final pairs = <(Color, Color)>[
        (c.onSurface, c.surface),
        (c.onSurface, c.surfaceContainerLowest),
        (c.onSurfaceVariant, c.surface),
        (c.onSurfaceVariant, c.surfaceContainerLowest),
        (c.onSurfaceVariant, c.surfaceContainerLow),
        (c.primary, c.surface),
        (c.primary, c.surfaceContainerLowest),
        (c.primary, c.primaryContainer),
        (c.onPrimary, c.primary),
        (c.onPrimaryContainer, c.primaryContainer),
        (c.onSecondaryContainer, c.secondaryContainer),
        (c.onError, c.error),
        (c.onErrorContainer, c.errorContainer),
      ];
      for (final pair in pairs) {
        expect(contrast(pair.$1, pair.$2), greaterThanOrEqualTo(4.5),
          reason: '${pair.$1} on ${pair.$2}');
      }
      expect(theme.textTheme.headlineSmall?.fontSize, 26);
      expect(theme.textTheme.titleMedium?.fontSize, 19);
      expect(theme.textTheme.bodySmall?.fontSize, 13);
      expect(theme.textTheme.labelMedium?.fontSize, 13);
      expect(theme.textTheme.labelSmall?.fontSize, 12);
    });
  }
}
