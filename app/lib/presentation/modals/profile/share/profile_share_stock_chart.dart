import 'package:flutter/material.dart';

import '../../../../data/database/app_database.dart';
import '../../../../domain/services/cashflow_analytics_service.dart';

/// Borderless, cardless stock-style 30-day trajectory chart with zero glow shadows.
class ProfileShareStockChart extends StatelessWidget {
  final List<double> points;
  final Color lineColor;
  final Color baselineColor;
  final double height;

  const ProfileShareStockChart({
    super.key,
    required this.points,
    required this.lineColor,
    required this.baselineColor,
    this.height = 84,
  });

  /// Builds a 30-day cumulative balance trajectory from real transactions.
  static List<double> build30DayTrajectory(
    List<TransactionEntry> transactions,
    double currentBalance,
  ) {
    final safeBalance = currentBalance.isFinite ? currentBalance : 0.0;
    final incomes = CashflowAnalyticsService.compute30DaySeries(transactions, type: 'income');
    final expenses = CashflowAnalyticsService.compute30DaySeries(transactions, type: 'expense');
    double totalNet = 0.0;
    for (int i = 0; i < 30; i++) {
      totalNet += incomes[i] - expenses[i];
    }

    double running = safeBalance - totalNet;
    final series = <double>[];
    for (int i = 0; i < 30; i++) {
      running += incomes[i] - expenses[i];
      series.add(running);
    }
    return series;
  }

  /// Computes percentage delta between start and end of [points] (safe zero fallback).
  static double? computePercentDelta(List<double> points) {
    if (points.length < 2) return null;
    final first = points.first;
    final last = points.last;
    if (first.abs() < 1e-6) return null;
    return ((last - first) / first.abs()) * 100.0;
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: height,
      width: double.infinity,
      child: CustomPaint(
        painter: _StockTrajectoryPainter(
          points: points,
          lineColor: lineColor,
          baselineColor: baselineColor,
        ),
      ),
    );
  }
}

class _StockTrajectoryPainter extends CustomPainter {
  final List<double> points;
  final Color lineColor;
  final Color baselineColor;

  const _StockTrajectoryPainter({
    required this.points,
    required this.lineColor,
    required this.baselineColor,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final safePoints = points.map((v) => v.isFinite ? v : 0.0).toList();
    if (safePoints.isEmpty) return;

    const vPad = 8.0;
    final usableH = (size.height - vPad * 2).clamp(1.0, double.infinity);

    double minVal = safePoints.first;
    double maxVal = safePoints.first;
    for (final v in safePoints) {
      if (v < minVal) minVal = v;
      if (v > maxVal) maxVal = v;
    }
    final range = maxVal - minVal;
    final isFlat = range.abs() < 1e-6;

    double yFor(double v) {
      if (isFlat) return size.height * 0.52;
      final norm = (v - minVal) / range;
      return vPad + usableH * (1.0 - norm);
    }

    // Subtle dashed opening reference line
    final baseY = yFor(safePoints.first);
    final dashPaint = Paint()
      ..color = baselineColor
      ..strokeWidth = 1.0;
    const dashW = 4.0;
    const gapW = 4.0;
    for (double x = 0; x < size.width; x += dashW + gapW) {
      canvas.drawLine(
        Offset(x, baseY),
        Offset((x + dashW).clamp(0.0, size.width), baseY),
        dashPaint,
      );
    }

    final stepX = safePoints.length > 1 ? size.width / (safePoints.length - 1) : size.width;
    final linePath = Path();
    final areaPath = Path();

    final pts = <Offset>[
      for (int i = 0; i < safePoints.length; i++) Offset(i * stepX, yFor(safePoints[i])),
    ];

    linePath.moveTo(pts.first.dx, pts.first.dy);
    areaPath.moveTo(pts.first.dx, size.height);
    areaPath.lineTo(pts.first.dx, pts.first.dy);

    for (int i = 0; i < pts.length - 1; i++) {
      final p0 = pts[i];
      final p1 = pts[i + 1];
      final midX = (p0.dx + p1.dx) / 2;
      linePath.cubicTo(midX, p0.dy, midX, p1.dy, p1.dx, p1.dy);
      areaPath.cubicTo(midX, p0.dy, midX, p1.dy, p1.dx, p1.dy);
    }

    areaPath.lineTo(pts.last.dx, size.height);
    areaPath.close();

    // Clean vertical gradient fill without blur/glow
    canvas.drawPath(
      areaPath,
      Paint()
        ..shader = LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            lineColor.withValues(alpha: 0.16),
            lineColor.withValues(alpha: 0.0),
          ],
        ).createShader(Offset.zero & size),
    );

    canvas.drawPath(
      linePath,
      Paint()
        ..color = lineColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.9
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );

    // Crisp endpoint dot (no glow)
    canvas.drawCircle(pts.last, 3.2, Paint()..color = lineColor);
  }

  @override
  bool shouldRepaint(covariant _StockTrajectoryPainter oldDelegate) {
    return oldDelegate.points != points ||
        oldDelegate.lineColor != lineColor ||
        oldDelegate.baselineColor != baselineColor;
  }
}
