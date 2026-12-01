import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../core/l10n/locale_notifier.dart';
import '../../../domain/services/financial_report_service.dart';
import '../../../l10n/app_localizations.dart';
import '../../theme/app_colors.dart';
import '../../widgets/common/common_widgets.dart';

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
  static const int _kMaxPastOffset = 120;
  late final PageController _pageCtrl;

  @override
  void initState() {
    super.initState();
    _pageCtrl = PageController(
      initialPage: (_kMaxPastOffset + widget.periodOffset).clamp(0, _kMaxPastOffset),
      viewportFraction: 0.36,
    );
  }

  @override
  void didUpdateWidget(covariant FinancialReportFilterBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    final targetPage = (_kMaxPastOffset + widget.periodOffset).clamp(0, _kMaxPastOffset);
    if (oldWidget.periodOffset != widget.periodOffset && _pageCtrl.hasClients) {
      final current = _pageCtrl.page?.round() ?? targetPage;
      if (current != targetPage) {
        _pageCtrl.animateToPage(targetPage, duration: const Duration(milliseconds: 280), curve: _appleCurve);
      }
    }
  }

  @override
  void dispose() {
    _pageCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppL10n.of(context);
    final localeCode = Localizations.localeOf(context).languageCode;
    final now = DateTime.now();

    return Column(
      children: [
        Row(
          children: [
            Expanded(child: _buildFlowDropdown(l10n)),
            const SizedBox(width: 8),
            _buildGranularityPill(l10n),
          ],
        ),
        const SizedBox(height: 16),
        SizedBox(
          height: 30,
          child: PageView.builder(
            controller: _pageCtrl,
            physics: const PageScrollPhysics(parent: BouncingScrollPhysics()),
            itemCount: _kMaxPastOffset + 1,
            onPageChanged: (index) {
              final newOffset = index - _kMaxPastOffset;
              if (newOffset != widget.periodOffset) {
                HapticFeedback.selectionClick();
                widget.onPeriodOffsetChanged(newOffset);
              }
            },
            itemBuilder: (context, index) {
              final offset = index - _kMaxPastOffset;
              final label = FinancialReportService.formatGranularityLabel(widget.granularity, offset, now, localeCode: localeCode);
              final slotKey = switch (offset - widget.periodOffset) {
                -1 => const Key('report_period_prev'),
                0 => const Key('report_period_curr'),
                1 => const Key('report_period_next'),
                _ => ValueKey('report_period_$offset'),
              };
              return GestureDetector(
                key: slotKey,
                behavior: HitTestBehavior.opaque,
                onTap: offset == widget.periodOffset
                    ? null
                    : () => _pageCtrl.animateToPage(index, duration: const Duration(milliseconds: 280), curve: _appleCurve),
                child: AnimatedBuilder(
                  animation: _pageCtrl,
                  builder: (context, _) {
                    final page = (_pageCtrl.hasClients && _pageCtrl.position.haveDimensions)
                        ? (_pageCtrl.page ?? (_kMaxPastOffset + widget.periodOffset).toDouble())
                        : (_kMaxPastOffset + widget.periodOffset).toDouble();
                    final dist = (page - index).abs().clamp(0.0, 1.0);
                    final isCenter = dist < 0.35;
                    final alpha = (1.0 - dist * 0.45).clamp(0.45, 1.0);
                    return Center(
                      child: Transform.scale(
                        scale: 1.0 - dist * 0.14,
                        child: Text(
                          label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 15.0,
                            fontWeight: isCenter ? FontWeight.w700 : FontWeight.w500,
                            color: isCenter ? AppColors.textWhite : AppColors.textMuted.withValues(alpha: alpha),
                          ),
                        ),
                      ),
                    );
                  },
                ),
              );
            },
          ),
        ),
      ],
    );
  }

  String _flowLabel(ReportFlowType t, AppLocalizations l10n) => switch (t) { ReportFlowType.expense => l10n.reportExpenses, ReportFlowType.income => l10n.reportIncome, ReportFlowType.all => l10n.reportAllFlow };
  String _granularityLabel(ReportGranularity g, AppLocalizations l10n) => switch (g) { ReportGranularity.week => l10n.reportWeek, ReportGranularity.month => l10n.reportMonth, ReportGranularity.quarter => l10n.reportQuarter };

  Widget _buildFlowDropdown(AppLocalizations l10n) {
    final icons = {ReportFlowType.expense: Icons.arrow_upward_rounded, ReportFlowType.income: Icons.arrow_downward_rounded, ReportFlowType.all: Icons.swap_vert_rounded};
    return AppDropdownField<ReportFlowType>(
      key: const Key('report_flow_type_button'),
      value: widget.flowType,
      hintText: _flowLabel(widget.flowType, l10n),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
      borderRadius: 14,
      onChanged: widget.onFlowTypeChanged,
      options: ReportFlowType.values.map((t) => AppDropdownOption<ReportFlowType>(
        value: t,
        label: _flowLabel(t, l10n),
        accentColor: AppColors.textAccent,
        leading: Icon(icons[t], size: 16, color: AppColors.textAccent),
      )).toList(),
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
