import 'dart:math' as math;
import 'package:flutter/material.dart';

enum DashboardSymbolMotion { pop, pulse, lift, tilt }

/// Finite, decorative icon motion. Never changes layout, hit testing, or actions.
class DashboardMotionIcon extends StatefulWidget {
  const DashboardMotionIcon(this.icon, {
    super.key, this.size, this.color, this.selected = false,
    this.motion,
  });
  final IconData icon;
  final double? size;
  final Color? color;
  final bool selected;
  final DashboardSymbolMotion? motion;

  @override
  State<DashboardMotionIcon> createState() => _DashboardMotionIconState();
}

class _DashboardMotionIconState extends State<DashboardMotionIcon>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  bool? _reducedMotion;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this,
      duration: const Duration(milliseconds: 480), value: 1);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reduced = MediaQuery.disableAnimationsOf(context);
    if (_reducedMotion == reduced) return;
    final first = _reducedMotion == null;
    _reducedMotion = reduced;
    if (reduced) {
      _controller.stop();
      _controller.value = 1;
    } else if (first) {
      _play();
    }
  }

  @override
  void didUpdateWidget(covariant DashboardMotionIcon oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.icon != oldWidget.icon ||
        (widget.selected && !oldWidget.selected)) {
      _play();
    }
  }

  void _play() {
    if (_reducedMotion == false) _controller.forward(from: 0);
  }

  DashboardSymbolMotion get _motion {
    if (widget.motion != null) return widget.motion!;
    final icon = widget.icon;
    if (icon == Icons.bloodtype_outlined ||
        icon == Icons.volunteer_activism_outlined ||
        icon == Icons.emergency_outlined ||
        icon == Icons.favorite_border) return DashboardSymbolMotion.pulse;
    if (icon == Icons.notifications_outlined ||
        icon == Icons.alarm_outlined ||
        icon == Icons.auto_awesome) return DashboardSymbolMotion.tilt;
    if (icon == Icons.receipt_long_outlined ||
        icon == Icons.folder_open_outlined ||
        icon == Icons.assignment_outlined) return DashboardSymbolMotion.lift;
    return DashboardSymbolMotion.pop;
  }

  @override
  Widget build(BuildContext context) {
    final symbol = Icon(widget.icon, size: widget.size, color: widget.color);
    if (_reducedMotion != false) return symbol;
    return Listener(
      onPointerDown: (_) => _play(),
      child: AnimatedBuilder(
        animation: _controller,
        child: symbol,
        builder: (context, child) {
          final t = Curves.easeInOut.transform(_controller.value);
          final wave = math.sin(math.pi * t);
          return switch (_motion) {
            DashboardSymbolMotion.pop => Transform.scale(
              scale: 1 + 0.10 * wave, transformHitTests: false, child: child),
            DashboardSymbolMotion.pulse => Transform.scale(
              scale: 1 + 0.10 * math.pow(math.sin(2 * math.pi * t), 2).toDouble(),
              transformHitTests: false, child: child),
            DashboardSymbolMotion.lift => Transform.translate(
              offset: Offset(0, -2 * wave), transformHitTests: false, child: child),
            DashboardSymbolMotion.tilt => Transform.rotate(
              angle: 0.12 * math.sin(2 * math.pi * t) * wave,
              transformHitTests: false, child: child),
          };
        },
      ),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }
}
