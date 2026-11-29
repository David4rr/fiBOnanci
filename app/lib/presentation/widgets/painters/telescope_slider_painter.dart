import 'dart:math' as math;
import 'dart:ui';

import 'package:flutter/material.dart';

/// Optical scope ruler painter: the active indicator and graduation lines are
/// locked together as a single rigid unit that glides smoothly across the pill
/// housing as the selected day (1..31) changes.
class TelescopeSliderPainter extends CustomPainter {
  final double animatedDay;
  final double dragProgress;
  final Color accentColor;
  final Color trackColor;
  final Color majorTickColor;
  final Color minorTickColor;

  static const double _tickStep = 6.5;
  static const double _focusRadius = 38.0;

  const TelescopeSliderPainter({
    required this.animatedDay,
    required this.dragProgress,
    required this.accentColor,
    required this.trackColor,
    required this.majorTickColor,
    required this.minorTickColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    const horizontalPad = 18.0;
    final usableWidth = (size.width - horizontalPad * 2).clamp(1.0, double.infinity);
    final centerY = size.height / 2;
    final fraction = ((animatedDay - 1.0) / 30.0).clamp(0.0, 1.0);
    final activeX = horizontalPad + fraction * usableWidth;

    // 1. Matte pill container
    final housingRect = RRect.fromRectAndRadius(
      Offset.zero & size,
      const Radius.circular(16),
    );
    canvas.save();
    canvas.clipRRect(housingRect);
    canvas.drawRect(Offset.zero & size, Paint()..color = trackColor);

    // 2. Rigid-unit graduation lines locked to activeX (indicator + ticks move as 1 unit)
    const edgeMargin = 8.0;
    const fadeSpan = 22.0;
    final maxOffsetIndex = (size.width / _tickStep).ceil() + 1;
    final tickPaint = Paint()..strokeCap = StrokeCap.round;

    for (int i = -maxOffsetIndex; i <= maxOffsetIndex; i++) {
      final x = activeX + i * _tickStep;
      if (x < edgeMargin || x > size.width - edgeMargin) continue;

      final leftFade = ((x - edgeMargin) / fadeSpan).clamp(0.0, 1.0);
      final rightFade = ((size.width - edgeMargin - x) / fadeSpan).clamp(0.0, 1.0);
      final edgeAlpha = leftFade < rightFade ? leftFade : rightFade;

      final dist = (i * _tickStep).abs();
      final focus = dist < _focusRadius
          ? 0.5 * (1.0 + math.cos(math.pi * dist / _focusRadius))
          : 0.0;

      final isMajor = i % 4 == 0;
      final baseColor = isMajor ? majorTickColor : minorTickColor;
      final focusBoost = lerpDouble(1.0, isMajor ? 1.25 : 1.55, focus)!;
      final tickHalfH = lerpDouble(isMajor ? 6.5 : 5.5, isMajor ? 9.5 : 8.0, focus)!;

      tickPaint
        ..color = baseColor.withValues(alpha: (baseColor.a * edgeAlpha * focusBoost).clamp(0.0, 1.0))
        ..strokeWidth = (isMajor ? 1.3 : 1.05) + focus * 0.35;

      canvas.drawLine(
        Offset(x, centerY - tickHalfH),
        Offset(x, centerY + tickHalfH),
        tickPaint,
      );
    }

    canvas.restore();

    // 4. Moving vertical active indicator bar
    final activeHalfH = lerpDouble(9.5, 11.5, dragProgress)!;
    final activeWidth = lerpDouble(2.8, 3.4, dragProgress)!;

    canvas.drawLine(
      Offset(activeX, centerY - activeHalfH),
      Offset(activeX, centerY + activeHalfH),
      Paint()
        ..color = accentColor
        ..strokeWidth = activeWidth
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(covariant TelescopeSliderPainter oldDelegate) {
    return oldDelegate.animatedDay != animatedDay ||
        oldDelegate.dragProgress != dragProgress ||
        oldDelegate.accentColor != accentColor ||
        oldDelegate.trackColor != trackColor ||
        oldDelegate.majorTickColor != majorTickColor ||
        oldDelegate.minorTickColor != minorTickColor;
  }
}
