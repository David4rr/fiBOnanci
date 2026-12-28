import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../domain/services/financial_health_service.dart';
import '../../../l10n/app_localizations.dart';
import 'health_audit_animations.dart';
import 'health_audit_palette.dart';

class HealthSpotlightHelpers {
  static String ctaLabel(AppLocalizations l10n, HealthPillarKind kind, {required bool expanded, required bool hasEmergencyPocket}) => switch (kind) {
    HealthPillarKind.emergency => expanded ? (hasEmergencyPocket ? l10n.healthCtaOpenEmergencyPocket : l10n.healthCtaCreatePocket) : l10n.healthCtaFillPocket,
    HealthPillarKind.commitment => l10n.healthCtaCheckBills,
    HealthPillarKind.savings => l10n.healthCtaOpenPockets,
    HealthPillarKind.pacing => l10n.healthCtaAdjustSafeSpend,
  };

  static (String, String) splitDisplay(AppLocalizations l10n, HealthPillarKind kind, String display, bool useComma) {
    final trimmed = display.trim();
    if (kind == HealthPillarKind.emergency && trimmed != '—') {
      final numPart = trimmed.split(' ').first;
      return (useComma ? numPart.replaceAll('.', ',') : numPart, l10n.healthMonthUnit);
    }
    return (trimmed, '');
  }

  static double progressRatio(HealthPillarKind kind, HealthPillarMetric m, bool hasData) {
    if (!hasData) return 0.0;
    if (kind == HealthPillarKind.emergency || kind == HealthPillarKind.savings) {
      final cur = m.currentNominal ?? 0;
      final tgt = m.targetNominal ?? 0;
      if (tgt > 0 && cur.isFinite) return (cur / tgt).clamp(0.0, 1.0);
    }
    return (m.score.isFinite ? m.score / 100.0 : 0.0).clamp(0.0, 1.0);
  }

  static (String, String) nominalLabels(AppLocalizations l10n, HealthPillarKind kind) => switch (kind) {
    HealthPillarKind.emergency => (l10n.healthCurrentBalanceLabel, l10n.healthTarget3Months),
    HealthPillarKind.commitment => (l10n.healthCurrentBillLabel, l10n.healthTargetMax30),
    HealthPillarKind.savings => (l10n.healthCurrentSavedLabel, l10n.healthTargetMin20),
    HealthPillarKind.pacing => (l10n.healthDailyLimitLabel, l10n.healthTargetMonthly),
  };
}

class HealthSlabProgressBar extends StatelessWidget {
  final double ratio, height;
  final Color track, fill;
  final bool showTargetTick;

  const HealthSlabProgressBar({super.key, required this.ratio, required this.height, required this.track, required this.fill, required this.showTargetTick});

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: showTargetTick ? height + 8 : height,
      child: Stack(
        alignment: Alignment.centerLeft,
        children: [
          HealthAnimatedBar(
            ratio: ratio,
            height: height,
            trackColor: track,
            fillColor: fill,
            minVisibleRatio: 0.05,
            duration: const Duration(milliseconds: 580),
          ),
          if (showTargetTick)
            Positioned(right: 0, child: Container(width: 2, height: height + 8, decoration: BoxDecoration(color: fill, borderRadius: BorderRadius.circular(1)))),
        ],
      ),
    );
  }
}

class HealthSlabNominalStat extends StatelessWidget {
  final String label, value;
  final Color labelColor, valueColor;
  final bool alignEnd;

  const HealthSlabNominalStat({super.key, required this.label, required this.value, required this.labelColor, required this.valueColor, required this.alignEnd});

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: alignEnd ? CrossAxisAlignment.end : CrossAxisAlignment.start,
    children: [
      Text(label, style: GoogleFonts.plusJakartaSans(fontSize: 9.8, fontWeight: FontWeight.w500, color: labelColor)),
      Text(value, maxLines: 1, overflow: TextOverflow.ellipsis, style: GoogleFonts.plusJakartaSans(fontSize: 14.5, fontWeight: FontWeight.w800, color: valueColor, fontFeatures: const [FontFeature.tabularFigures()])),
    ],
  );
}

class HealthSlabCtaPill extends StatelessWidget {
  final String label;
  final Color bg, fg;
  final VoidCallback onTap;
  final bool wide;

  const HealthSlabCtaPill({super.key, required this.label, required this.bg, required this.fg, required this.onTap, this.wide = false});

  @override
  Widget build(BuildContext context) => Material(
    color: bg,
    borderRadius: BorderRadius.circular(wide ? 18 : 16),
    child: InkWell(
      borderRadius: BorderRadius.circular(wide ? 18 : 16),
      onTap: onTap,
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: wide ? 22 : 16, vertical: wide ? 10 : 8),
        child: Text(label, style: GoogleFonts.plusJakartaSans(fontSize: wide ? 11.2 : 10.5, fontWeight: FontWeight.w700, color: fg)),
      ),
    ),
  );
}
