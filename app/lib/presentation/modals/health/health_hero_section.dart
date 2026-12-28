import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../core/l10n/locale_notifier.dart';
import '../../../domain/services/financial_health_service.dart';
import '../../widgets/common/common_widgets.dart';
import 'financial_health_l10n.dart';
import 'health_audit_animations.dart';
import 'health_audit_painters.dart';
import 'health_audit_palette.dart';

/// Asymmetric magazine hero where tapping any orbital ring highlights it
/// and swaps the hero readout in-place (matching CategoryDonutChart).
class HealthHeroSection extends StatelessWidget {
  final FinancialHealthReport report;
  final HealthAuditPalette palette;
  final HealthPillarKind? selectedPillar;
  final ValueChanged<HealthPillarKind?>? onSelectPillar;

  const HealthHeroSection({
    super.key,
    required this.report,
    required this.palette,
    this.selectedPillar,
    this.onSelectPillar,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppL10n.of(context);
    final useComma = Localizations.localeOf(context).languageCode == 'id';
    final sel = selectedPillar;
    final selIdx = sel == null ? null : HealthPillarKind.values.indexOf(sel);
    final selMetric = sel?.metricFrom(report);
    final selScore = selMetric?.score.isFinite == true ? selMetric!.score : 0.0;
    final selCol = sel == null ? null : palette.colorForScore(selScore, kind: sel);
    final selTextCol = sel == null ? null : palette.textColorForScore(selScore, kind: sel);
    final overallCol = report.overallScore >= 70 ? palette.limeText : (report.overallScore >= 50 ? palette.amberText : palette.coralText);
    final accentCol = selTextCol ?? overallCol;
    final targetScore = sel == null ? report.overallScore.toDouble() : selScore;
    final statusLabel = sel == null
        ? FinancialHealthL10n.tierLabel(l10n, report.tier)
        : '+${formatHealthPoints(sel.earnedPoints(report), useComma: useComma)}';
    final unitLabel = sel == null ? '/ 100' : '/ ${sel.weightPercent}';
    final headline = sel != null && selMetric != null
        ? '${selMetric.displayValue} · ${selMetric.benchmark}'
        : switch (report.tier) {
            HealthTier.excellent => l10n.healthAliveHeadlineExcellent,
            HealthTier.good => l10n.healthAliveHeadlineGood,
            HealthTier.caution => l10n.healthAliveHeadlineCaution,
            HealthTier.deficit => l10n.healthAliveHeadlineDeficit,
          };

    final rings = HealthPillarKind.values.map((kind) {
      final score = kind.metricFrom(report).score;
      return HealthOrbitalRingData(
        progress: score.isFinite ? (score / 100.0).clamp(0.0, 1.0) : 0.0,
        color: palette.colorForScore(score, kind: kind),
      );
    }).toList();

    return SizedBox(
      height: 186,
      child: Stack(
        children: [
          Positioned(
            right: 0,
            top: 0,
            bottom: 0,
            width: 118,
            child: GestureDetector(
              key: const ValueKey('health_orbital_tap'),
              behavior: HitTestBehavior.opaque,
              onTapDown: (details) {
                final hit = HealthOrbitalPainter.hitTestRing(details.localPosition, const Size(118, 186), rings.length);
                HapticFeedback.selectionClick();
                if (hit == null) {
                  onSelectPillar?.call(null);
                  return;
                }
                final kind = HealthPillarKind.values[hit];
                onSelectPillar?.call(selectedPillar == kind ? null : kind);
              },
              child: TweenAnimationBuilder<double>(
                tween: Tween<double>(begin: 0.0, end: 1.0),
                duration: healthAnimDuration(context, const Duration(milliseconds: 820)),
                builder: (_, t, _) {
                  final animatedRings = [
                    for (int i = 0; i < rings.length; i++)
                      HealthOrbitalRingData(
                        progress: rings[i].progress * Curves.easeOutCubic.transform(((t - i * 0.09) / 0.73).clamp(0.0, 1.0)),
                        color: rings[i].color,
                      ),
                  ];
                  return CustomPaint(
                    painter: HealthOrbitalPainter(
                      rings: animatedRings,
                      trackColor: palette.track,
                      coreDotColor: (selCol ?? overallCol).withValues(alpha: t.clamp(0.0, 1.0)),
                      selectedIndex: selIdx,
                    ),
                  );
                },
              ),
            ),
          ),
          Positioned.fill(
            right: 118,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: sel == null ? null : () => onSelectPillar?.call(null),
              child: Padding(
                padding: const EdgeInsets.only(left: 24, right: 6, top: 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    AnimatedSize(
                      duration: healthAnimDuration(context, const Duration(milliseconds: 180)),
                      curve: Curves.easeOutCubic,
                      alignment: Alignment.bottomLeft,
                      child: sel != null
                          ? Padding(
                              key: ValueKey('health_hero_sel_${sel.name}'),
                              padding: const EdgeInsets.only(bottom: 4),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Container(width: 7, height: 7, decoration: BoxDecoration(color: selCol, shape: BoxShape.circle)),
                                  const SizedBox(width: 6),
                                  Flexible(
                                    child: Text(
                                      sel.shortLabel(l10n),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: GoogleFonts.plusJakartaSans(fontSize: 12, fontWeight: FontWeight.w700, color: palette.textMuted),
                                    ),
                                  ),
                                ],
                              ),
                            )
                          : const SizedBox.shrink(),
                    ),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          AnimatedCountingText(
                            value: targetScore,
                            formatter: (v) => '${v.round()}',
                            respectPrivacyMask: false,
                            duration: const Duration(milliseconds: 480),
                            style: GoogleFonts.plusJakartaSans(fontSize: 90, fontWeight: FontWeight.w800, color: palette.textPrimary, letterSpacing: -4.2, height: 0.94, fontFeatures: const [FontFeature.tabularFigures()]),
                          ),
                          const SizedBox(width: 10),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(statusLabel, style: GoogleFonts.plusJakartaSans(fontSize: 14.5, fontWeight: FontWeight.w800, color: accentCol, letterSpacing: -0.2, fontFeatures: const [FontFeature.tabularFigures()])),
                              const SizedBox(height: 2),
                              Text(unitLabel, style: GoogleFonts.plusJakartaSans(fontSize: 13.5, fontWeight: FontWeight.w600, color: palette.textSubtle, fontFeatures: const [FontFeature.tabularFigures()])),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    Text(headline, maxLines: 2, overflow: TextOverflow.ellipsis, style: GoogleFonts.plusJakartaSans(fontSize: 13, fontWeight: FontWeight.w500, color: sel == null ? palette.textMuted : accentCol, height: 1.38, fontFeatures: const [FontFeature.tabularFigures()])),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
