import 'dart:async';
import 'dart:math' as math;
import 'package:flutter/material.dart';

/// Purely decorative: the existing NavigationDestination owns the tap action,
/// selected state, accessibility label and navigation. No overlay is created.
class AiAssistantNavOrb extends StatefulWidget {
  const AiAssistantNavOrb({super.key});

  @override
  State<AiAssistantNavOrb> createState() => _AiAssistantNavOrbState();
}

class _AiAssistantNavOrbState extends State<AiAssistantNavOrb>
    with SingleTickerProviderStateMixin, WidgetsBindingObserver {
  late final AnimationController _motion;
  Timer? _cycle;
  bool _enabled = false;
  bool _foreground = true;

  @override
  void initState() {
    super.initState();
    final lifecycle = WidgetsBinding.instance.lifecycleState;
    _foreground = lifecycle == null || lifecycle == AppLifecycleState.resumed;
    WidgetsBinding.instance.addObserver(this);
    _motion = AnimationController(vsync: this,
      duration: const Duration(milliseconds: 2400));
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _enabled = !MediaQuery.disableAnimationsOf(context) && TickerMode.of(context);
    _syncMotion();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _foreground = state == AppLifecycleState.resumed;
    _syncMotion();
  }

  void _syncMotion() {
    if (!_enabled || !_foreground) {
      _cycle?.cancel();
      _cycle = null;
      _motion.stop();
      _motion.value = 0;
      return;
    }
    if (_cycle != null) return;
    // Repeat a gentle rise and fall with a short natural rest between cycles.
    // The rest also allows idle frames instead of permanently scheduling work.
    _motion.forward(from: 0);
    _cycle = Timer.periodic(const Duration(milliseconds: 2800), (_) {
      if (mounted && _enabled && _foreground) _motion.forward(from: 0);
    });
  }

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: RepaintBoundary(child: SizedBox(width: 46, height: 38,
      child: CustomPaint(painter: _OrbPainter(_motion)))),
  );

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _cycle?.cancel();
    _motion.dispose();
    super.dispose();
  }
}

class _OrbPainter extends CustomPainter {
  _OrbPainter(this.motion) : super(repaint: motion);
  final Animation<double> motion;

  Path _sparkle(double x, double y, double r) => Path()
    ..moveTo(x, y-r)
    ..quadraticBezierTo(x+r*.22,y-r*.22,x+r,y)
    ..quadraticBezierTo(x+r*.22,y+r*.22,x,y+r)
    ..quadraticBezierTo(x-r*.22,y+r*.22,x-r,y)
    ..quadraticBezierTo(x-r*.22,y-r*.22,x,y-r)
    ..close();

  @override
  void paint(Canvas canvas, Size size) {
    final fit = math.min(size.width/46, size.height/38);
    if (fit <= 0) return;
    canvas.save();
    canvas.translate((size.width-46*fit)/2,(size.height-38*fit)/2);
    canvas.scale(fit);
    final t = motion.value;
    final wave = math.sin(math.pi*t);
    final center = Offset(23,20.2-3*wave);
    final ripple = 14.5+3.8*t;
    final glow = Paint()
      ..color = const Color(0xffec4780).withValues(alpha: .42*(1-t))
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.1;
    canvas.drawCircle(center,ripple,glow);
    final rect = Rect.fromCircle(center:center,radius:14.5);
    final fill = Paint()..shader = const LinearGradient(
      begin:Alignment.topLeft,end:Alignment.bottomRight,
      colors:[Color(0xfff63378),Color(0xffbc1749)],
    ).createShader(rect);
    canvas.drawCircle(center,14.5,fill);
    canvas.drawCircle(center,14.2,Paint()
      ..color=const Color(0xffff9cba).withValues(alpha:.7)
      ..style=PaintingStyle.stroke..strokeWidth=.7);
    final white = Paint()..color=Colors.white;
    final sparkle = 1+.07*wave;
    canvas.drawPath(_sparkle(center.dx-2.1,center.dy+.3,7.7*sparkle),white);
    canvas.drawPath(_sparkle(center.dx+6,center.dy-7,3.6*sparkle),white);
    canvas.drawCircle(Offset(center.dx+7.1,center.dy+6),1,white);
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _OrbPainter oldDelegate) =>
    oldDelegate.motion != motion;
}
