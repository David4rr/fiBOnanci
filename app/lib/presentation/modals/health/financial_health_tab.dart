import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../core/l10n/locale_notifier.dart';
import '../../../domain/services/financial_health_service.dart';
import '../../theme/app_colors.dart';
import '../../widgets/common/status_bar_blur_scroll_host.dart';
import 'financial_health_l10n.dart';
import 'financial_health_pillar_card.dart';
import 'financial_health_score_card.dart';

class FinancialHealthTab extends StatelessWidget {
  final FinancialHealthReport report;
  final ScrollController? scrollController;
  final EdgeInsetsGeometry? padding;

  const FinancialHealthTab({
    super.key,
    required this.report,
    this.scrollController,
    this.padding,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppL10n.of(context);
    final r = FinancialHealthL10n.localize(context, report);
    final pillars = [r.emergencyRunway, r.fixedCommitment, r.savingsMargin, r.spendPacing];
    final seen = <String>{};
    final mergedRecommendations = <String>[
      for (final p in pillars)
        if (p.allocationRecommendation != null && p.allocationRecommendation!.trim().isNotEmpty && seen.add(p.allocationRecommendation!.trim()))
          p.allocationRecommendation!.trim(),
      for (final rec in r.recommendations)
        if (rec.trim().isNotEmpty && seen.add(rec.trim())) rec.trim(),
    ];

    return ListView(
      controller: scrollController,
      physics: const BouncingScrollPhysics(),
      padding: padding ?? EdgeInsets.fromLTRB(24, 12 + FloatingTopBarInset.topOf(context), 24, 40),
      children: [
        FinancialHealthScoreCard(report: r),
        const SizedBox(height: 24),
        Text(
          l10n.healthFourPillars,
          style: GoogleFonts.plusJakartaSans(
            fontSize: 11,
            fontWeight: FontWeight.w700,
            color: AppColors.textSubtle,
            letterSpacing: 0.8,
          ),
        ),
        const SizedBox(height: 8),
        for (final p in pillars) FinancialHealthPillarCard(metric: p),
        const SizedBox(height: 20),
        Container(height: 1, color: AppColors.surfaceSubtle),
        const SizedBox(height: 20),
        FinancialHealthRecommendationsSection(
          recommendations: mergedRecommendations,
        ),
      ],
    );
  }
}
