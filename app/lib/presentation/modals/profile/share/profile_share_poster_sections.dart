import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../../core/formatters/app_currency.dart';
import '../../../../core/l10n/locale_notifier.dart';
import '../../../../domain/services/financial_health_service.dart';
import 'profile_share_theme.dart';

/// Minimalist Swiss-editorial typography sections for [ProfileSharePoster].
class ProfileSharePosterSections {
  ProfileSharePosterSections._();

  static Widget buildHeroScore({
    required BuildContext context,
    required ProfileSharePalette palette,
    required FinancialHealthReport report,
    required int streakDays,
  }) {
    final l10n = AppL10n.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              l10n.profileShareHealthLabel,
              style: GoogleFonts.plusJakartaSans(
                fontSize: 9.5,
                fontWeight: FontWeight.w700,
                letterSpacing: 1.2,
                color: palette.textSecondary,
              ),
            ),
            const SizedBox(height: 6),
            Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Text(
                  '${report.overallScore}',
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 48,
                    fontWeight: FontWeight.w800,
                    height: 0.92,
                    letterSpacing: -2.2,
                    color: palette.textPrimary,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
                const SizedBox(width: 4),
                Text(
                  '/100',
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w600,
                    color: palette.textSecondary,
                  ),
                ),
              ],
            ),
          ],
        ),
        const Spacer(),
        Column(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Text(
              report.tierLabel.toUpperCase(),
              style: GoogleFonts.plusJakartaSans(
                fontSize: 12.5,
                fontWeight: FontWeight.w800,
                letterSpacing: 1.0,
                color: palette.wordmarkAccent,
              ),
            ),
            if (streakDays > 0) ...[
              const SizedBox(height: 4),
              Text(
                '🔥 ${l10n.profileShareStreakDays(streakDays)}',
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 0.4,
                  color: palette.textSecondary,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ],
        ),
      ],
    );
  }

  static Widget buildTickerStrip({
    required BuildContext context,
    required ProfileSharePalette palette,
    required FinancialHealthReport report,
    required double totalBalance,
    required double safeMonthly,
    required String currencyCode,
    required bool hideBalances,
  }) {
    final l10n = AppL10n.of(context);
    final cols = hideBalances
        ? [
            (l10n.profileShareSavingCol, report.savingsMargin.displayValue),
            (l10n.profileShareCommitmentCol, report.fixedCommitment.displayValue),
            (l10n.profileShareRunwayCol, report.emergencyRunway.displayValue),
          ]
        : [
            (l10n.profileShareBalanceCol, AppCurrency.formatCompact(totalBalance, currencyCode)),
            (l10n.profileShareSafeCol, AppCurrency.formatCompact(safeMonthly, currencyCode)),
            (l10n.profileShareSavingCol, report.savingsMargin.displayValue),
          ];

    return Row(
      children: [
        for (int i = 0; i < cols.length; i++) ...[
          if (i > 0)
            Container(
              width: 1,
              height: 24,
              margin: const EdgeInsets.symmetric(horizontal: 12),
              color: palette.hairline,
            ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  cols[i].$1,
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 8.5,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.9,
                    color: palette.textSecondary,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  cols[i].$2,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w800,
                    color: palette.textPrimary,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}
