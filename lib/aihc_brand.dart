import 'dart:async';
import 'package:flutter/material.dart';

/// Vector trace of the supplied AIHC circular logo, not a substitute icon.
class AihcLogo extends StatelessWidget {
  const AihcLogo({super.key, this.size = 96, this.loginReveal});
  final double size;
  /// Null preserves the original static mark everywhere outside login.
  final double? loginReveal;
  @override
  Widget build(BuildContext context) => Semantics(
    image: true, label: 'AIHC logo',
    child: SizedBox.square(dimension: size,
      child: CustomPaint(painter: loginReveal == null
        ? const _AihcMark() : _LoginRevealMark(loginReveal!))),
  );
}

class _AihcMark extends CustomPainter {
  const _AihcMark();
  static const pink = Color(0xffe5044b);
  static const cream = Color(0xffecdfc3);
  static const hand = [
    '16,53.1 16.2,54.8 19.4,60.3 22.4,64.2 27.7,69.3 28.8,69.3 29.6,68.2 29.6,67.4 23.7,61.4 23,60.3 23.5,59.3 24.1,59.3 24.7,59.9 24.7,61 26,62.5 29.2,65 31.8,66.3 33.7,65.9 33.5,65 28.8,60.8 24.7,55.9 23,55.2 22.6,56.3 21.5,56.7 17.9,53.1 16.6,52.7',
    '10.4,53.1 10.4,54.6 11.1,56.7 14.1,63.1 18.1,69.9 20.5,72.9 22.8,75.1 26.7,77.2 33,79.1 43.3,82.9 46.7,83.8 49.5,84 76.5,71 80.4,70.1 85.7,70.1 89.6,70.8 90.4,70.4 91,61.4 90.8,56.9 80.8,55 76.5,54.6 69.9,54.8 63.1,56.5 59.1,58.6 54.4,61.8 49,64.4 44.6,65.7 36,66.7 32.4,67.8 30.9,68.7 30.1,69.7 30.1,70.8 31.3,72.3 33.3,73.3 36.7,74.2 42,73.8 47.5,71.9 53.1,70.6 58.8,70.8 58.6,71.2 54.2,71.6 49.3,72.7 42.2,75.1 40.1,75.5 36.9,75.5 32.6,74.2 28.1,71.4 24.5,68.2 20.7,64 17.5,59.7 13.6,53.5 11.9,52 11.3,52',
  ];
  static const lettering = [
    '41.2,33.5 40.9,41.4 42.4,41.6 42.4,38.4 42.9,38 46.1,38 46.5,38.4 46.5,41.6 47.8,41.6 48,33.7 46.5,33.5 46.5,36.2 46.1,36.7 43.7,36.9 42.4,36.5 42.4,33.5',
    '37.7,33.5 37.5,41.4 39,41.6 39,33.5',
    '31.3,33.5 28.4,41.6 29.6,41.6 30.7,39.4 33.7,39.4 34.8,41.6 36,41.6 33.3,33.7',
    '32.2,34.8 33.3,37.1 33,38.4 31.3,38.4 30.9,38',
    '51.4,33.7 50.3,34.5 49.7,36 49.7,39 50.3,40.3 52.2,41.6 55,41.6 56.3,40.9 57.1,39.4 56.1,39 54.6,40.5 52.7,40.5 51.4,39.4 51,36.9 51.4,35.6 53.1,34.3 54.2,34.3 55.9,35.6 56.9,35.4 56.9,34.8 55.9,33.7 54.6,33.3 52.7,33.3',
    '22.4,27.5 22.2,34.3 22.6,36.5 24.1,40.1 28.1,45.2 35.8,51.8 27.7,43.3 24.9,39.2 23.7,36.2 23.7,33 24.5,30.5 26.2,28.1 28.4,26.4 32.2,25.2 34.3,25.2 36.9,25.8 39.2,27.1 41.8,29.6 42.9,31.6 44.1,29.4 46.1,27.5 48.8,25.8 51.2,25.2 53.5,25.2 57.6,26.7 60.6,29.6 61.6,32 62,35.2 61.4,37.7 60.3,39.7 57.6,43.5 55,46.3 57.8,43.9 60.3,40.5 61.8,37.5 62.7,34.3 62.5,29.6 61,25.8 60.1,24.5 58.2,22.8 54.6,21.3 50.3,21.3 46.9,22.8 45.2,24.3 42.4,28.4 39.4,24.3 37.5,22.4 35,21.3 29.6,21.1 26.4,22.4 23.9,24.9',
  ];
  static Path _trace(List<String> contours) {
    final path = Path()..fillType = PathFillType.evenOdd;
    for (final contour in contours) {
      final points = contour.split(' ').map((point) {
        final xy = point.split(',');
        return Offset(double.parse(xy[0]), double.parse(xy[1]));
      }).toList();
      path.addPolygon(points, true);
    }
    return path;
  }
  static final _hand = _trace(hand);
  static final _lettering = _trace(lettering);
  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 100, size.height / 100);
    canvas.drawCircle(const Offset(50, 50), 50, Paint()..color = pink);
    canvas.drawPath(_hand, Paint()..color = cream);
    canvas.drawPath(_lettering, Paint()..color = Colors.white);
    canvas.restore();
  }
  @override
  bool shouldRepaint(covariant _AihcMark oldDelegate) => false;
}

/// One-shot, reduced-motion-aware brand animation; no artificial startup wait.
class AnimatedAihcLogo extends StatelessWidget {
  const AnimatedAihcLogo({super.key, this.size = 136});
  final double size;
  @override
  Widget build(BuildContext context) {
    if (MediaQuery.disableAnimationsOf(context)) return AihcLogo(size: size);
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0.0, end: 1.0),
      duration: const Duration(milliseconds: 900),
      curve: Curves.easeOutCubic,
      child: AihcLogo(size: size),
      builder: (context, progress, child) => Opacity(
        opacity: 0.25 + progress * 0.75,
        child: Transform.scale(scale: 0.82 + progress * 0.18, child: child),
      ),
    );
  }
}

/// Native vector implementation of the approved login animation.
/// Repeat while visible: stationary pink disc, white hand, heart, lettering.
/// A brief hold preserves recognition; no startup delay or new assets.
class LoginAihcLogo extends StatefulWidget {
  const LoginAihcLogo({super.key, this.size = 76});
  final double size;

  @override
  State<LoginAihcLogo> createState() => _LoginAihcLogoState();
}

class _LoginAihcLogoState extends State<LoginAihcLogo>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late final AnimationController _reveal;
  Timer? _cycle;
  bool _visible = false;
  bool _foreground = true;

  @override
  void initState() {
    super.initState();
    final lifecycle = WidgetsBinding.instance.lifecycleState;
    _foreground = lifecycle == null || lifecycle == AppLifecycleState.resumed;
    _reveal = AnimationController(vsync: this,
      duration: const Duration(milliseconds: 1800));
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _visible = TickerMode.of(context) &&
        !MediaQuery.disableAnimationsOf(context) &&
        (ModalRoute.of(context)?.isCurrent ?? true);
    _syncMotion();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _foreground = state == AppLifecycleState.resumed;
    _syncMotion();
  }

  void _syncMotion() {
    if (!_visible || !_foreground) {
      _cycle?.cancel();
      _cycle = null;
      _reveal.stop();
      _reveal.value = 1;
      return;
    }
    if (_cycle != null) return;
    _reveal.forward(from: 0);
    // Hold the completed logo between replays instead of a busy endless ticker.
    _cycle = Timer.periodic(const Duration(milliseconds: 3200), (_) {
      if (mounted && _visible && _foreground) _reveal.forward(from: 0);
    });
  }

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: AnimatedBuilder(animation: _reveal,
      builder: (context, _) =>
        AihcLogo(size: widget.size, loginReveal: _reveal.value)),
  );

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _cycle?.cancel();
    _reveal.dispose();
    super.dispose();
  }
}

class _LoginRevealMark extends CustomPainter {
  const _LoginRevealMark(this.progress);
  final double progress;
  static final _heart = _AihcMark._trace([_AihcMark.lettering.last]);
  static final _letters = _AihcMark._trace(
    _AihcMark.lettering.take(_AihcMark.lettering.length - 1).toList());
  static final _heartGuide = Path()
    ..moveTo(35.8, 51.8)
    ..cubicTo(17, 36, 19, 24, 29.6, 22)
    ..cubicTo(35, 21, 39, 23, 42.4, 29.5)
    ..cubicTo(49, 17, 63, 20, 62, 34)
    ..cubicTo(61, 39, 57, 45, 55, 46.3);
  static final _guideMetric = _heartGuide.computeMetrics().first;

  double phase(double start, double end) =>
    Curves.easeInOutCubic.transform(
      ((progress - start) / (end - start)).clamp(0.0, 1.0).toDouble());

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.scale(size.width / 100, size.height / 100);
    // Identical disc position, diameter and opacity for every frame.
    canvas.drawCircle(const Offset(50, 50), 50, Paint()..color = _AihcMark.pink);
    canvas.clipPath(Path()..addOval(Rect.fromCircle(center: const Offset(50, 50), radius: 50)));
    final hand = phase(0.06, 0.42);
    if (hand > 0) {
      canvas.save();
      canvas.translate(0, 22 * (1 - hand));
      canvas.drawPath(_AihcMark._hand, Paint()..color = Colors.white.withValues(alpha: hand));
      canvas.restore();
    }
    final heart = phase(0.42, 0.78);
    if (heart >= 1) {
      canvas.drawPath(_heart, Paint()..color = Colors.white);
    } else if (heart > 0) {
      canvas.save();
      canvas.clipPath(_heart);
      canvas.drawPath(_guideMetric.extractPath(0, _guideMetric.length * heart),
        Paint()..color = Colors.white..style = PaintingStyle.stroke
          ..strokeWidth = 9..strokeCap = StrokeCap.round);
      canvas.restore();
    }
    final letters = phase(0.78, 0.96);
    if (letters > 0) {
      canvas.drawPath(_letters, Paint()..color = Colors.white.withValues(alpha: letters));
    }
    canvas.restore();
  }
  @override
  bool shouldRepaint(covariant _LoginRevealMark oldDelegate) =>
    oldDelegate.progress != progress;
}

class BrandSplash extends StatelessWidget {
  const BrandSplash({super.key, required this.status, this.plus = false});
  final String status;
  final bool plus;
  @override
  Widget build(BuildContext context) => Center(child: SingleChildScrollView(
    padding: const EdgeInsets.all(16),
    child: Column(mainAxisSize: MainAxisSize.min, children: [
      const AnimatedAihcLogo(),
      const SizedBox(height: 16),
      if (plus) ...[
        Text('AI Health Care Plus', textAlign: TextAlign.center,
          style: Theme.of(context).textTheme.titleLarge),
        const SizedBox(height: 8),
      ],
      Text(status, textAlign: TextAlign.center),
      const SizedBox(height: 16),
      CircularProgressIndicator(semanticsLabel: status),
    ]),
  ));
}
