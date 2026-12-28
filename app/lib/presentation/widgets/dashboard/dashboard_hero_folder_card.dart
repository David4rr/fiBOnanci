import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';

import '../../../core/l10n/locale_notifier.dart';
import '../../../domain/services/daily_pace_calculator.dart';
import '../../../domain/services/safe_to_spend_service.dart';
import '../../theme/app_colors.dart';
import '../common/common_widgets.dart';
import '../folder_tab_card.dart';
import 'dashboard_hero_components.dart';
import 'dashboard_v2_painters.dart';

/// V2 Hero Folder card uniting monthly Safe-to-Spend and today's daily quota
/// on one signature Neo-Chartreuse surface with Fibonacci golden-ratio linework.
class DashboardHeroFolderCard extends StatelessWidget {
  static const _clipper = FolderTabClipper(tabWidthFactor: 0.54, cornerRadius: 24.0, stepDepth: 28.0);

  final SafeToSpendMetrics metrics;
  final DailyPaceSnapshot pace;
  final NumberFormat currencyFormatter;
  final bool isBalanceHidden;
  final int streak;
  final VoidCallback onTapMonthly;
  final VoidCallback onTapDaily;

  const DashboardHeroFolderCard({
    super.key,
    required this.metrics,
    required this.pace,
    required this.currencyFormatter,
    required this.isBalanceHidden,
    required this.streak,
    required this.onTapMonthly,
    required this.onTapDaily,
  });

  String _fmt(double amount) => currencyFormatter.format(amount.isFinite ? amount : 0.0);

  Widget _buildMetric(double value, TextStyle style, {double iconSize = 16}) {
    if (isBalanceHidden) {
      return PeekableBalanceText(text: _fmt(value), isHidden: true, style: style, iconColor: AppColors.textDarkSecondary, iconSize: iconSize);
    }
    return AnimatedCountingText(
      value: value.isFinite ? value : 0.0,
      formatter: _fmt,
      animateOnMount: false,
      respectPrivacyMask: false,
      duration: const Duration(milliseconds: 380),
      style: style,
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppL10n.of(context);
    const ink = AppColors.textDarkPrimary;
    const mutedInk = Color(0xFF222630);
    final heroStyle = GoogleFonts.plusJakartaSans(
      fontSize: 31, fontWeight: FontWeight.w800, color: ink, letterSpacing: -1.1, height: 1.06,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    final dailyStyle = GoogleFonts.plusJakartaSans(
      fontSize: 12, fontWeight: FontWeight.w800, color: pace.isOverBudget ? const Color(0xFF7F1D1D) : ink,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    final limit = pace.dailyLimit.isFinite && pace.dailyLimit > 0 ? pace.dailyLimit : 0.0;
    final ratio = limit > 0 ? (pace.todayExpense / limit).clamp(0.0, 1.0) : 0.0;
    final hasSpentToday = pace.todayExpense > 0;
    final daysLeft = l10n.dashboardDaysLeftShort(metrics.daysRemainingInMonth);
    final rightMeta = hasSpentToday ? '${(ratio * 100).round()}%  ·  $daysLeft' : daysLeft;

    return RepaintBoundary(
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          ClipPath(
            clipper: _clipper,
            child: Container(
              width: double.infinity,
              color: AppColors.palette.neoChartreuse,
              child: CustomPaint(
                painter: const HeroPhiArcsPainter(inkColor: ink, clipper: _clipper),
                child: Stack(
                  children: [
                    const Positioned(
                      right: 26, top: 38,
                      child: IgnorePointer(child: Opacity(opacity: 0.06, child: FibonanciLogoMark(size: 42, color: ink))),
                    ),
                    Padding(
                      padding: const EdgeInsets.fromLTRB(18, 12, 18, 16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          GestureDetector(
                            key: const Key('dashboard_hero_monthly_tap'),
                            behavior: HitTestBehavior.opaque,
                            onTap: onTapMonthly,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Icon(Icons.shield_outlined, size: 13.5, color: ink),
                                    const SizedBox(width: 5),
                                    Flexible(
                                      child: Text(
                                        metrics.isAllWallets ? l10n.dashboardSafeMonthLabel : l10n.dashboardSafeMonthFiltered(metrics.selectedWalletsCount),
                                        maxLines: 1, overflow: TextOverflow.ellipsis,
                                        style: GoogleFonts.plusJakartaSans(fontSize: 11.5, fontWeight: FontWeight.w600, color: mutedInk),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 10),
                                Row(
                                  children: [
                                    Expanded(child: FittedBox(fit: BoxFit.scaleDown, alignment: Alignment.centerLeft, child: _buildMetric(metrics.safeToSpendMonthly, heroStyle))),
                                    const SizedBox(width: 8),
                                    Icon(Icons.info_outline, size: 15, color: mutedInk.withValues(alpha: 0.72)),
                                  ],
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 18),
                          GestureDetector(
                            key: const Key('dashboard_hero_daily_tap'),
                            behavior: HitTestBehavior.opaque,
                            onTap: onTapDaily,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Expanded(
                                      child: Wrap(
                                        spacing: 5, runSpacing: 2, crossAxisAlignment: WrapCrossAlignment.center,
                                        children: [
                                          Text(hasSpentToday ? l10n.dashboardDailyRemaining : l10n.dashboardDailyIntact, style: GoogleFonts.plusJakartaSans(fontSize: 11, fontWeight: FontWeight.w600, color: const Color(0xFF1E232B))),
                                          _buildMetric(pace.displayAmount, dailyStyle, iconSize: 12.5),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Text(rightMeta, maxLines: 1, style: GoogleFonts.plusJakartaSans(fontSize: 10.5, fontWeight: FontWeight.w600, color: const Color(0xFF2B3038), fontFeatures: const [FontFeature.tabularFigures()])),
                                  ],
                                ),
                                const SizedBox(height: 8),
                                DailyPaceTrack(ratio: ratio),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          if (streak > 0) Positioned(right: 2, top: 0, child: HeroStreakNotchBadge(label: l10n.dashboardStreakDays(streak))),
        ],
      ),
    );
  }
}
