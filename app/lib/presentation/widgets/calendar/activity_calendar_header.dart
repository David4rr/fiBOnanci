import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../domain/services/cashflow_calendar_service.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_typography.dart';
import 'activity_calendar_streak_strip.dart';
import 'duolingo_animated_flame.dart';

class ActivityCalendarMonthNavigator extends StatelessWidget {
  final PageController controller;
  final DateTime anchorMonth;
  final int centerIndex;
  final int totalMonths;
  final int selectedIndex;
  final ValueChanged<int> onPageChanged;

  const ActivityCalendarMonthNavigator({
    super.key,
    required this.controller,
    required this.anchorMonth,
    required this.centerIndex,
    required this.totalMonths,
    required this.selectedIndex,
    required this.onPageChanged,
  });

  @override
  Widget build(BuildContext context) {
    final accent = AppColors.textAccent;
    return SizedBox(
      height: 40,
      child: PageView.builder(
        controller: controller,
        itemCount: totalMonths,
        onPageChanged: onPageChanged,
        physics: const BouncingScrollPhysics(),
        itemBuilder: (context, index) {
          final isSelected = index == selectedIndex;
          final date = DateTime(anchorMonth.year, anchorMonth.month + (index - centerIndex));
          final label = DateFormat('MMM yyyy', 'id_ID').format(date);
          return GestureDetector(
            onTap: () {
              if (!isSelected) {
                controller.animateToPage(
                  index,
                  duration: const Duration(milliseconds: 260),
                  curve: Curves.easeOutCubic,
                );
              }
            },
            behavior: HitTestBehavior.opaque,
            child: Center(
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 200),
                curve: Curves.easeOutCubic,
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
                decoration: BoxDecoration(
                  color: isSelected ? accent.withValues(alpha: 0.14) : Colors.transparent,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                    color: isSelected ? accent.withValues(alpha: 0.5) : Colors.transparent,
                    width: 1.0,
                  ),
                ),
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: isSelected ? accent : AppColors.textMuted.withValues(alpha: 0.65),
                    fontSize: isSelected ? 13.5 : 12.5,
                    fontWeight: isSelected ? FontWeight.w800 : FontWeight.w600,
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

class ActivityCalendarStreakSummaryBar extends StatelessWidget {
  final MonthCashflowReport report;

  const ActivityCalendarStreakSummaryBar({super.key, required this.report});

  @override
  Widget build(BuildContext context) {
    final hasStreak = report.currentStreak > 0;
    final accent = AppColors.textAccent;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 6),
          child: Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                DuolingoAnimatedFlame(
                  size: 38,
                  isLit: hasStreak,
                ),
                const SizedBox(height: 6),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 5),
                  decoration: BoxDecoration(
                    color: hasStreak ? accent.withValues(alpha: 0.14) : AppColors.surfaceSubtle,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: hasStreak ? accent.withValues(alpha: 0.45) : AppColors.canvasBorderSubtle,
                      width: 1.0,
                    ),
                  ),
                  child: Text(
                    '${report.currentStreak} Streak',
                    textAlign: TextAlign.center,
                    style: AppTypography.tabularFigures.copyWith(
                      color: hasStreak ? accent : AppColors.textMuted,
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                      letterSpacing: -0.2,
                    ),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Streak Hemat',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: hasStreak ? accent : AppColors.textSubtle,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.2,
                  ),
                ),
              ],
            ),
          ),
        ),
        if (report.currentWeekStreak.isNotEmpty)
          ActivityCalendarStreakStrip(weekDays: report.currentWeekStreak),
      ],
    );
  }
}

class ActivityCalendarWeekdayHeader extends StatelessWidget {
  const ActivityCalendarWeekdayHeader({super.key});

  @override
  Widget build(BuildContext context) {
    const weekdays = ['SEN', 'SEL', 'RAB', 'KAM', 'JUM', 'SAB', 'MIN'];
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: List.generate(7, (i) {
          final isWeekend = i >= 5;
          return Expanded(
            child: Center(
              child: Text(
                weekdays[i],
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w700,
                  color: isWeekend ? AppColors.neoCoral : AppColors.textSubtle,
                ),
              ),
            ),
          );
        }),
      ),
    );
  }
}
