import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../core/l10n/locale_notifier.dart';
import '../../../domain/services/financial_report_service.dart';
import '../../../l10n/app_localizations.dart';
import '../../theme/app_colors.dart';

class FinancialReportFilterBar extends StatefulWidget {
  final ReportFlowType flowType;
  final ReportGranularity granularity;
  final int periodOffset;
  final ValueChanged<ReportFlowType> onFlowTypeChanged;
  final ValueChanged<ReportGranularity> onGranularityChanged;
  final ValueChanged<int> onPeriodOffsetChanged;

  const FinancialReportFilterBar({
    super.key,
    required this.flowType,
    required this.granularity,
    required this.periodOffset,
    required this.onFlowTypeChanged,
    required this.onGranularityChanged,
    required this.onPeriodOffsetChanged,
  });

  @override
  State<FinancialReportFilterBar> createState() => _FinancialReportFilterBarState();
}

class _FinancialReportFilterBarState extends State<FinancialReportFilterBar> {
  static const _appleCurve = Cubic(0.22, 1.0, 0.36, 1.0);
  int _slideDir = 1;

  @override
  void didUpdateWidget(covariant FinancialReportFilterBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.periodOffset != widget.periodOffset) {
      _slideDir = widget.periodOffset > oldWidget.periodOffset ? 1 : -1;
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppL10n.of(context);
    final localeCode = Localizations.localeOf(context).languageCode;
    final now = DateTime.now();
    final prevLabel = FinancialReportService.formatGranularityLabel(widget.granularity, widget.periodOffset - 1, now, localeCode: localeCode);
    final currLabel = FinancialReportService.formatGranularityLabel(widget.granularity, widget.periodOffset, now, localeCode: localeCode);
    final nextLabel = FinancialReportService.formatGranularityLabel(widget.granularity, widget.periodOffset + 1, now, localeCode: localeCode);
    final canGoNext = widget.periodOffset < 0;

    return Column(
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Flexible(child: _buildFlowDropdown(context, l10n)),
            const SizedBox(width: 8),
            _buildGranularityPill(l10n),
          ],
        ),
        const SizedBox(height: 18),
        GestureDetector(
          behavior: HitTestBehavior.opaque,
          onHorizontalDragEnd: (details) {
            final v = details.primaryVelocity ?? 0.0;
            if (v > 200) {
              widget.onPeriodOffsetChanged(widget.periodOffset - 1);
            } else if (v < -200 && canGoNext) {
              widget.onPeriodOffsetChanged(widget.periodOffset + 1);
            }
          },
          child: Row(
            children: [
              Expanded(child: _buildPeriodSlot(const Key('report_period_prev'), prevLabel, 0.65, false, () => widget.onPeriodOffsetChanged(widget.periodOffset - 1))),
              Expanded(child: _buildPeriodSlot(const Key('report_period_curr'), currLabel, 1.0, true, null)),
              Expanded(child: _buildPeriodSlot(const Key('report_period_next'), nextLabel, canGoNext ? 0.65 : 0.22, false, canGoNext ? () => widget.onPeriodOffsetChanged(widget.periodOffset + 1) : null)),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildPeriodSlot(Key key, String label, double alpha, bool isCenter, VoidCallback? onTap) {
    return GestureDetector(
      key: key,
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: AnimatedSwitcher(
        duration: const Duration(milliseconds: 260),
        switchInCurve: _appleCurve,
        switchOutCurve: Curves.easeInCubic,
        transitionBuilder: (child, anim) => FadeTransition(
          opacity: anim,
          child: SlideTransition(
            position: Tween<Offset>(begin: Offset(0.18 * _slideDir, 0), end: Offset.zero).animate(anim),
            child: child,
          ),
        ),
        child: Text(
          label,
          key: ValueKey('${key}_${widget.granularity.name}_${widget.periodOffset}'),
          textAlign: TextAlign.center,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: GoogleFonts.plusJakartaSans(
            fontSize: isCenter ? 15.5 : 13.0,
            fontWeight: isCenter ? FontWeight.w700 : FontWeight.w500,
            color: isCenter ? AppColors.textWhite : AppColors.textMuted.withValues(alpha: alpha),
          ),
        ),
      ),
    );
  }

  String _flowLabel(ReportFlowType t, AppLocalizations l10n) => switch (t) { ReportFlowType.expense => l10n.reportExpenses, ReportFlowType.income => l10n.reportIncome, ReportFlowType.all => l10n.reportAllFlow };
  String _granularityLabel(ReportGranularity g, AppLocalizations l10n) => switch (g) { ReportGranularity.week => l10n.reportWeek, ReportGranularity.month => l10n.reportMonth, ReportGranularity.quarter => l10n.reportQuarter };

  Widget _buildFlowDropdown(BuildContext context, AppLocalizations l10n) {
    return PopupMenuButton<ReportFlowType>(
      key: const Key('report_flow_type_button'),
      initialValue: widget.flowType,
      color: AppColors.canvasCardSurface,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14), side: BorderSide(color: AppColors.borderSubtle)),
      onSelected: widget.onFlowTypeChanged,
      itemBuilder: (_) => ReportFlowType.values.map((t) {
        final active = t == widget.flowType;
        return PopupMenuItem<ReportFlowType>(value: t, child: Text(_flowLabel(t, l10n), style: GoogleFonts.plusJakartaSans(fontSize: 13, fontWeight: active ? FontWeight.w700 : FontWeight.w500, color: active ? AppColors.textAccent : AppColors.textWhite)));
      }).toList(),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(color: AppColors.surfaceSubtle, borderRadius: BorderRadius.circular(999), border: Border.all(color: AppColors.borderSubtle)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Flexible(child: Text(_flowLabel(widget.flowType, l10n), maxLines: 1, overflow: TextOverflow.ellipsis, style: GoogleFonts.plusJakartaSans(fontSize: 11.5, fontWeight: FontWeight.w600, color: AppColors.textWhite))),
          const SizedBox(width: 2),
          Icon(Icons.keyboard_arrow_down_rounded, size: 15, color: AppColors.textMuted),
        ]),
      ),
    );
  }

  Widget _buildGranularityPill(AppLocalizations l10n) {
    final alignment = switch (widget.granularity) { ReportGranularity.week => Alignment.centerLeft, ReportGranularity.month => Alignment.center, ReportGranularity.quarter => Alignment.centerRight };
    return Container(
      width: 184, height: 32, padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(color: AppColors.surfaceSubtle, borderRadius: BorderRadius.circular(999), border: Border.all(color: AppColors.borderSubtle)),
      child: Stack(children: [
        AnimatedAlign(
          alignment: alignment, duration: const Duration(milliseconds: 260), curve: _appleCurve,
          child: FractionallySizedBox(widthFactor: 1 / 3, heightFactor: 1.0, child: Container(decoration: BoxDecoration(color: AppColors.isDark ? Colors.white.withValues(alpha: 0.14) : AppColors.pureWhite, borderRadius: BorderRadius.circular(999)))),
        ),
        Row(
          children: ReportGranularity.values.map((g) {
            final isSelected = g == widget.granularity;
            return Expanded(
              child: GestureDetector(
                key: Key('report_granularity_${g.name}'), behavior: HitTestBehavior.opaque,
                onTap: () { HapticFeedback.selectionClick(); widget.onGranularityChanged(g); },
                child: Center(
                  child: AnimatedDefaultTextStyle(
                    duration: const Duration(milliseconds: 200),
                    style: GoogleFonts.plusJakartaSans(fontSize: 11, fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500, color: isSelected ? AppColors.textWhite : AppColors.textMuted),
                    child: Text(_granularityLabel(g, l10n), maxLines: 1, overflow: TextOverflow.ellipsis),
                  ),
                ),
              ),
            );
          }).toList(),
        ),
      ]),
    );
  }
}
