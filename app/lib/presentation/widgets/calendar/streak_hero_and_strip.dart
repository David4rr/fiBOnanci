import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';

import '../../../core/formatters/app_currency.dart';
import '../../../core/l10n/locale_notifier.dart';
import '../../../domain/services/calendar/streak_heatmap_builder.dart';
import '../../../domain/services/cashflow_analytics_service.dart';
import '../../theme/app_colors.dart';
import 'streak_heatmap_palette.dart';
import 'streak_sculpted_flame.dart';

/// Duolingo-inspired hero (sculpted flame + completed-day counter + today's quota),
/// 7-day capsule strip (Mon-Sun), and hairline 3-stat whisper row.
class StreakHeroAndStrip extends StatelessWidget {
  final StreakHeatmapReport report;
  const StreakHeroAndStrip({super.key, required this.report});

  String _compact(BuildContext context, double amt) => AppCurrency.formatCompact(amt.abs(), AppCurrency.codeOf(context));

  String _shortWeekday(BuildContext context, DateTime date) {
    final raw = DateFormat('E', AppL10n.of(context).localeName).format(date).replaceAll('.', '');
    return raw.length > 3 ? raw.substring(0, 3) : raw;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppL10n.of(context);
    final p = StreakHeatmapPalette.current();
    final isDark = AppColors.isDark;
    final monthShort = DateFormat('MMM', l10n.localeName).format(report.today).replaceAll('.', '');

    final FlameVisualState heroFlame;
    final String heroSub, rightTop, rightLbl, rightSub;
    final Color heroNumColor, rightColor;

    if (report.isTodayBroken) {
      final overAmt = _compact(context, report.todayExpense - report.todayQuota);
      heroFlame = FlameVisualState.broken;
      heroSub = l10n.streakHeroBrokenSub(overAmt);
      heroNumColor = p.coral;
      rightTop = '${(report.todayRatio * 100).round()}%';
      rightLbl = l10n.streakTodayQuotaLabel;
      rightSub = l10n.streakTodayOver(overAmt);
      rightColor = p.coral;
    } else if (report.isFirstDayEmpty) {
      heroFlame = FlameVisualState.empty;
      heroSub = l10n.streakHeroEmptySub;
      heroNumColor = AppColors.textPrimary;
      rightTop = '0%';
      rightLbl = l10n.streakDaysUnit == 'days' ? 'today' : 'hari ini';
      rightSub = l10n.streakTodayEmpty(_compact(context, report.todayQuota));
      rightColor = AppColors.textSubtle;
    } else {
      final leftAmt = _compact(context, (report.todayQuota - report.todayExpense).clamp(0.0, double.infinity));
      final pct = report.todayQuota > 0 ? (report.todayRatio * 100).round() : 0;
      heroFlame = FlameVisualState.lit;
      heroSub = l10n.streakHeroActiveSub;
      heroNumColor = AppColors.textPrimary;
      rightTop = '$pct%';
      rightLbl = l10n.streakTodayQuotaLabel;
      rightSub = l10n.streakTodayLeft(leftAmt);
      rightColor = isDark ? p.hmL4 : p.accentInk;
    }

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Column(
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              StreakSculptedFlame(size: 54, state: heroFlame),
              const SizedBox(width: 12),
              Expanded(
                child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: Row(crossAxisAlignment: CrossAxisAlignment.baseline, textBaseline: TextBaseline.alphabetic, children: [
                      Text('${report.currentStreak}', style: GoogleFonts.plusJakartaSans(fontSize: 46, height: 1.0, fontWeight: FontWeight.w800, letterSpacing: -2.0, color: heroNumColor, fontFeatures: const [FontFeature.tabularFigures()])),
                      const SizedBox(width: 6),
                      Text(l10n.streakDaysUnit, style: GoogleFonts.plusJakartaSans(fontSize: 15, fontWeight: FontWeight.w600, color: AppColors.textMuted)),
                    ]),
                  ),
                  const SizedBox(height: 3),
                  Text(heroSub, maxLines: 2, overflow: TextOverflow.ellipsis, style: GoogleFonts.plusJakartaSans(fontSize: 10.8, fontWeight: FontWeight.w500, color: report.isTodayBroken ? p.coral : AppColors.textMuted)),
                ]),
              ),
              const SizedBox(width: 8),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 112),
                child: Column(crossAxisAlignment: CrossAxisAlignment.end, children: [
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerRight,
                    child: Text(rightTop, style: GoogleFonts.plusJakartaSans(fontSize: 21, height: 1.05, fontWeight: FontWeight.w800, color: rightColor, fontFeatures: const [FontFeature.tabularFigures()])),
                  ),
                  const SizedBox(height: 2),
                  Text(rightLbl, maxLines: 1, overflow: TextOverflow.ellipsis, style: GoogleFonts.plusJakartaSans(fontSize: 9.2, fontWeight: FontWeight.w500, color: AppColors.textSubtle)),
                  Text(rightSub, maxLines: 1, overflow: TextOverflow.ellipsis, style: GoogleFonts.plusJakartaSans(fontSize: 9.6, fontWeight: FontWeight.w600, color: rightColor, fontFeatures: const [FontFeature.tabularFigures()])),
                ]),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Row(
            children: List.generate(report.currentWeek.length, (i) {
              final d = report.currentWeek[i];
              final diff = CashflowAnalyticsService.calendarDayDiff(d.date, report.today);
              final isLit = !report.isTodayBroken && !report.isFirstDayEmpty && !d.isFuture && !d.isToday && d.isTracked && d.isHemat && diff >= 1 && diff <= report.currentStreak;
              Color bg;
              Border? border;
              FlameVisualState fState;
              Color lblCol;
              if (report.isTodayBroken && d.isToday) {
                bg = p.coralSoft; border = Border.all(color: p.coral, width: 1.3); fState = FlameVisualState.broken; lblCol = p.coral;
              } else if (report.isTodayBroken) {
                bg = AppColors.surfaceSubtle; fState = FlameVisualState.dim; lblCol = AppColors.textSubtle;
              } else if (report.isFirstDayEmpty && d.isToday) {
                bg = AppColors.surfaceSubtle; border = Border.all(color: AppColors.textMuted, width: 1.2); fState = FlameVisualState.empty; lblCol = AppColors.textPrimary;
              } else if (d.isToday) {
                bg = AppColors.canvasBg; border = Border.all(color: p.flameMid, width: 1.3); fState = FlameVisualState.empty; lblCol = p.flameInk;
              } else if (isLit) {
                bg = p.flameSoft; fState = FlameVisualState.lit; lblCol = p.flameInk;
              } else {
                bg = AppColors.surfaceSubtle; fState = FlameVisualState.dim; lblCol = AppColors.textSubtle;
              }
              return Expanded(
                child: Padding(
                  padding: EdgeInsets.only(right: i < 6 ? 4 : 0),
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 7),
                    decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(12), border: border),
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                      Text(_shortWeekday(context, d.date), maxLines: 1, style: GoogleFonts.plusJakartaSans(fontSize: 9.0, fontWeight: d.isToday ? FontWeight.w800 : FontWeight.w600, color: lblCol)),
                      const SizedBox(height: 4),
                      StreakSculptedFlame(size: 20, state: fState),
                      const SizedBox(height: 4),
                      Text('${d.date.day}', style: GoogleFonts.plusJakartaSans(fontSize: 9.0, fontWeight: d.isToday ? FontWeight.w800 : FontWeight.w500, color: d.isToday ? AppColors.textPrimary : AppColors.textSubtle, fontFeatures: const [FontFeature.tabularFigures()])),
                    ]),
                  ),
                ),
              );
            }),
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.symmetric(vertical: 10),
            decoration: BoxDecoration(border: Border.symmetric(horizontal: BorderSide(color: AppColors.dividerSubtle, width: 0.9))),
            child: Row(children: [
              _StatCell(label: l10n.streakBestLabel, value: l10n.streakDaysShort(report.longestStreak)),
              Container(width: 1, height: 24, color: AppColors.dividerSubtle),
              _StatCell(label: l10n.streakMonthHematLabel(monthShort), value: l10n.streakDaysShort(report.monthHematDays)),
              Container(width: 1, height: 24, color: AppColors.dividerSubtle),
              _StatCell(label: l10n.streakNoSpendLabel, value: l10n.streakDaysShort(report.monthNoSpendDays)),
            ]),
          ),
        ],
      ),
    );
  }
}

class _StatCell extends StatelessWidget {
  final String label, value;
  const _StatCell({required this.label, required this.value});

  @override
  Widget build(BuildContext context) => Expanded(
        child: Column(children: [
          Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: GoogleFonts.plusJakartaSans(fontSize: 9.2, fontWeight: FontWeight.w500, color: AppColors.textSubtle)),
          const SizedBox(height: 2),
          Text(value, maxLines: 1, style: GoogleFonts.plusJakartaSans(fontSize: 13.0, fontWeight: FontWeight.w800, color: AppColors.textPrimary, fontFeatures: const [FontFeature.tabularFigures()])),
        ]),
      );
}
