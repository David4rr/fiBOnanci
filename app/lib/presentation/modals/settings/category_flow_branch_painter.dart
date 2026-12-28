import 'package:flutter/material.dart';

/// Paints the 3 curved Bezier branch stems flowing from the Root Hub
/// down into Sering / Sesekali / Belum with node-matched colors & real weight.
class CategoryFlowBranchPainter extends CustomPainter {
  final Color frequentColor;
  final Color occasionalColor;
  final Color unusedColor;
  final double frequentWidth;
  final double occasionalWidth;
  final double frequentOpacity;
  final double occasionalOpacity;
  final double unusedOpacity;

  const CategoryFlowBranchPainter({
    required this.frequentColor,
    required this.occasionalColor,
    required this.unusedColor,
    required this.frequentWidth,
    required this.occasionalWidth,
    this.frequentOpacity = 1.0,
    this.occasionalOpacity = 0.72,
    this.unusedOpacity = 0.60,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final rootX = size.width / 2.0;
    final colW = size.width / 3.0;
    final targets = [colW * 0.5, colW * 1.5, colW * 2.5];
    final h = size.height;

    // Frequent (left cubic Bezier — solid, weighted)
    final pFreq = Path()
      ..moveTo(rootX, 0)
      ..cubicTo(rootX, h * 0.52, targets[0], h * 0.42, targets[0], h);
    canvas.drawPath(
      pFreq,
      Paint()
        ..color = frequentColor.withValues(alpha: frequentOpacity)
        ..style = PaintingStyle.stroke
        ..strokeWidth = frequentWidth
        ..strokeCap = StrokeCap.round,
    );

    // Occasional (center stem — solid, medium)
    final pOcc = Path()
      ..moveTo(rootX, 0)
      ..lineTo(targets[1], h);
    canvas.drawPath(
      pOcc,
      Paint()
        ..color = occasionalColor.withValues(alpha: occasionalOpacity)
        ..style = PaintingStyle.stroke
        ..strokeWidth = occasionalWidth
        ..strokeCap = StrokeCap.round,
    );

    // Unused (right cubic Bezier — dashed whisper line)
    final pUnused = Path()
      ..moveTo(rootX, 0)
      ..cubicTo(rootX, h * 0.52, targets[2], h * 0.42, targets[2], h);
    _drawDashed(
      canvas,
      pUnused,
      Paint()
        ..color = unusedColor.withValues(alpha: unusedOpacity)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.3
        ..strokeCap = StrokeCap.round,
    );
  }

  void _drawDashed(Canvas canvas, Path path, Paint paint) {
    const dashLen = 4.0;
    const gapLen = 4.5;
    for (final metric in path.computeMetrics()) {
      double dist = 0.0;
      while (dist < metric.length) {
        final end = (dist + dashLen).clamp(0.0, metric.length);
        canvas.drawPath(metric.extractPath(dist, end), paint);
        dist += dashLen + gapLen;
      }
    }
  }

  @override
  bool shouldRepaint(covariant CategoryFlowBranchPainter old) =>
      old.frequentColor != frequentColor ||
      old.occasionalColor != occasionalColor ||
      old.unusedColor != unusedColor ||
      old.frequentWidth != frequentWidth ||
      old.occasionalWidth != occasionalWidth ||
      old.frequentOpacity != frequentOpacity ||
      old.occasionalOpacity != occasionalOpacity ||
      old.unusedOpacity != unusedOpacity;
}

/// Vertical node-to-node gradient stem matching upper & lower capsule colors.
class CategoryGradientStem extends StatelessWidget {
  final Color topColor;
  final Color bottomColor;
  final double width;
  final double height;
  final bool dashed;
  final double opacity;

  const CategoryGradientStem({
    super.key,
    required this.topColor,
    required this.bottomColor,
    required this.width,
    required this.height,
    this.dashed = false,
    this.opacity = 1.0,
  });

  @override
  Widget build(BuildContext context) {
    if (dashed) {
      return SizedBox(
        width: 4,
        height: height,
        child: CustomPaint(
          painter: _VerticalDashPainter(color: topColor.withValues(alpha: opacity), strokeWidth: width),
        ),
      );
    }
    return Opacity(
      opacity: opacity,
      child: Container(
        width: width,
        height: height,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(width / 2),
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [topColor, bottomColor],
          ),
        ),
      ),
    );
  }
}

class _VerticalDashPainter extends CustomPainter {
  final Color color;
  final double strokeWidth;
  const _VerticalDashPainter({required this.color, required this.strokeWidth});

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()..color = color..strokeWidth = strokeWidth..strokeCap = StrokeCap.round;
    double y = 0;
    while (y < size.height) {
      final end = (y + 3.0).clamp(0.0, size.height);
      canvas.drawLine(Offset(size.width / 2, y), Offset(size.width / 2, end), p);
      y += 6.5;
    }
  }

  @override
  bool shouldRepaint(covariant _VerticalDashPainter old) => old.color != color || old.strokeWidth != strokeWidth;
}
