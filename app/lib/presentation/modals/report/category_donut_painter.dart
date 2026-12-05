import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../theme/app_colors.dart';
import 'category_donut_chart.dart';

class DonutSegmentGeometry {
  final double startAngle;
  final double sweepAngle;
  final double gapAngle;

  const DonutSegmentGeometry({
    required this.startAngle,
    required this.sweepAngle,
    required this.gapAngle,
  });
}

class DonutRingPainter extends CustomPainter {
  final List<UnifiedDonutSlice> slices;
  final double totalSliceSum;
  final double progress;
  final int? selectedIndex;

  const DonutRingPainter({
    required this.slices,
    required this.totalSliceSum,
    required this.progress,
    required this.selectedIndex,
  });

  static const double strokeWidth = 22.0;

  /// Computes exact arc angles shared by both painting and tap hit-testing.
  static List<DonutSegmentGeometry> computeSegments(
    List<UnifiedDonutSlice> slices,
    double totalSliceSum,
    double baseRadius,
  ) {
    final n = slices.length;
    if (n == 0 || totalSliceSum <= 0 || baseRadius <= 0) return const [];
    if (n == 1) {
      return const [DonutSegmentGeometry(startAngle: -math.pi / 2, sweepAngle: 2 * math.pi, gapAngle: 0.0)];
    }

    final capCompensation = strokeWidth / baseRadius;
    final desiredGap = capCompensation + 0.095;
    const maxTotalGap = 2 * math.pi * 0.65;
    final gapAngle = (n * desiredGap > maxTotalGap) ? (maxTotalGap / n) : desiredGap;

    final totalAvailableArc = math.max(0.0, 2 * math.pi - n * gapAngle);
    final minSliceArc = math.min(0.02, (totalAvailableArc / n) * 0.25);
    final proportionalPool = math.max(0.0, totalAvailableArc - n * minSliceArc);

    double startAngle = -math.pi / 2 + gapAngle / 2;
    final segments = <DonutSegmentGeometry>[];
    for (int i = 0; i < n; i++) {
      final fullSliceArc = minSliceArc + (slices[i].amount / totalSliceSum) * proportionalPool;
      segments.add(DonutSegmentGeometry(startAngle: startAngle, sweepAngle: fullSliceArc, gapAngle: gapAngle));
      startAngle += fullSliceArc + gapAngle;
    }
    return segments;
  }

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final baseRadius = math.min(size.width, size.height) / 2 - 20;

    final trackPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = strokeWidth
      ..color = AppColors.surfaceSubtle;
    canvas.drawCircle(center, baseRadius, trackPaint);

    final segments = computeSegments(slices, totalSliceSum, baseRadius);
    if (segments.isEmpty) return;

    final fade = (progress * 2.5).clamp(0.0, 1.0);
    for (int i = 0; i < segments.length; i++) {
      final seg = segments[i];
      final item = slices[i];
      final isSelected = selectedIndex == i;
      final isDimmed = selectedIndex != null && !isSelected;
      final baseAlpha = isDimmed ? 0.25 : 1.0;

      final paint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = isSelected ? 26.0 : strokeWidth
        ..strokeCap = StrokeCap.round
        ..color = item.color.withValues(alpha: baseAlpha * fade);

      final animatedSweep = seg.sweepAngle * progress;
      if (animatedSweep <= 0.001) continue;

      canvas.drawArc(
        Rect.fromCircle(center: center, radius: isSelected ? baseRadius + 2.0 : baseRadius),
        seg.startAngle,
        animatedSweep,
        false,
        paint,
      );
    }
  }

  @override
  bool shouldRepaint(covariant DonutRingPainter old) =>
      old.progress != progress || old.selectedIndex != selectedIndex || old.totalSliceSum != totalSliceSum || old.slices != slices;
}
