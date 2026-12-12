import 'package:flutter/material.dart';

/// Vector trace of the approved AIHC Plus artwork (heart, ECG, AIHC+ and hand).
class AihcLogo extends StatelessWidget {
  const AihcLogo({super.key, this.size = 96});
  final double size;
  @override
  Widget build(BuildContext context) => Semantics(
    image: true, label: 'AIHC Plus logo',
    child: SizedBox.square(dimension: size,
      child: const CustomPaint(painter: _AihcMark())),
  );
}

class _AihcMark extends CustomPainter {
  const _AihcMark();
  static const pink = Color(0xffb30348);
  static const cream = Color(0xfffef5e0);
  static const hand = [
    '77.5,58.3 75.4,58.1 73.0,59.1 63.7,67.8 59.6,70.1 55.8,71.0 50.0,71.2 43.9,72.4 37.2,72.7 52.5,74.9 55.7,74.8 59.8,73.8 66.1,70.3 73.3,62.1',
    '62.4,64.3 61.8,63.8 55.6,64.8 51.9,64.9 44.3,63.9 38.6,65.0 33.5,67.8 28.9,71.9 26.6,75.1 25.2,78.9 27.9,75.2 31.5,71.7 36.3,68.3 39.2,67.0 45.3,66.1 52.3,67.4 56.6,67.3 61.1,65.9',
  ];
  static const lettering = [
    '15.6,40.0 16.0,43.1 16.8,45.9 19.4,51.2 23.8,57.0 28.4,61.7 31.5,64.5 24.7,56.4 21.0,51.3 18.5,46.4 17.2,41.8 17.1,38.3 17.3,35.9 17.8,34.0 19.1,30.4 21.7,26.7 23.6,24.8 26.3,22.9 28.9,21.7 32.1,20.8 36.6,20.6 38.9,21.0 41.4,21.7 44.3,23.2 47.1,25.3 49.8,28.0 52.5,25.3 54.5,23.7 58.5,21.7 62.8,20.7 65.9,20.7 68.1,21.0 72.3,22.6 74.5,24.0 76.4,25.7 78.3,27.9 80.2,31.2 81.5,34.8 82.0,38.6 82.1,36.1 81.6,33.0 80.9,30.7 79.8,28.2 78.5,26.2 77.2,24.6 74.9,22.6 72.6,21.1 70.4,20.2 68.0,19.5 65.3,19.1 62.5,19.2 59.4,19.8 56.7,20.9 54.5,22.2 52.5,23.7 49.8,26.6 46.0,22.9 42.4,20.6 38.6,19.4 33.9,19.0 30.1,19.7 26.4,21.0 23.3,23.0 20.5,25.7 18.5,28.4 16.8,31.9 15.8,36.1',
    '32.9,41.9 31.9,43.4 27.2,53.4 27.3,54.1 27.9,54.5 28.7,54.4 30.4,51.3 36.9,51.3 38.2,54.2 38.6,54.5 39.5,54.4 39.9,54.1 39.9,53.2 34.6,42.2 33.8,41.7',
    '48.5,41.9 48.1,42.4 48.2,54.1 48.7,54.5 49.3,54.5 50.0,53.8 50.1,49.0 56.9,49.0 57.0,53.9 57.6,54.5 58.6,54.3 58.9,53.7 58.9,42.7 58.7,42.2 58.1,41.7 57.1,42.2 57.0,47.0 56.8,47.1 50.1,47.1 50.0,42.5 49.5,41.8',
    '66.6,41.8 64.2,42.7 62.4,44.4 61.4,46.8 61.4,49.7 61.7,50.8 62.6,52.3 64.4,53.8 67.1,54.6 69.5,54.4 72.0,53.2 72.7,52.3 72.5,51.6 72.1,51.2 71.5,51.2 70.1,52.2 68.6,52.8 67.7,52.9 66.0,52.5 65.0,52.0 64.1,51.1 63.4,49.9 63.2,48.9 63.3,47.0 64.0,45.5 65.0,44.4 66.1,43.8 67.2,43.6 68.8,43.7 70.1,44.2 71.5,45.2 72.5,44.8 72.6,43.9 71.8,43.0 69.7,42.0 68.2,41.7',
    '33.5,34.7 35.4,35.0 42.6,35.0 43.8,36.3 44.2,36.3 44.7,35.8 46.6,31.1 48.6,39.0 48.9,39.4 49.6,39.1 51.7,34.3 53.0,35.2 61.3,35.0 64.5,34.7 61.8,34.4 53.5,34.3 52.0,32.9 51.5,32.8 51.2,33.0 49.3,37.2 47.2,29.3 46.7,28.8 46.3,28.9 44.0,34.8 43.2,34.2 36.6,34.3',
    '43.3,41.7 42.6,42.2 42.4,42.7 42.4,53.7 42.7,54.3 43.7,54.5 44.4,53.8 44.4,42.5 44.1,42.0',
    '33.6,44.1 36.0,49.6 31.1,49.5',
    '76.8,39.8 76.7,42.0 76.5,42.2 74.6,42.2 74.2,42.6 74.6,43.0 76.5,43.0 76.7,43.1 76.7,45.2 77.0,45.4 77.4,45.0 77.4,43.0 79.4,43.0 79.7,42.4 79.4,42.2 77.5,42.2 77.4,40.1 77.2,39.8',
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
