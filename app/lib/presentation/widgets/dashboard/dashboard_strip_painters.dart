import 'dart:math' as math;

import 'package:flutter/material.dart';

/// Whisper-subtle opposing inflow/outflow arcs framing the cashflow card corner.
class CashflowCornerArcsPainter extends CustomPainter {
  final Color mintColor;
  final Color coralColor;

  const CashflowCornerArcsPainter({required this.mintColor, required this.coralColor});

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawArc(
      Rect.fromCircle(center: Offset(size.width + 8, 56), radius: 78),
      math.pi * 1.02,
      math.pi * 0.45,
      false,
      Paint()
        ..color = mintColor.withValues(alpha: 0.11)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.1
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawArc(
      Rect.fromCircle(center: Offset(size.width + 18, 60), radius: 56),
      math.pi * 1.03,
      math.pi * 0.42,
      false,
      Paint()
        ..color = coralColor.withValues(alpha: 0.09)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.0
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(covariant CashflowCornerArcsPainter oldDelegate) =>
      oldDelegate.mintColor != mintColor || oldDelegate.coralColor != coralColor;
}

/// Minimal geometric Y-split branch linework on the trailing edge of the Split Bill strip.
class SplitBranchMotifPainter extends CustomPainter {
  final Color color;

  const SplitBranchMotifPainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final startX = size.width - 42;
    final midY = size.height / 2;
    final path = Path()
      ..moveTo(startX, midY)
      ..lineTo(startX + 12, midY)
      ..cubicTo(startX + 20, midY, startX + 22, 8, startX + 36, 8)
      ..moveTo(startX + 12, midY)
      ..cubicTo(startX + 20, midY, startX + 22, size.height - 8, startX + 36, size.height - 8);
    canvas.drawPath(
      path,
      Paint()
        ..color = color.withValues(alpha: 0.16)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.2
        ..strokeCap = StrokeCap.round,
    );
    canvas.drawCircle(Offset(startX + 12, midY), 2.2, Paint()..color = color.withValues(alpha: 0.20));
  }

  @override
  bool shouldRepaint(covariant SplitBranchMotifPainter oldDelegate) => oldDelegate.color != color;
}
