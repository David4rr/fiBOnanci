import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';

import '../../../core/l10n/locale_notifier.dart';
import '../../../domain/services/calendar/streak_heatmap_builder.dart';
import '../../theme/app_colors.dart';
import 'streak_heatmap_palette.dart';

/// 14-week GitHub-style saving contribution heatmap mapped to real daily budget ratios.
class StreakGithubHeatmap extends StatelessWidget {
  final StreakHeatmapReport report;
  final DateTime selectedDate;
  final ValueChanged<DateTime> onSelectDate;
  final VoidCallback? onOpenMonthView;

  const StreakGithubHeatmap({
    super.key,
    required this.report,
    required this.selectedDate,
    required this.onSelectDate,
    this.onOpenMonthView,
  });

  static String cellKeyFor(DateTime d) =>
      'streak_heatmap_cell_${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

  @override
  Widget build(BuildContext context) {
    final l10n = AppL10n.of(context);
    final p = StreakHeatmapPalette.current();
    final startM = DateFormat('MMM', l10n.localeName).format(report.startDate).replaceAll('.', '');
    final endM = DateFormat('MMM', l10n.localeName).format(report.today).replaceAll('.', '');
    final rangeLabel = startM == endM ? '$endM ${report.today.year}' : '$startM–$endM ${report.today.year}';

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween, crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8, runSpacing: 6,
            children: [
              Text(l10n.streakHeatmapTitle, style: GoogleFonts.plusJakartaSans(fontSize: 13.0, fontWeight: FontWeight.w800, color: AppColors.textPrimary)),
              GestureDetector(
                key: const Key('streak_switch_month_view'),
                behavior: HitTestBehavior.opaque,
                onTap: onOpenMonthView,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                  decoration: BoxDecoration(color: AppColors.surfaceSubtle, borderRadius: BorderRadius.circular(11)),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    Text(rangeLabel, style: GoogleFonts.plusJakartaSans(fontSize: 9.4, fontWeight: FontWeight.w700, color: AppColors.textMuted, fontFeatures: const [FontFeature.tabularFigures()])),
                    if (onOpenMonthView != null) ...[
                      const SizedBox(width: 4),
                      Icon(Icons.calendar_view_month_rounded, size: 12, color: AppColors.textMuted),
                    ],
                  ]),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          LayoutBuilder(
            builder: (context, constraints) {
              const axisW = 20.0, gap = 3.5, cols = StreakHeatmapReport.totalWeeks;
              final cell = ((constraints.maxWidth - axisW - gap * (cols - 1)) / cols).clamp(11.0, 22.0);
              final step = cell + gap;
              final gridW = cols * cell + (cols - 1) * gap;
              const wdLabels = {0: 'S', 2: 'R', 4: 'J', 6: 'M'};

              return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                SizedBox(
                  height: 16, width: axisW + gridW,
                  child: Stack(clipBehavior: Clip.none, children: [
                    for (final m in report.monthMarks)
                      if (m.col < cols)
                        Positioned(
                          left: axisW + m.col * step, top: 0,
                          child: Text(DateFormat('MMM', l10n.localeName).format(DateTime(m.year, m.month)).replaceAll('.', ''), style: GoogleFonts.plusJakartaSans(fontSize: 9.5, fontWeight: FontWeight.w700, color: AppColors.textMuted)),
                        ),
                  ]),
                ),
                const SizedBox(height: 3),
                Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  SizedBox(
                    width: axisW,
                    child: Column(children: List.generate(7, (row) => SizedBox(
                      height: row < 6 ? step : cell,
                      child: Align(alignment: Alignment.centerLeft, child: Text(wdLabels[row] ?? '', style: GoogleFonts.plusJakartaSans(fontSize: 8.8, fontWeight: FontWeight.w600, color: row == 6 ? p.coral : AppColors.textSubtle))),
                    ))),
                  ),
                  Expanded(
                    child: SizedBox(
                      height: 7 * cell + 6 * gap,
                      child: Row(children: List.generate(cols, (col) => Padding(
                        padding: EdgeInsets.only(right: col < cols - 1 ? gap : 0),
                        child: Column(children: List.generate(7, (row) {
                          final d = report.days[col * 7 + row];
                          final isSel = d.date.year == selectedDate.year && d.date.month == selectedDate.month && d.date.day == selectedDate.day;
                          final showTodayOutline = d.isToday && !isSel && !report.isTodayBroken;
                          final border = isSel ? Border.all(color: p.hmRing, width: 1.8) : (showTodayOutline ? Border.all(color: p.flameMid, width: 1.4) : null);
                          return Padding(
                            padding: EdgeInsets.only(bottom: row < 6 ? gap : 0),
                            child: GestureDetector(
                              key: Key(cellKeyFor(d.date)), behavior: HitTestBehavior.opaque,
                              onTap: d.isFuture ? null : () { HapticFeedback.selectionClick(); onSelectDate(d.date); },
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 160), width: cell, height: cell,
                                decoration: BoxDecoration(color: p.colorForTier(d.tier), borderRadius: BorderRadius.circular(4.2), border: border),
                              ),
                            ),
                          );
                        })),
                      ))),
                    ),
                  ),
                ]),
              ]);
            },
          ),
          const SizedBox(height: 10),
          Wrap(
            alignment: WrapAlignment.spaceBetween, crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 10, runSpacing: 6,
            children: [
              Text(l10n.streakHeatmapWeeks, style: GoogleFonts.plusJakartaSans(fontSize: 9.2, fontWeight: FontWeight.w500, color: AppColors.textSubtle)),
              Row(mainAxisSize: MainAxisSize.min, children: [
                Text(l10n.streakLegendOver, style: GoogleFonts.plusJakartaSans(fontSize: 8.8, color: AppColors.textSubtle)),
                const SizedBox(width: 4), _Swatch(color: p.hmOver),
                const SizedBox(width: 8), Text(l10n.streakLegendTight, style: GoogleFonts.plusJakartaSans(fontSize: 8.8, color: AppColors.textSubtle)),
                const SizedBox(width: 4), _Swatch(color: p.hmL1),
                const SizedBox(width: 3), _Swatch(color: p.hmL2),
                const SizedBox(width: 3), _Swatch(color: p.hmL3),
                const SizedBox(width: 3), _Swatch(color: p.hmL4),
                const SizedBox(width: 4), Text(l10n.streakLegendZero, style: GoogleFonts.plusJakartaSans(fontSize: 8.8, color: AppColors.textSubtle)),
              ]),
            ],
          ),
        ],
      ),
    );
  }
}

class _Swatch extends StatelessWidget {
  final Color color;
  const _Swatch({required this.color});

  @override
  Widget build(BuildContext context) => Container(width: 10, height: 10, decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(2.5)));
}
