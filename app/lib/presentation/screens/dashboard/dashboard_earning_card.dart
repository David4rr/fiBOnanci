import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';

import '../../../core/l10n/locale_notifier.dart';
import '../../../domain/services/dashboard_cashflow_insight_service.dart';
import '../../theme/app_colors.dart';
import '../../widgets/common/common_widgets.dart';
import 'dashboard_card_shared.dart';

/// Clean solid Neo-Chartreuse Earning card with hero figure, delta badge, and flat progress bar.
class EarningCarouselCard extends StatelessWidget {
  final DashboardCashflowInsight insight;
  final NumberFormat fmt;
  final bool isBalanceHidden;
  final VoidCallback? onTapMore;

  const EarningCarouselCard({
    super.key,
    required this.insight,
    required this.fmt,
    required this.isBalanceHidden,
    this.onTapMore,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppL10n.of(context);
    final valueText = insight.earning > 0 ? '+${fmt.format(insight.earning)}' : fmt.format(0);
    final delta = insight.earningDeltaPercent;
    final goalLabel = insight.hasIncomeGoal
        ? (isBalanceHidden
            ? l10n.dashboardGoalLabel
            : '${l10n.dashboardGoalLabel} ${compactCardAmount(insight.monthlyIncomeTarget!, fmt)}')
        : l10n.dashboardNetFlowLabel;
    final goalValue = insight.hasIncomeGoal
        ? '${(insight.earningGoalProgress * 100).round()}%'
        : '${insight.net > 0 ? '+' : ''}${compactCardAmount(insight.net, fmt)}';
    const ink = AppColors.textDarkPrimary;
    const mutedInk = AppColors.textDarkSecondary;
    final heroStyle = GoogleFonts.plusJakartaSans(
      fontSize: 21,
      fontWeight: FontWeight.w800,
      color: ink,
      letterSpacing: -0.7,
      fontFeatures: const [FontFeature.tabularFigures()],
    );

    return GestureDetector(
      key: const Key('dashboard_card_earning'),
      behavior: HitTestBehavior.opaque,
      onTap: onTapMore,
      child: Container(
        padding: const EdgeInsets.fromLTRB(14, 13, 14, 13),
        decoration: BoxDecoration(
          color: AppColors.palette.neoChartreuse,
          borderRadius: BorderRadius.circular(22),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.trending_up_rounded, size: 15, color: ink),
                const SizedBox(width: 5),
                Expanded(
                  child: Text(
                    l10n.dashboardCardEarning,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.plusJakartaSans(fontSize: 12, fontWeight: FontWeight.w700, color: mutedInk),
                  ),
                ),
                if (delta != null && delta.abs() >= 1)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(
                      color: ink.withValues(alpha: 0.11),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      '${delta > 0 ? '+' : ''}${delta.round()}%',
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                        color: ink,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 8),
            Semantics(
              identifier: 'dashboard_cashflow_income',
              container: true,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: isBalanceHidden
                    ? PeekableBalanceText(
                        key: const Key('inline_cashflow_in'),
                        text: valueText,
                        isHidden: true,
                        style: heroStyle,
                        iconSize: 16,
                      )
                    : Text(valueText, key: const Key('inline_cashflow_in'), maxLines: 1, style: heroStyle),
              ),
            ),
            const Spacer(),
            Row(
              children: [
                Expanded(
                  child: Text(
                    goalLabel,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.plusJakartaSans(fontSize: 10.5, fontWeight: FontWeight.w600, color: mutedInk),
                  ),
                ),
                const SizedBox(width: 6),
                Text(
                  isBalanceHidden ? '••••' : goalValue,
                  maxLines: 1,
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w800,
                    color: ink,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 6),
            _FlatProgressBar(progress: insight.earningGoalProgress),
          ],
        ),
      ),
    );
  }
}

class _FlatProgressBar extends StatelessWidget {
  final double progress;
  const _FlatProgressBar({required this.progress});

  @override
  Widget build(BuildContext context) {
    final pct = progress.clamp(0.0, 1.0);
    return ClipRRect(
      borderRadius: BorderRadius.circular(999),
      child: SizedBox(
        height: 5,
        width: double.infinity,
        child: ColoredBox(
          color: AppColors.textDarkPrimary.withValues(alpha: 0.14),
          child: FractionallySizedBox(
            alignment: Alignment.centerLeft,
            widthFactor: pct > 0 ? pct.clamp(0.06, 1.0) : 0.0,
            child: const ColoredBox(color: AppColors.textDarkPrimary),
          ),
        ),
      ),
    );
  }
}
