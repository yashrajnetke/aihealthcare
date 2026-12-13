import 'package:flutter/material.dart';
import 'dashboard_theme.dart';

ThemeData authTheme(ThemeData base) {
  final theme = dashboardTheme(base);
  final c = theme.colorScheme;
  final t = theme.textTheme;
  final shape = RoundedRectangleBorder(borderRadius: BorderRadius.circular(14));
  OutlineInputBorder border(Color color, {double width = 1}) =>
    OutlineInputBorder(borderRadius: BorderRadius.circular(14),
      borderSide: BorderSide(color: color, width: width));
  return theme.copyWith(
    appBarTheme: AppBarTheme(backgroundColor:c.surfaceContainerLowest,foregroundColor:c.onSurface,
      elevation:0,centerTitle:false,titleTextStyle:t.titleMedium?.copyWith(fontSize:20,color:c.onSurface)),
    cardTheme: CardThemeData(color:c.surface,elevation:0,margin:const EdgeInsets.symmetric(vertical:4),
      shape:RoundedRectangleBorder(borderRadius:BorderRadius.circular(16),side:BorderSide(color:c.outlineVariant))),
    listTileTheme: ListTileThemeData(iconColor:c.primary,textColor:c.onSurface,
      contentPadding:const EdgeInsets.symmetric(horizontal:14,vertical:8),
      titleTextStyle:t.titleSmall?.copyWith(color:c.onSurface),subtitleTextStyle:t.bodySmall?.copyWith(color:c.onSurfaceVariant)),
    dialogTheme: DialogThemeData(backgroundColor:c.surface,shape:RoundedRectangleBorder(borderRadius:BorderRadius.circular(20))),
    inputDecorationTheme: InputDecorationTheme(
      filled: true, fillColor: c.surface,
      errorMaxLines: 4, helperMaxLines: 4,
      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
      labelStyle: t.bodyMedium?.copyWith(color: c.onSurfaceVariant),
      hintStyle: t.bodyMedium?.copyWith(color: c.onSurfaceVariant),
      prefixIconColor: c.onSurfaceVariant, suffixIconColor: c.onSurfaceVariant,
      border: border(c.outline), enabledBorder: border(c.outline),
      focusedBorder: border(c.primary, width: 2),
      errorBorder: border(c.error), focusedErrorBorder: border(c.error, width: 2),
    ),
    filledButtonTheme: FilledButtonThemeData(style: FilledButton.styleFrom(
      backgroundColor: c.primary, foregroundColor: c.onPrimary,
      minimumSize: const Size(48, 52), shape: shape,
      textStyle: t.labelLarge?.copyWith(fontSize: 15))),
    outlinedButtonTheme: OutlinedButtonThemeData(style: OutlinedButton.styleFrom(
      foregroundColor: c.onSurface, backgroundColor: c.surface,
      side: BorderSide(color: c.outline), minimumSize: const Size(48, 52),
      shape: shape, textStyle: t.labelLarge?.copyWith(fontSize: 15))),
    textButtonTheme: TextButtonThemeData(style: TextButton.styleFrom(
      foregroundColor: c.primary, minimumSize: const Size(48, 48),
      textStyle: t.labelLarge)),
  );
}

/// Decorative multicolor Google mark. Authentication remains in HealthBackend.
class AuthGoogleMark extends StatelessWidget {
  const AuthGoogleMark({super.key});
  @override
  Widget build(BuildContext context) => const ExcludeSemantics(
    child: SizedBox.square(dimension: 22, child: CustomPaint(painter: _GoogleMarkPainter())));
}

class _GoogleMarkPainter extends CustomPainter {
  const _GoogleMarkPainter();
  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 48, size.height / 48);
    final red = Path()..moveTo(24, 9.5)..cubicTo(27.54, 9.5, 30.71, 10.72, 33.21, 13.1)
      ..lineTo(40.06, 6.25)..cubicTo(35.9, 2.38, 30.47, 0, 24, 0)
      ..cubicTo(14.62, 0, 6.51, 5.38, 2.56, 13.22)..lineTo(10.54, 19.42)
      ..cubicTo(12.43, 13.73, 17.74, 9.5, 24, 9.5)..close();
    final yellow = Path()..moveTo(10.54, 19.42)..lineTo(2.56, 13.22)
      ..cubicTo(-0.85, 19.99, -0.85, 28.01, 2.56, 34.78)..lineTo(10.54, 28.58)
      ..cubicTo(9.5, 25.48, 9.5, 22.52, 10.54, 19.42)..close();
    final green = Path()..moveTo(24, 38.5)..cubicTo(17.74, 38.5, 12.43, 34.27, 10.54, 28.58)
      ..lineTo(2.56, 34.78)..cubicTo(6.51, 42.62, 14.62, 48, 24, 48)
      ..cubicTo(30.48, 48, 35.92, 45.85, 39.9, 42.18)..lineTo(32.16, 36.17)
      ..cubicTo(30.01, 37.62, 27.24, 38.5, 24, 38.5)..close();
    final blue = Path()..moveTo(47.04, 24.55)..cubicTo(47.04, 22.9, 46.89, 21.32, 46.62, 19.8)
      ..lineTo(24, 19.8)..lineTo(24, 28.78)..lineTo(36.92, 28.78)
      ..cubicTo(36.35, 31.73, 34.69, 34.23, 32.16, 36.17)..lineTo(39.9, 42.18)
      ..cubicTo(44.43, 38, 47.04, 31.85, 47.04, 24.55)..close();
    for (final pair in [(red, const Color(0xffea4335)), (yellow, const Color(0xfffbbc05)),
      (green, const Color(0xff34a853)), (blue, const Color(0xff4285f4))]) {
      canvas.drawPath(pair.$1, Paint()..color = pair.$2);
    }
    canvas.restore();
  }
  @override
  bool shouldRepaint(covariant _GoogleMarkPainter oldDelegate) => false;
}
