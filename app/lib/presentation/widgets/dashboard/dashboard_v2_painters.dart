import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../folder_tab_card.dart';

export 'dashboard_strip_painters.dart';

/// Concentric Fibonacci golden-ratio arcs clipped neatly inside the Hero Folder.
class HeroPhiArcsPainter extends CustomPainter {
  final Color inkColor;
  final FolderTabClipper clipper;

  const HeroPhiArcsPainter({
    required this.inkColor,
    this.clipper = const FolderTabClipper(tabWidthFactor: 0.54, cornerRadius: 24.0, stepDepth: 28.0),
  });

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.clipPath(clipper.getClip(size));

    final center = Offset(size.width - 10, size.height - 10);
    const arcs = [(55.0, 1.2, 0.11), (89.0, 1.1, 0.09), (132.0, 0.95, 0.07)];
    for (final (radius, strokeW, alpha) in arcs) {
      final paint = Paint()
        ..color = inkColor.withValues(alpha: alpha)
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeW
        ..strokeCap = StrokeCap.round;
      canvas.drawArc(
        Rect.fromCircle(center: center, radius: radius),
        math.pi * 0.96,
        math.pi * 0.56,
        false,
        paint,
      );
    }

    final nodeAngle = 212.0 * math.pi / 180.0;
    final node = Offset(center.dx + 89.0 * math.cos(nodeAngle), center.dy + 89.0 * math.sin(nodeAngle));
    canvas.drawCircle(node, 2.2, Paint()..color = inkColor.withValues(alpha: 0.17));
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant HeroPhiArcsPainter oldDelegate) =>
      oldDelegate.inkColor != inkColor || oldDelegate.clipper != clipper;
}

/// Subtle rising horizon contour tucked beside the Total Kekayaan subtitle.
class WealthContourPainter extends CustomPainter {
  final Color color;
  final bool hasBalance;

  const WealthContourPainter({required this.color, required this.hasBalance});

  @override
  void paint(Canvas canvas, Size size) {
    if (!hasBalance) {
      canvas.drawLine(
        Offset(0, size.height * 0.7),
        Offset(size.width, size.height * 0.7),
        Paint()
          ..color = color.withValues(alpha: 0.25)
          ..strokeWidth = 1.2
          ..strokeCap = StrokeCap.round,
      );
      return;
    }

    final path = Path();
    Offset? endPoint;
    const steps = 24;
    for (var k = 0; k <= steps; k++) {
      final u = k / steps;
      final px = u * size.width;
      final py = size.height * (1.0 - 0.84 * math.pow(u, 1.35)) - 1.4 * math.sin(u * math.pi * 2.2);
      final clampedY = py.clamp(2.0, size.height - 1.0);
      if (k == 0) {
        path.moveTo(px, clampedY);
      } else {
        path.lineTo(px, clampedY);
      }
      if (k == steps) endPoint = Offset(px, clampedY);
    }

    canvas.drawPath(
      path,
      Paint()
        ..color = color.withValues(alpha: 0.45)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.35
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
    if (endPoint != null) {
      canvas.drawCircle(endPoint, 2.3, Paint()..color = color);
    }
  }

  @override
  bool shouldRepaint(covariant WealthContourPainter oldDelegate) =>
      oldDelegate.color != color || oldDelegate.hasBalance != hasBalance;
}

/// Crisp concentric radial arc vector representing active-cycle bill completion (e.g. 2/5).
class BillProgressRingPainter extends CustomPainter {
  final double progress;
  final Color trackColor;
  final Color activeColor;

  const BillProgressRingPainter({
    required this.progress,
    required this.trackColor,
    required this.activeColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final strokeW = 2.6;
    final rect = Offset(strokeW / 2, strokeW / 2) & Size(size.width - strokeW, size.height - strokeW);
    canvas.drawOval(
      rect,
      Paint()
        ..color = trackColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeW,
    );
    final pct = progress.isFinite ? progress.clamp(0.0, 1.0) : 0.0;
    if (pct <= 0) return;
    canvas.drawArc(
      rect,
      -math.pi / 2,
      pct * math.pi * 2,
      false,
      Paint()
        ..color = activeColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeW + 0.2
        ..strokeCap = StrokeCap.round,
    );
  }

  @override
  bool shouldRepaint(covariant BillProgressRingPainter oldDelegate) =>
      oldDelegate.progress != progress ||
      oldDelegate.trackColor != trackColor ||
      oldDelegate.activeColor != activeColor;
}
