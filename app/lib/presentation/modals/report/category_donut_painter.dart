import 'dart:math' as math;
import 'dart:ui' show lerpDouble;
import 'package:flutter/material.dart';
import '../../theme/app_colors.dart';
import 'category_donut_chart.dart';

typedef _SliceKey = (String categoryId, bool isIncome);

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
  final List<UnifiedDonutSlice> prevSlices;
  final double prevTotalSliceSum;
  final double progress;
  final int? selectedIndex;

  const DonutRingPainter({
    required this.slices,
    required this.totalSliceSum,
    this.prevSlices = const [],
    this.prevTotalSliceSum = 0.0,
    required this.progress,
    required this.selectedIndex,
  });

  static const double strokeWidth = 22.0;

  static _SliceKey _keyOf(UnifiedDonutSlice s) => (s.categoryId, s.isIncome);

  /// Computes exact arc angles shared by painting and tap hit-testing.
  /// Keeps index alignment with [slices] while assigning zero sweep to `<= 0` entries.
  static List<DonutSegmentGeometry> computeSegments(
    List<UnifiedDonutSlice> slices,
    double totalSliceSum,
    double baseRadius,
  ) {
    if (slices.isEmpty || !totalSliceSum.isFinite || totalSliceSum <= 0 || !baseRadius.isFinite || baseRadius <= 0) {
      return const [];
    }
    final positiveIndices = [
      for (int i = 0; i < slices.length; i++)
        if (slices[i].amount.isFinite && slices[i].amount > 0) i,
    ];
    final posCount = positiveIndices.length;
    if (posCount == 0) return const [];

    final segments = List<DonutSegmentGeometry>.filled(
      slices.length,
      const DonutSegmentGeometry(startAngle: -math.pi / 2, sweepAngle: 0.0, gapAngle: 0.0),
    );
    if (posCount == 1) {
      segments[positiveIndices.single] = const DonutSegmentGeometry(
        startAngle: -math.pi / 2,
        sweepAngle: 2 * math.pi,
        gapAngle: 0.0,
      );
      return segments;
    }

    final positiveSum = positiveIndices.fold<double>(0.0, (s, i) => s + slices[i].amount);
    final capCompensation = strokeWidth / baseRadius;
    final desiredGap = capCompensation + 0.095;
    const maxTotalGap = 2 * math.pi * 0.65;
    final gapAngle = (posCount * desiredGap > maxTotalGap) ? (maxTotalGap / posCount) : desiredGap;
    final totalAvailableArc = math.max(0.0, 2 * math.pi - posCount * gapAngle);
    final minSliceArc = math.min(0.02, (totalAvailableArc / posCount) * 0.25);
    final proportionalPool = math.max(0.0, totalAvailableArc - posCount * minSliceArc);

    var startAngle = -math.pi / 2 + gapAngle / 2;
    for (final idx in positiveIndices) {
      final fullSliceArc = minSliceArc + (slices[idx].amount / positiveSum) * proportionalPool;
      segments[idx] = DonutSegmentGeometry(startAngle: startAngle, sweepAngle: fullSliceArc, gapAngle: gapAngle);
      startAngle += fullSliceArc + gapAngle;
    }
    return segments;
  }

  @override
  void paint(Canvas canvas, Size size) {
    final baseRadius = math.min(size.width, size.height) / 2 - 20;
    if (!baseRadius.isFinite || baseRadius <= 0) return;
    final center = Offset(size.width / 2, size.height / 2);

    canvas.drawCircle(
      center,
      baseRadius,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = strokeWidth
        ..color = AppColors.surfaceSubtle,
    );

    final newSegments = computeSegments(slices, totalSliceSum, baseRadius);
    final oldSegments = computeSegments(prevSlices, prevTotalSliceSum, baseRadius);
    if (newSegments.isEmpty && (oldSegments.isEmpty || progress >= 1.0)) return;

    final rect = Rect.fromCircle(center: center, radius: baseRadius);
    final selRect = Rect.fromCircle(center: center, radius: baseRadius + 2.0);
    final oldByKey = <_SliceKey, ({UnifiedDonutSlice slice, DonutSegmentGeometry seg})>{
      for (int i = 0; i < oldSegments.length; i++) _keyOf(prevSlices[i]): (slice: prevSlices[i], seg: oldSegments[i]),
    };
    final newKeys = {for (final s in slices) _keyOf(s)};

    if (progress < 1.0) {
      for (int i = 0; i < oldSegments.length; i++) {
        if (newKeys.contains(_keyOf(prevSlices[i]))) continue;
        final seg = oldSegments[i];
        final mid = seg.startAngle + seg.sweepAngle / 2;
        final sweep = seg.sweepAngle * (1.0 - progress);
        if (sweep <= 0.001) continue;
        _drawArc(canvas, rect, mid - sweep / 2, sweep, prevSlices[i].color.withValues(alpha: 1.0 - progress), strokeWidth);
      }
    }

    for (int i = 0; i < newSegments.length; i++) {
      final seg = newSegments[i];
      if (seg.sweepAngle <= 0.0) continue;
      final item = slices[i];
      final isSelected = selectedIndex == i;
      final baseAlpha = (selectedIndex != null && !isSelected) ? 0.25 : 1.0;
      final oldMatch = oldByKey[_keyOf(item)];

      final double start, sweep;
      final Color color;
      if (oldMatch != null && oldMatch.seg.sweepAngle > 0.0 && progress < 1.0) {
        final oldMid = oldMatch.seg.startAngle + oldMatch.seg.sweepAngle / 2;
        final newMid = seg.startAngle + seg.sweepAngle / 2;
        final mid = lerpDouble(oldMid, newMid, progress)!;
        sweep = lerpDouble(oldMatch.seg.sweepAngle, seg.sweepAngle, progress)!;
        start = mid - sweep / 2;
        color = Color.lerp(oldMatch.slice.color, item.color, progress)!.withValues(alpha: baseAlpha);
      } else {
        final mid = seg.startAngle + seg.sweepAngle / 2;
        sweep = seg.sweepAngle * progress;
        start = mid - sweep / 2;
        final fade = oldSegments.isEmpty ? (progress * 2.5).clamp(0.0, 1.0) : progress;
        color = item.color.withValues(alpha: baseAlpha * fade);
      }
      if (sweep <= 0.001) continue;
      _drawArc(canvas, isSelected ? selRect : rect, start, sweep, color, isSelected ? 26.0 : strokeWidth);
    }
  }

  void _drawArc(Canvas canvas, Rect rect, double start, double sweep, Color color, double width) {
    canvas.drawArc(
      rect, start, sweep, false,
      Paint()..style = PaintingStyle.stroke..strokeWidth = width..strokeCap = StrokeCap.round..color = color,
    );
  }

  @override
  bool shouldRepaint(covariant DonutRingPainter old) =>
      old.progress != progress ||
      old.selectedIndex != selectedIndex ||
      old.totalSliceSum != totalSliceSum ||
      old.prevTotalSliceSum != prevTotalSliceSum ||
      old.slices != slices ||
      old.prevSlices != prevSlices;
}
