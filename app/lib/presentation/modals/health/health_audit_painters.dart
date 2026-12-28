import 'dart:math' as math;

import 'package:flutter/material.dart';

class HealthOrbitalRingData {
  final double progress; // 0..1
  final Color color;

  const HealthOrbitalRingData({required this.progress, required this.color});
}

/// Bleeding 4-ring concentric Fibonacci orbital hugging the right edge of the hero.
class HealthOrbitalPainter extends CustomPainter {
  static const radii = [98.0, 80.0, 62.0, 44.0];
  static const strokeW = 9.5;
  static const startAngle = 120.0 * math.pi / 180.0;
  static const sweepAngle = 120.0 * math.pi / 180.0;

  final List<HealthOrbitalRingData> rings; // outer -> inner
  final Color trackColor, coreDotColor;
  final int? selectedIndex;

  const HealthOrbitalPainter({required this.rings, required this.trackColor, required this.coreDotColor, this.selectedIndex});

  /// Polar hit-test matching [paint] radii and angular sweep.
  static int? hitTestRing(Offset localPos, Size size, int ringCount) {
    final dx = localPos.dx - (size.width - 8.0), dy = localPos.dy - size.height / 2.0;
    double angle = math.atan2(dy, dx);
    if (angle < 0) angle += 2 * math.pi;
    if (angle < startAngle - 0.14 || angle > startAngle + sweepAngle + 0.14) return null;
    final dist = math.sqrt(dx * dx + dy * dy);
    for (int i = 0; i < math.min(ringCount, radii.length); i++) {
      if ((dist - radii[i]).abs() <= 9.0) return i;
    }
    return null;
  }

  @override
  void paint(Canvas canvas, Size size) {
    final cx = size.width - 8.0, cy = size.height / 2.0;
    final arcPaint = Paint()..style = PaintingStyle.stroke..strokeCap = StrokeCap.round;
    for (int i = 0; i < math.min(rings.length, radii.length); i++) {
      final isSel = selectedIndex == i;
      final dimmed = selectedIndex != null && !isSel;
      final w = isSel ? strokeW + 3.0 : strokeW;
      final rect = Rect.fromCircle(center: Offset(cx, cy), radius: radii[i]);
      canvas.drawArc(rect, startAngle, sweepAngle, false, arcPaint..strokeWidth = w..color = trackColor.withValues(alpha: trackColor.a * (dimmed ? 0.45 : 1.0)));
      final raw = rings[i].progress.isFinite ? rings[i].progress.clamp(0.0, 1.0) : 0.0;
      if (raw <= 0.001) continue;
      canvas.drawArc(rect, startAngle, sweepAngle * raw, false, arcPaint..color = rings[i].color.withValues(alpha: rings[i].color.a * (dimmed ? 0.25 : 1.0)));
    }
    canvas.drawCircle(Offset(cx, cy), 21.0, Paint()..color = trackColor..style = PaintingStyle.stroke..strokeWidth = 1.2);
    canvas.drawCircle(Offset(cx, cy), 8.5, Paint()..color = coreDotColor.withValues(alpha: 0.92));
  }

  @override
  bool shouldRepaint(covariant HealthOrbitalPainter old) {
    if (old.trackColor != trackColor || old.coreDotColor != coreDotColor || old.selectedIndex != selectedIndex || old.rings.length != rings.length) return true;
    for (int i = 0; i < rings.length; i++) {
      if (old.rings[i].progress != rings[i].progress || old.rings[i].color != rings[i].color) return true;
    }
    return false;
  }
}

/// Open semi-circle quota dial (0..50% scale with crisp 30% limit tick notch).
class HealthBillQuotaPainter extends CustomPainter {
  final double ratioFraction; // e.g. 0.18 for 18%
  final Color trackColor;
  final Color fillColor;
  final Color tickColor;

  const HealthBillQuotaPainter({
    required this.ratioFraction,
    required this.trackColor,
    required this.fillColor,
    required this.tickColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    const r = 40.0;
    final center = Offset(size.width / 2.0, size.height - 6.0);
    final rect = Rect.fromCircle(center: center, radius: r);

    canvas.drawArc(
      rect,
      math.pi,
      math.pi,
      false,
      Paint()
        ..color = trackColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 7.0
        ..strokeCap = StrokeCap.round,
    );

    final safeRatio = ratioFraction.isFinite ? ratioFraction.clamp(0.0, 0.50) : 0.0;
    final fillSweep = math.pi * (safeRatio / 0.50);
    if (fillSweep > 0.02) {
      canvas.drawArc(
        rect,
        math.pi,
        fillSweep,
        false,
        Paint()
          ..color = fillColor
          ..style = PaintingStyle.stroke
          ..strokeWidth = 7.0
          ..strokeCap = StrokeCap.round,
      );
    }

    // 30% ideal threshold notch on 0..50% scale (60% sweep -> 288 deg)
    const limitAngle = math.pi + math.pi * 0.60;
    final p0 = Offset(center.dx + (r - 8.0) * math.cos(limitAngle), center.dy + (r - 8.0) * math.sin(limitAngle));
    final p1 = Offset(center.dx + (r + 8.0) * math.cos(limitAngle), center.dy + (r + 8.0) * math.sin(limitAngle));
    canvas.drawLine(
      p0,
      p1,
      Paint()
        ..color = tickColor
        ..strokeWidth = 1.8
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(covariant HealthBillQuotaPainter old) =>
      old.ratioFraction != ratioFraction ||
      old.trackColor != trackColor ||
      old.fillColor != fillColor ||
      old.tickColor != tickColor;
}

/// Subtle concentric watermark arcs sweeping inside the right edge of the Folder-Tab slab.
class HealthSlabArcWatermarkPainter extends CustomPainter {
  final Color inkColor;
  final List<double> radii;
  final double centerYFactor;
  final double opacity;

  const HealthSlabArcWatermarkPainter({
    required this.inkColor,
    this.radii = const [76.0, 108.0],
    this.centerYFactor = 0.56,
    this.opacity = 0.12,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width + 18.0, size.height * centerYFactor);
    final paint = Paint()
      ..color = inkColor.withValues(alpha: opacity)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.15;
    for (final r in radii) {
      canvas.drawCircle(center, r, paint);
    }
  }

  @override
  bool shouldRepaint(covariant HealthSlabArcWatermarkPainter old) =>
      old.inkColor != inkColor || old.opacity != opacity || old.centerYFactor != centerYFactor;
}
