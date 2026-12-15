import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../core/formatters/app_currency.dart';
import '../../theme/app_colors.dart';
import '../../widgets/common/common_widgets.dart';
import 'category_donut_painter.dart';

class UnifiedDonutSlice {
  final String categoryId;
  final String name;
  final double amount;
  final double percentage;
  final int txCount;
  final bool isIncome;
  final Color color;

  const UnifiedDonutSlice({
    required this.categoryId, required this.name, required this.amount, required this.percentage,
    required this.txCount, required this.isIncome, required this.color,
  });
}

class CategoryDonutChart extends StatefulWidget {
  final List<UnifiedDonutSlice> slices;
  final double centerTotal;
  final String centerLabel, centerSublabel;
  final Color? centerSublabelColor;
  final int? selectedIndex;
  final ValueChanged<int?> onSelectIndex;

  const CategoryDonutChart({
    super.key, required this.slices, required this.centerTotal, required this.centerLabel,
    required this.centerSublabel, this.centerSublabelColor, required this.selectedIndex, required this.onSelectIndex,
  });

  static const _incomePaletteDark = [AppColors.neoMint, AppColors.neoCyan, AppColors.neoChartreuse];
  static const _incomePaletteLight = [Color(0xFF15803D), Color(0xFF0E7490), Color(0xFF4A6B00)];
  static const _expensePalette = [
    Color(0xFFD97706), Color(0xFF9333EA), Color(0xFF0284C7),
    Color(0xFF65A30D), Color(0xFF4F46E5), Color(0xFFE11D48), Color(0xFFDB2777),
  ];

  static Color resolveSliceColor(String hex, bool isIncome, int index) {
    if (isIncome) {
      final pal = AppColors.isDark ? _incomePaletteDark : _incomePaletteLight;
      return pal[index % pal.length];
    }
    final cleaned = hex.replaceAll('#', '');
    if (cleaned.length == 6) {
      final v = int.tryParse('FF$cleaned', radix: 16);
      if (v != null && cleaned.toUpperCase() != '64748B' && cleaned.toUpperCase() != '10B981') {
        final c = Color(v);
        if (!AppColors.isDark) {
          final hsl = HSLColor.fromColor(c);
          if (hsl.lightness > 0.52) return hsl.withLightness(0.42).toColor();
        }
        return c;
      }
    }
    return _expensePalette[index % _expensePalette.length];
  }

  @override
  State<CategoryDonutChart> createState() => _CategoryDonutChartState();
}

class _CategoryDonutChartState extends State<CategoryDonutChart> with SingleTickerProviderStateMixin {
  static const _curve = Cubic(0.22, 1.0, 0.36, 1.0);
  late final AnimationController _ctrl;
  List<UnifiedDonutSlice> _prevSlices = const [];
  double _prevTotalSliceSum = 0.0;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(vsync: this, duration: const Duration(milliseconds: 420))..forward();
  }

  @override
  void didUpdateWidget(covariant CategoryDonutChart oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_slicesChanged(oldWidget.slices, widget.slices)) {
      _prevSlices = oldWidget.slices;
      _prevTotalSliceSum = _prevSlices.fold<double>(0.0, (s, e) => s + e.amount);
      _ctrl.forward(from: 0.0);
    }
  }

  @override
  void dispose() { _ctrl.dispose(); super.dispose(); }

  bool _slicesChanged(List<UnifiedDonutSlice> a, List<UnifiedDonutSlice> b) {
    if (a.length != b.length) return true;
    for (int i = 0; i < a.length; i++) {
      if (a[i].categoryId != b[i].categoryId || a[i].isIncome != b[i].isIncome || (a[i].amount - b[i].amount).abs() > 0.01 || a[i].color != b[i].color) return true;
    }
    return false;
  }

  void _handleTapDown(TapDownDetails details, Size size) {
    final slices = widget.slices;
    final totalSliceSum = slices.fold<double>(0.0, (s, e) => s + e.amount);
    if (slices.isEmpty || totalSliceSum <= 0) return;

    final center = Offset(size.width / 2, size.height / 2);
    final dx = details.localPosition.dx - center.dx;
    final dy = details.localPosition.dy - center.dy;
    final dist = math.sqrt(dx * dx + dy * dy);
    final baseRadius = math.min(size.width, size.height) / 2 - 20;
    if (!baseRadius.isFinite || baseRadius <= 0) return;
    if (dist < baseRadius - 28 || dist > baseRadius + 28) {
      widget.onSelectIndex(null);
      return;
    }

    double angle = math.atan2(dy, dx) + math.pi / 2;
    if (angle < 0) angle += 2 * math.pi;

    final segments = DonutRingPainter.computeSegments(slices, totalSliceSum, baseRadius);
    for (int i = 0; i < segments.length; i++) {
      final seg = segments[i];
      final segStart = (seg.startAngle + math.pi / 2) - seg.gapAngle / 2;
      final segEnd = (seg.startAngle + math.pi / 2) + seg.sweepAngle + seg.gapAngle / 2;
      if ((angle >= segStart && angle <= segEnd) || (segEnd > 2 * math.pi && angle <= segEnd - 2 * math.pi)) {
        widget.onSelectIndex(widget.selectedIndex == i ? null : i);
        return;
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final fmt = AppCurrency.of(context);
    final slices = widget.slices;
    final totalSliceSum = slices.fold<double>(0.0, (s, e) => s + e.amount);
    final activeIdx = (widget.selectedIndex != null && widget.selectedIndex! >= 0 && widget.selectedIndex! < slices.length) ? widget.selectedIndex : null;
    final selected = activeIdx != null ? slices[activeIdx] : null;
    final targetAmount = selected?.amount ?? widget.centerTotal;

    return SizedBox(
      height: 224,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final size = Size(constraints.maxWidth, 224);
          return GestureDetector(
            key: const Key('category_donut_chart'),
            behavior: HitTestBehavior.opaque,
            onTapDown: (d) => _handleTapDown(d, size),
            child: RepaintBoundary(
              child: AnimatedBuilder(
                animation: _ctrl,
                builder: (context, child) => CustomPaint(
                  size: size,
                  painter: DonutRingPainter(
                    slices: slices, totalSliceSum: totalSliceSum,
                    prevSlices: _prevSlices, prevTotalSliceSum: _prevTotalSliceSum,
                    progress: _curve.transform(_ctrl.value), selectedIndex: activeIdx,
                  ),
                  child: child,
                ),
                child: Center(
        child: SizedBox(
          width: 146,
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            if (selected != null) ...[
              Text(selected.name, maxLines: 1, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center,
                  style: GoogleFonts.plusJakartaSans(fontSize: 11.5, fontWeight: FontWeight.w600, color: AppColors.textMuted)),
              const SizedBox(height: 2),
            ],
            FittedBox(
              fit: BoxFit.scaleDown,
              child: AnimatedCountingText(
                value: targetAmount, formatter: (v) => fmt.format(v),
                style: GoogleFonts.plusJakartaSans(fontSize: 24, fontWeight: FontWeight.w700, color: AppColors.textWhite, letterSpacing: -0.5),
              ),
            ),
            const SizedBox(height: 3),
            Text(
              selected != null ? '${selected.percentage.toStringAsFixed(1)}% • ${selected.txCount}x' : widget.centerSublabel,
              maxLines: 1, overflow: TextOverflow.ellipsis,
              style: GoogleFonts.plusJakartaSans(
                fontSize: 11, fontWeight: FontWeight.w600,
                color: selected?.color ?? widget.centerSublabelColor ?? AppColors.textMuted,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ]),
        ),
              ),
            ),
            ),
          );
        },
      ),
    );
  }
}
