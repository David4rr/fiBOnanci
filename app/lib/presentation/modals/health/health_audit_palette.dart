import 'package:flutter/material.dart';

import '../../../domain/services/financial_health_service.dart';
import '../../../l10n/app_localizations.dart';
import '../../theme/app_colors.dart';

enum HealthPillarKind {
  emergency(0.30, 30),
  commitment(0.25, 25),
  savings(0.25, 25),
  pacing(0.20, 20);

  final double weight;
  final int weightPercent;
  const HealthPillarKind(this.weight, this.weightPercent);

  HealthPillarMetric metricFrom(FinancialHealthReport report) => switch (this) {
    HealthPillarKind.emergency => report.emergencyRunway,
    HealthPillarKind.commitment => report.fixedCommitment,
    HealthPillarKind.savings => report.savingsMargin,
    HealthPillarKind.pacing => report.spendPacing,
  };

  String shortLabel(AppLocalizations l10n) => switch (this) {
    HealthPillarKind.emergency => l10n.healthShortEmergency,
    HealthPillarKind.commitment => l10n.healthShortBills,
    HealthPillarKind.savings => l10n.healthShortSavings,
    HealthPillarKind.pacing => l10n.healthShortPacing,
  };

  double earnedPoints(FinancialHealthReport report) {
    final s = metricFrom(report).score;
    return s.isFinite ? (s.clamp(0.0, 100.0) * weight) : 0.0;
  }

  double missingPoints(FinancialHealthReport report) {
    final s = metricFrom(report).score;
    return s.isFinite ? ((100.0 - s.clamp(0.0, 100.0)) * weight) : weightPercent.toDouble();
  }

  int projectedTotal(FinancialHealthReport report) =>
      (report.overallScore + missingPoints(report)).round().clamp(0, 100);

  static HealthPillarKind weakestOf(FinancialHealthReport report) {
    HealthPillarKind worst = HealthPillarKind.emergency;
    double worstScore = report.emergencyRunway.score;
    for (final kind in HealthPillarKind.values.skip(1)) {
      final score = kind.metricFrom(report).score;
      if (score < worstScore) {
        worst = kind;
        worstScore = score;
      }
    }
    return worst;
  }
}

String formatHealthPoints(double value, {bool useComma = true}) {
  final safe = value.isFinite ? value.clamp(0.0, 100.0) : 0.0;
  final raw = (safe - safe.round()).abs() < 0.05 ? safe.round().toString() : safe.toStringAsFixed(1);
  return useComma ? raw.replaceAll('.', ',') : raw;
}

double parseLeadingHealthNumber(String text) {
  final match = RegExp(r'-?\d+(?:[.,]\d+)?').firstMatch(text);
  if (match == null) return 0.0;
  return double.tryParse(match.group(0)!.replaceAll(',', '.')) ?? 0.0;
}

/// Dynamic Obsidian & Soft Sage palette for the Alive Editorial Health Audit.
class HealthAuditPalette {
  final Color bg;
  final Color track;
  final Color hairline;
  final Color textPrimary;
  final Color textMuted;
  final Color textSubtle;
  final Color lime;
  final Color limeText;
  final Color mint;
  final Color mintText;
  final Color sageLime;
  final Color amber;
  final Color amberText;
  final Color coral;
  final Color coralText;
  final Color balLiquid;
  final Color balPocket;
  final Color slab;
  final Color slabInk;
  final Color slabSub;
  final Color slabTrack;

  const HealthAuditPalette({
    required this.bg,
    required this.track,
    required this.hairline,
    required this.textPrimary,
    required this.textMuted,
    required this.textSubtle,
    required this.lime,
    required this.limeText,
    required this.mint,
    required this.mintText,
    required this.sageLime,
    required this.amber,
    required this.amberText,
    required this.coral,
    required this.coralText,
    required this.balLiquid,
    required this.balPocket,
    required this.slab,
    required this.slabInk,
    required this.slabSub,
    required this.slabTrack,
  });

  factory HealthAuditPalette.of({required bool warningMode}) {
    if (AppColors.isDark) {
      return HealthAuditPalette(
        bg: const Color(0xFF0C0D11),
        track: const Color(0x14FFFFFF),
        hairline: const Color(0x14FFFFFF),
        textPrimary: const Color(0xFFFFFFFF),
        textMuted: const Color(0xFFB0B6C6),
        textSubtle: const Color(0xFF838A9E),
        lime: const Color(0xFFD4F442),
        limeText: const Color(0xFFD4F442),
        mint: const Color(0xFF71D196),
        mintText: const Color(0xFF8DE3AD),
        sageLime: const Color(0xFFBCEE79),
        amber: const Color(0xFFF8BE68),
        amberText: const Color(0xFFF8BE68),
        coral: const Color(0xFFFF8066),
        coralText: const Color(0xFFFF9882),
        balLiquid: const Color(0xFFE6EAF2),
        balPocket: warningMode ? const Color(0xFFF8BE68) : const Color(0xFF71D196),
        slab: warningMode ? const Color(0xFFFF8066) : const Color(0xFFF8BE68),
        slabInk: warningMode ? const Color(0xFF190B08) : const Color(0xFF1B1408),
        slabSub: warningMode ? const Color(0xFF442119) : const Color(0xFF4A3918),
        slabTrack: const Color(0x261B1408),
      );
    }
    return HealthAuditPalette(
      bg: const Color(0xFFEFF5EA),
      track: const Color(0x14111317),
      hairline: const Color(0x16111317),
      textPrimary: const Color(0xFF111317),
      textMuted: const Color(0xFF4B5547),
      textSubtle: const Color(0xFF5F6A5B),
      lime: const Color(0xFF86B51A),
      limeText: const Color(0xFF426100),
      mint: const Color(0xFF2F965E),
      mintText: const Color(0xFF1D6F42),
      sageLime: const Color(0xFF6DA32F),
      amber: const Color(0xFFD48814),
      amberText: const Color(0xFF8C5200),
      coral: const Color(0xFFDC4C2E),
      coralText: const Color(0xFFB9381D),
      balLiquid: const Color(0xFF1C2419),
      balPocket: warningMode ? const Color(0xFFD48814) : const Color(0xFF2F965E),
      slab: warningMode ? const Color(0xFFFF947C) : const Color(0xFFF7C568),
      slabInk: warningMode ? const Color(0xFF1D0C08) : const Color(0xFF1B1408),
      slabSub: warningMode ? const Color(0xFF4F2218) : const Color(0xFF4D3C19),
      slabTrack: const Color(0x221B1408),
    );
  }

  Color colorForScore(double score, {required HealthPillarKind kind}) {
    if (score < 50) return coral;
    if (score < 75) return amber;
    return switch (kind) {
      HealthPillarKind.emergency => amber,
      HealthPillarKind.commitment => lime,
      HealthPillarKind.savings => mint,
      HealthPillarKind.pacing => sageLime,
    };
  }

  Color textColorForScore(double score, {required HealthPillarKind kind}) {
    if (score < 50) return coralText;
    if (score < 75) return amberText;
    return switch (kind) {
      HealthPillarKind.emergency => amberText,
      HealthPillarKind.commitment => textPrimary,
      HealthPillarKind.savings => mintText,
      HealthPillarKind.pacing => limeText,
    };
  }
}
