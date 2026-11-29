import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';

import '../../../../bloc/finance/finance_state.dart';
import '../../../../core/formatters/app_currency.dart';
import '../../../../core/l10n/locale_notifier.dart';
import '../../../../data/database/app_database.dart';
import '../../../widgets/common/fibonanci_logo_mark.dart';
import 'profile_share_poster_sections.dart';
import 'profile_share_stock_chart.dart';
import 'profile_share_theme.dart';

/// Borderless, cardless 4:5 financial identity poster with stock-style
/// 30-day trajectory and minimal Swiss-editorial hierarchy.
class ProfileSharePoster extends StatelessWidget {
  final GlobalKey boundaryKey;
  final ProfileEntry profile;
  final FinanceState state;
  final ProfileShareTheme theme;
  final bool hideBalances;
  final int streakDays;

  const ProfileSharePoster({
    super.key,
    required this.boundaryKey,
    required this.profile,
    required this.state,
    required this.theme,
    required this.hideBalances,
    required this.streakDays,
  });

  @override
  Widget build(BuildContext context) {
    final p = ProfileSharePalette.of(theme);
    final l10n = AppL10n.of(context);
    final report = state.healthReport;
    final metrics = state.metrics;
    final monthTag = DateFormat('MMM yyyy', l10n.localeName).format(DateTime.now()).toUpperCase();
    final code = AppCurrency.codeOf(context);
    final points = ProfileShareStockChart.build30DayTrajectory(
      state.transactions,
      metrics.totalRealBalance,
    );

    return RepaintBoundary(
      key: boundaryKey,
      child: AspectRatio(
        aspectRatio: 4 / 5,
        child: Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: p.background,
            borderRadius: BorderRadius.circular(24),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildHeader(p),
              const SizedBox(height: 26),
              ProfileSharePosterSections.buildHeroScore(
                context: context,
                palette: p,
                report: report,
                streakDays: streakDays,
              ),
              Expanded(
                child: Center(
                  child: ProfileShareStockChart(
                    points: points,
                    lineColor: p.wordmarkAccent,
                    baselineColor: p.hairline,
                    height: 112,
                  ),
                ),
              ),
              Divider(height: 1, thickness: 1, color: p.hairline),
              const SizedBox(height: 16),
              ProfileSharePosterSections.buildTickerStrip(
                context: context,
                palette: p,
                report: report,
                totalBalance: metrics.totalRealBalance,
                safeMonthly: metrics.safeToSpendMonthly,
                currencyCode: code,
                hideBalances: hideBalances,
              ),
              const SizedBox(height: 18),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    monthTag,
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 9,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 1.1,
                      color: p.textSecondary,
                    ),
                  ),
                  Text(
                    'φ 1.618',
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 9,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 1.1,
                      color: p.textSecondary,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHeader(ProfileSharePalette p) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Row(
          children: [
            FibonanciLogoMark(size: 18, color: p.wordmarkAccent),
            const SizedBox(width: 8),
            RichText(
              text: TextSpan(
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 15,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.5,
                  color: p.textPrimary,
                ),
                children: [
                  const TextSpan(text: 'fi'),
                  TextSpan(text: 'BO', style: TextStyle(color: p.wordmarkAccent)),
                  const TextSpan(text: 'nanci'),
                ],
              ),
            ),
          ],
        ),
        Text(
          '@${profile.username}',
          style: GoogleFonts.plusJakartaSans(
            fontSize: 11,
            fontWeight: FontWeight.w600,
            color: p.textSecondary,
          ),
        ),
      ],
    );
  }
}
