import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../core/formatters/app_currency.dart';
import '../../../core/l10n/locale_notifier.dart';
import '../../../domain/services/financial_health_service.dart';
import '../../../domain/services/safe_to_spend_service.dart';
import 'health_audit_animations.dart';
import 'health_audit_palette.dart';
import 'health_cardless_cells.dart';

/// Cardless asymmetric showcase for the 3 non-spotlight pillars.
class HealthCardlessMetrics extends StatelessWidget {
  final FinancialHealthReport report;
  final HealthPillarKind activePillar;
  final SafeToSpendMetrics? metrics;
  final HealthAuditPalette palette;
  final ValueChanged<HealthPillarKind> onSelectPillar;

  const HealthCardlessMetrics({
    super.key,
    required this.report,
    required this.activePillar,
    required this.metrics,
    required this.palette,
    required this.onSelectPillar,
  });

  @override
  Widget build(BuildContext context) {
    final others = HealthPillarKind.values.where((k) => k != activePillar).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(child: _buildPairCell(context, others[0])),
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 14),
                child: Container(width: 1, color: palette.hairline),
              ),
              Expanded(child: _buildPairCell(context, others[1])),
            ],
          ),
        ),
        const SizedBox(height: 18),
        Container(height: 1, color: palette.hairline),
        const SizedBox(height: 14),
        _buildBottomRow(context, others[2]),
      ],
    );
  }

  Widget _buildPairCell(BuildContext context, HealthPillarKind kind) {
    final l10n = AppL10n.of(context);
    final m = kind.metricFrom(report);
    final col = palette.colorForScore(m.score, kind: kind);
    final textCol = palette.textColorForScore(m.score, kind: kind);

    return GestureDetector(
      key: ValueKey('health_metric_${kind.name}'),
      behavior: HitTestBehavior.opaque,
      onTap: () => onSelectPillar(kind),
      child: switch (kind) {
        HealthPillarKind.commitment => HealthCommitmentDialCell(
          metric: m,
          title: l10n.healthBillsCardTitle,
          note: m.isHealthy ? l10n.healthBillsSafeNote : l10n.healthBillsHighNote,
          fillColor: col,
          textColor: textCol,
          palette: palette,
        ),
        HealthPillarKind.savings => HealthSavingsSteppedCell(
          metric: m,
          title: l10n.healthSavingsCardTitle,
          note: m.isHealthy ? l10n.healthSavingsOkNote : l10n.healthSavingsLowNote,
          minLabel: l10n.healthMin20Tag,
          fillColor: col,
          textColor: textCol,
          palette: palette,
        ),
        _ => HealthCompactMiniCell(
          metric: m,
          title: kind.shortLabel(l10n),
          fillColor: col,
          textColor: textCol,
          palette: palette,
        ),
      },
    );
  }

  Widget _buildBottomRow(BuildContext context, HealthPillarKind kind) {
    final l10n = AppL10n.of(context);
    final fmt = AppCurrency.of(context);
    final m = kind.metricFrom(report);
    final col = palette.colorForScore(m.score, kind: kind);
    final textCol = palette.textColorForScore(m.score, kind: kind);
    final now = DateTime.now();
    final lastDay = DateTime(now.year, now.month + 1, 0).day;
    final daysRemaining = (metrics?.daysRemainingInMonth ?? (lastDay - now.day + 1)).clamp(0, lastDay);
    final elapsedDays = (lastDay - daysRemaining + 1).clamp(1, lastDay);
    final dayProgress = (elapsedDays / lastDay).clamp(0.06, 1.0);
    final subtitle = kind == HealthPillarKind.pacing
        ? ((metrics != null && m.displayValue.trim() != '—')
            ? l10n.healthPacingSub(fmt.format(metrics!.safeToSpendDaily), daysRemaining)
            : l10n.healthPacingNoData)
        : m.benchmark;

    return GestureDetector(
      key: ValueKey('health_metric_${kind.name}'),
      behavior: HitTestBehavior.opaque,
      onTap: () => onSelectPillar(kind),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(kind == HealthPillarKind.pacing ? l10n.healthPacingCardTitle : kind.shortLabel(l10n), style: GoogleFonts.plusJakartaSans(fontSize: 13, fontWeight: FontWeight.w700, color: palette.textPrimary)),
                    const SizedBox(height: 2),
                    Text(subtitle, maxLines: 1, overflow: TextOverflow.ellipsis, style: GoogleFonts.plusJakartaSans(fontSize: 10.5, fontWeight: FontWeight.w400, color: palette.textSubtle, fontFeatures: const [FontFeature.tabularFigures()])),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Text(m.displayValue, style: GoogleFonts.plusJakartaSans(fontSize: 16.5, fontWeight: FontWeight.w800, color: textCol, fontFeatures: const [FontFeature.tabularFigures()])),
              const SizedBox(width: 2),
              Icon(Icons.chevron_right_rounded, size: 17, color: palette.textSubtle),
            ],
          ),
          const SizedBox(height: 14),
          LayoutBuilder(
            builder: (_, constraints) {
              final trackW = constraints.maxWidth;
              return TweenAnimationBuilder<double>(
                tween: Tween<double>(begin: 0.0, end: dayProgress),
                duration: healthAnimDuration(context, const Duration(milliseconds: 680)),
                curve: Curves.easeOutCubic,
                builder: (_, animProgress, _) {
                  final dotX = (trackW * animProgress).clamp(8.0, trackW - 8.0);
                  return Column(
                    children: [
                      SizedBox(
                        height: 16,
                        child: Stack(
                          alignment: Alignment.centerLeft,
                          children: [
                            Container(height: 6, width: double.infinity, decoration: BoxDecoration(color: palette.track, borderRadius: BorderRadius.circular(3))),
                            Container(height: 6, width: dotX, decoration: BoxDecoration(color: col, borderRadius: BorderRadius.circular(3))),
                            Positioned(
                              left: dotX - 7.5,
                              child: Container(
                                width: 15,
                                height: 15,
                                decoration: BoxDecoration(shape: BoxShape.circle, color: palette.bg, border: Border.all(color: col, width: 2.4)),
                                child: Center(child: Container(width: 5.2, height: 5.2, decoration: BoxDecoration(shape: BoxShape.circle, color: palette.textPrimary))),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 4),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(l10n.healthDayStart, style: GoogleFonts.plusJakartaSans(fontSize: 9, fontWeight: FontWeight.w500, color: palette.textSubtle)),
                          Text(l10n.healthDayNow, style: GoogleFonts.plusJakartaSans(fontSize: 9, fontWeight: FontWeight.w700, color: palette.textMuted)),
                          Text(l10n.healthDayEnd(lastDay), style: GoogleFonts.plusJakartaSans(fontSize: 9, fontWeight: FontWeight.w500, color: palette.textSubtle)),
                        ],
                      ),
                    ],
                  );
                },
              );
            },
          ),
        ],
      ),
    );
  }
}
