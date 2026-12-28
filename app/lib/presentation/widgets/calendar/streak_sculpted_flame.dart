import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../theme/app_colors.dart';
import 'streak_heatmap_palette.dart';

enum FlameVisualState { lit, dim, broken, empty }

/// Crisp sculpted 2-layer Duolingo-inspired vector flame with zero blur spam.
/// Supports lit, dimmed (prior broken day), cracked ember (over quota), and hollow dashed (day 1).
class StreakSculptedFlame extends StatefulWidget {
  final double size;
  final FlameVisualState state;

  const StreakSculptedFlame({super.key, required this.size, required this.state});

  @override
  State<StreakSculptedFlame> createState() => _StreakSculptedFlameState();
}

class _StreakSculptedFlameState extends State<StreakSculptedFlame> with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  bool get _isTestEnv => WidgetsBinding.instance.runtimeType.toString().contains('Test');

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, duration: const Duration(milliseconds: 1800));
  }

  @override
  void didUpdateWidget(covariant StreakSculptedFlame oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.state != widget.state) _syncAnimation();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncAnimation();
  }

  void _syncAnimation() {
    final disabled = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (widget.state == FlameVisualState.lit && !_isTestEnv && !disabled) {
      if (!_controller.isAnimating) _controller.repeat(reverse: true);
    } else if (_controller.isAnimating) {
      _controller.stop();
      _controller.value = 0.0;
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final palette = StreakHeatmapPalette.current();
    final subtle = AppColors.textSubtle;
    final boxSize = Size(widget.size * 0.84, widget.size);
    return AnimatedBuilder(
      animation: _controller,
      builder: (_, _) => CustomPaint(
        size: boxSize,
        painter: _SculptedFlamePainter(state: widget.state, palette: palette, subtle: subtle, phase: _controller.value),
      ),
    );
  }
}

class _SculptedFlamePainter extends CustomPainter {
  final FlameVisualState state;
  final StreakHeatmapPalette palette;
  final Color subtle;
  final double phase;

  const _SculptedFlamePainter({required this.state, required this.palette, required this.subtle, required this.phase});

  Path _outerPath(double w, double h, double sway) => Path()
    ..moveTo(w * (0.54 + sway), 0)
    ..cubicTo(w * 0.69, h * 0.18, w * 0.98, h * 0.42, w * 0.98, h * 0.66)
    ..cubicTo(w * 0.98, h * 0.87, w * 0.79, h, w * 0.50, h)
    ..cubicTo(w * 0.21, h, w * 0.02, h * 0.87, w * 0.02, h * 0.66)
    ..cubicTo(w * 0.02, h * 0.48, w * 0.14, h * 0.36, w * 0.20, h * 0.31)
    ..cubicTo(w * 0.20, h * 0.41, w * 0.29, h * 0.47, w * 0.35, h * 0.43)
    ..cubicTo(w * 0.33, h * 0.27, w * 0.40, h * 0.13, w * (0.54 + sway), 0)
    ..close();

  Path _innerPath(double w, double h) {
    final iw = w * 0.50, ih = h * 0.50;
    final ox = (w - iw) / 2, oy = h * 0.44;
    return Path()
      ..moveTo(ox + iw * 0.52, oy)
      ..cubicTo(ox + iw * 0.72, oy + ih * 0.22, ox + iw * 0.96, oy + ih * 0.48, ox + iw * 0.96, oy + ih * 0.68)
      ..cubicTo(ox + iw * 0.96, oy + ih * 0.89, ox + iw * 0.76, oy + ih, ox + iw * 0.50, oy + ih)
      ..cubicTo(ox + iw * 0.24, oy + ih, ox + iw * 0.04, oy + ih * 0.89, ox + iw * 0.04, oy + ih * 0.68)
      ..cubicTo(ox + iw * 0.04, oy + ih * 0.48, ox + iw * 0.28, oy + ih * 0.22, ox + iw * 0.52, oy)
      ..close();
  }

  void _drawDashed(Canvas canvas, Path path, Paint paint) {
    for (final m in path.computeMetrics()) {
      for (double d = 0.0; d < m.length; d += 7.0) {
        canvas.drawPath(m.extractPath(d, math.min(d + 4.0, m.length)), paint);
      }
    }
  }

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, h = size.height;
    final sway = state == FlameVisualState.lit ? 0.025 * math.sin(phase * 2 * math.pi) : 0.0;
    final outer = _outerPath(w, h, sway);

    if (state == FlameVisualState.dim) {
      canvas.drawPath(outer, Paint()..color = palette.flameOff);
      return;
    }
    if (state == FlameVisualState.empty) {
      _drawDashed(canvas, outer, Paint()..color = subtle..style = PaintingStyle.stroke..strokeWidth = math.max(1.4, h * 0.055)..strokeCap = StrokeCap.round);
      return;
    }
    if (state == FlameVisualState.broken) {
      canvas.drawPath(outer, Paint()..color = palette.flameOff);
      canvas.drawPath(outer, Paint()..color = palette.coral..style = PaintingStyle.stroke..strokeWidth = math.max(1.4, h * 0.05));
      final crack = Path()..moveTo(w * 0.32, h * 0.54)..lineTo(w * 0.48, h * 0.68)..lineTo(w * 0.38, h * 0.80)..lineTo(w * 0.60, h * 0.90);
      canvas.drawPath(crack, Paint()..color = palette.coral..style = PaintingStyle.stroke..strokeWidth = math.max(1.4, h * 0.045)..strokeCap = StrokeCap.round..strokeJoin = StrokeJoin.round);
      return;
    }
    canvas.drawPath(outer, Paint()..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [palette.flameTop, palette.flameMid, palette.flameCore]).createShader(Rect.fromLTWH(0, 0, w, h)));
    canvas.drawPath(_innerPath(w, h), Paint()..shader = LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [palette.flameCream, palette.flameCore]).createShader(Rect.fromLTWH(0, h * 0.44, w, h * 0.50)));
  }

  @override
  bool shouldRepaint(covariant _SculptedFlamePainter old) => old.state != state || old.phase != phase || old.palette.flameTop != palette.flameTop;
}
