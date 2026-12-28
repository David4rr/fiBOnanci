import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../core/formatters/app_currency.dart';
import '../../../core/l10n/locale_notifier.dart';
import '../../../domain/services/financial_health_service.dart';
import '../../widgets/folder_tab_card.dart';
import 'health_audit_painters.dart';
import 'health_audit_palette.dart';
import 'health_spotlight_parts.dart';

/// The single tactile Neo-Pastel Folder-Tab spotlight surface that expands in-place.
class HealthSpotlightSlab extends StatelessWidget {
  final FinancialHealthReport report;
  final HealthPillarKind kind;
  final bool expanded, hasEmergencyPocket;
  final HealthAuditPalette palette;
  final VoidCallback onToggleExpand, onPrimaryAction;

  const HealthSpotlightSlab({
    super.key,
    required this.report,
    required this.kind,
    required this.expanded,
    required this.hasEmergencyPocket,
    required this.palette,
    required this.onToggleExpand,
    required this.onPrimaryAction,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppL10n.of(context);
    final fmt = AppCurrency.of(context);
    final useComma = Localizations.localeOf(context).languageCode == 'id';
    final m = kind.metricFrom(report);
    final score = m.score.isFinite ? m.score.clamp(0.0, 100.0) : 0.0;
    final earned = kind.earnedPoints(report);
    final missing = kind.missingPoints(report);
    final projected = kind.projectedTotal(report);
    final shortName = kind.shortLabel(l10n);
    final hasData = m.displayValue.trim() != '—';
    final tabText = expanded
        ? l10n.healthTabWeightTag(shortName, kind.weightPercent)
        : (score < 50 ? l10n.healthTabCriticalTag(shortName) : l10n.healthTabFocusTag(shortName));
    final ctaLabel = HealthSpotlightHelpers.ctaLabel(l10n, kind, expanded: expanded, hasEmergencyPocket: hasEmergencyPocket);
    final (bigNum, unit) = HealthSpotlightHelpers.splitDisplay(l10n, kind, m.displayValue, useComma);
    final fillRatio = HealthSpotlightHelpers.progressRatio(kind, m, hasData);
    final impactText = missing < 0.05 ? l10n.healthImpactOptimal(kind.weightPercent) : l10n.healthImpactCollapsed(report.overallScore, projected);
    final (curLabel, tgtLabel) = HealthSpotlightHelpers.nominalLabels(l10n, kind);
    final clipper = FolderTabClipper(tabWidthFactor: expanded ? 0.64 : 0.58, cornerRadius: expanded ? 24.0 : 22.0, stepDepth: 26.0);

    return GestureDetector(
      key: ValueKey('health_spotlight_slab_${kind.name}'),
      onTap: onToggleExpand,
      child: ClipPath(
        clipper: clipper,
        child: Container(
          color: palette.slab,
          child: CustomPaint(
            painter: HealthSlabArcWatermarkPainter(
              inkColor: palette.slabInk,
              radii: expanded ? const [100.0, 140.0] : const [76.0, 108.0],
              centerYFactor: expanded ? 0.34 : 0.56,
              opacity: expanded ? 0.10 : 0.12,
            ),
            child: AnimatedSize(
              duration: const Duration(milliseconds: 280),
              curve: Curves.easeOutCubic,
              alignment: Alignment.topCenter,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 6, 20, 18),
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 220),
                  switchInCurve: Curves.easeOutCubic,
                  switchOutCurve: Curves.easeInCubic,
                  transitionBuilder: (child, anim) => FadeTransition(
                    opacity: anim,
                    child: child,
                  ),
                  child: Column(
                    key: ValueKey('${kind.name}_$expanded'),
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                    FractionallySizedBox(
                      widthFactor: expanded ? 0.56 : 0.51,
                      child: SizedBox(
                        height: 20,
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: Text(tabText, maxLines: 1, overflow: TextOverflow.ellipsis, style: GoogleFonts.plusJakartaSans(fontSize: 10.5, fontWeight: FontWeight.w700, color: palette.slabInk)),
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.baseline,
                            textBaseline: TextBaseline.alphabetic,
                            children: [
                              Flexible(
                                child: Text(bigNum, maxLines: 1, overflow: TextOverflow.ellipsis, style: GoogleFonts.plusJakartaSans(fontSize: expanded ? 42 : 36, fontWeight: FontWeight.w800, color: palette.slabInk, letterSpacing: -1.4, height: 1.0, fontFeatures: const [FontFeature.tabularFigures()])),
                              ),
                              if (unit.isNotEmpty) ...[
                                const SizedBox(width: 6),
                                Text(unit, style: GoogleFonts.plusJakartaSans(fontSize: 14, fontWeight: FontWeight.w700, color: palette.slabSub)),
                              ],
                            ],
                          ),
                        ),
                        Row(mainAxisSize: MainAxisSize.min, children: [
                          Text(expanded ? l10n.healthCloseLabel : l10n.healthDetailLabel, style: GoogleFonts.plusJakartaSans(fontSize: 10.5, fontWeight: FontWeight.w700, color: palette.slabSub)),
                          const SizedBox(width: 2),
                          AnimatedRotation(turns: expanded ? 0.5 : 0.0, duration: const Duration(milliseconds: 220), child: Icon(Icons.keyboard_arrow_down_rounded, size: 17, color: palette.slabSub)),
                        ]),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      hasData ? (m.allocationRecommendation ?? m.description) : l10n.healthInsufficientData,
                      maxLines: expanded ? 3 : 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.plusJakartaSans(fontSize: 11.2, fontWeight: expanded ? FontWeight.w600 : FontWeight.w500, color: expanded ? palette.slabInk : palette.slabSub, height: 1.35, fontFeatures: const [FontFeature.tabularFigures()]),
                    ),
                    if (!expanded) ...[
                      const SizedBox(height: 12),
                      Row(children: [
                        Expanded(
                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                            HealthSlabProgressBar(ratio: fillRatio, height: 6.5, track: palette.slabTrack, fill: palette.slabInk, showTargetTick: false),
                            const SizedBox(height: 5),
                            Text(impactText, maxLines: 1, overflow: TextOverflow.ellipsis, style: GoogleFonts.plusJakartaSans(fontSize: 9.8, fontWeight: FontWeight.w700, color: palette.slabInk, fontFeatures: const [FontFeature.tabularFigures()])),
                          ]),
                        ),
                        const SizedBox(width: 14),
                        HealthSlabCtaPill(label: ctaLabel, bg: palette.slabInk, fg: palette.slab, onTap: onPrimaryAction),
                      ]),
                    ] else ...[
                      const SizedBox(height: 14),
                      if (m.currentNominal != null && m.targetNominal != null && m.targetNominal! > 0) ...[
                        Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                          Expanded(child: HealthSlabNominalStat(label: curLabel, value: fmt.format(m.currentNominal!), labelColor: palette.slabSub, valueColor: palette.slabInk, alignEnd: false)),
                          const SizedBox(width: 12),
                          Expanded(child: HealthSlabNominalStat(label: tgtLabel, value: fmt.format(m.targetNominal!), labelColor: palette.slabSub, valueColor: palette.slabSub, alignEnd: true)),
                        ]),
                        const SizedBox(height: 8),
                        HealthSlabProgressBar(ratio: fillRatio, height: 10.0, track: palette.slabTrack, fill: palette.slabInk, showTargetTick: true),
                        const SizedBox(height: 12),
                      ],
                      Container(height: 1, color: palette.slabInk.withValues(alpha: 0.14)),
                      const SizedBox(height: 9),
                      Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                        Flexible(child: Text(l10n.healthMathRow(score.round(), kind.weightPercent, formatHealthPoints(earned, useComma: useComma)), style: GoogleFonts.plusJakartaSans(fontSize: 10.5, fontWeight: FontWeight.w600, color: palette.slabSub, fontFeatures: const [FontFeature.tabularFigures()]))),
                        const SizedBox(width: 8),
                        Text(missing < 0.05 ? '+${kind.weightPercent}' : l10n.healthImpactJump(report.overallScore, projected, formatHealthPoints(missing, useComma: useComma)), style: GoogleFonts.plusJakartaSans(fontSize: 10.5, fontWeight: FontWeight.w800, color: palette.slabInk, fontFeatures: const [FontFeature.tabularFigures()])),
                      ]),
                      const SizedBox(height: 14),
                      HealthSlabCtaPill(label: ctaLabel, bg: palette.slabInk, fg: palette.slab, onTap: onPrimaryAction, wide: true),
                    ],
                  ],
                ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
