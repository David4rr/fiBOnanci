import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../core/l10n/locale_notifier.dart';
import '../../../domain/services/financial_health_service.dart';
import 'health_audit_animations.dart';
import 'health_audit_palette.dart';

/// Proportional 30 · 25 · 25 · 20 weight ribbon showing earned vs missing points.
class HealthScoreRibbon extends StatelessWidget {
  final FinancialHealthReport report;
  final HealthAuditPalette palette;
  final HealthPillarKind activePillar;
  final HealthPillarKind? selectedPillar;
  final ValueChanged<HealthPillarKind> onSelectPillar;

  const HealthScoreRibbon({
    super.key,
    required this.report,
    required this.palette,
    required this.activePillar,
    this.selectedPillar,
    required this.onSelectPillar,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppL10n.of(context);
    final useComma = Localizations.localeOf(context).languageCode == 'id';
    final missing = (100 - report.overallScore).clamp(0, 100);
    final gapLabel = missing == 0
        ? l10n.healthScoreFull
        : l10n.healthScoreMissing(missing.toString());

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Flexible(
              child: Text(
                l10n.healthScoreShareHeader,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.plusJakartaSans(fontSize: 11, fontWeight: FontWeight.w600, color: palette.textPrimary),
              ),
            ),
            const SizedBox(width: 8),
            Text(
              gapLabel,
              style: GoogleFonts.plusJakartaSans(
                fontSize: 10.5,
                fontWeight: FontWeight.w500,
                color: palette.textSubtle,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (int i = 0; i < HealthPillarKind.values.length; i++) ...[
              if (i > 0) const SizedBox(width: 6),
              Expanded(
                flex: HealthPillarKind.values[i].weightPercent,
                child: _RibbonSegment(
                  kind: HealthPillarKind.values[i],
                  index: i,
                  report: report,
                  palette: palette,
                  isActive: HealthPillarKind.values[i] == activePillar,
                  isDimmed: selectedPillar != null && selectedPillar != HealthPillarKind.values[i],
                  useComma: useComma,
                  onTap: () => onSelectPillar(HealthPillarKind.values[i]),
                ),
              ),
            ],
          ],
        ),
      ],
    );
  }
}

class _RibbonSegment extends StatelessWidget {
  final HealthPillarKind kind;
  final int index;
  final FinancialHealthReport report;
  final HealthAuditPalette palette;
  final bool isActive, isDimmed, useComma;
  final VoidCallback onTap;

  const _RibbonSegment({
    required this.kind, required this.index, required this.report, required this.palette,
    required this.isActive, required this.isDimmed, required this.useComma, required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppL10n.of(context);
    final score = kind.metricFrom(report).score;
    final fillRatio = score.isFinite ? (score / 100.0).clamp(0.0, 1.0) : 0.0;
    final earned = kind.earnedPoints(report);
    final col = palette.colorForScore(score, kind: kind);

    return GestureDetector(
      key: ValueKey('health_ribbon_${kind.name}'),
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: AnimatedOpacity(
        duration: healthAnimDuration(context, const Duration(milliseconds: 200)),
        opacity: isDimmed ? 0.25 : 1.0,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            HealthAnimatedBar(
              ratio: fillRatio, height: 15, borderRadius: 6, minVisibleRatio: 0.10,
              trackColor: palette.track, fillColor: col,
              duration: Duration(milliseconds: 520 + index * 70),
            ),
            const SizedBox(height: 6),
            AnimatedDefaultTextStyle(
              duration: const Duration(milliseconds: 200),
              style: GoogleFonts.plusJakartaSans(fontSize: 10.5, fontWeight: FontWeight.w700, color: isActive ? palette.textPrimary : palette.textMuted, fontFeatures: const [FontFeature.tabularFigures()]),
              child: Text('+${formatHealthPoints(earned, useComma: useComma)}', maxLines: 1),
            ),
            AnimatedDefaultTextStyle(
              duration: const Duration(milliseconds: 200),
              style: GoogleFonts.plusJakartaSans(fontSize: 9.5, fontWeight: isActive ? FontWeight.w700 : FontWeight.w500, color: isActive ? palette.textMuted : palette.textSubtle),
              child: Text(kind.shortLabel(l10n), maxLines: 1, overflow: TextOverflow.ellipsis),
            ),
            const SizedBox(height: 4),
            AnimatedContainer(
              duration: healthAnimDuration(context, const Duration(milliseconds: 220)),
              curve: Curves.easeOutCubic,
              width: isActive ? 16 : 0,
              height: 2.5,
              decoration: BoxDecoration(color: col, borderRadius: BorderRadius.circular(2)),
            ),
          ],
        ),
      ),
    );
  }
}
