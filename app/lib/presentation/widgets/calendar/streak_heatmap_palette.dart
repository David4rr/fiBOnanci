import 'package:flutter/material.dart';

import '../../../domain/services/calendar/streak_heatmap_builder.dart';
import '../../theme/app_colors.dart';

/// Calibrated palette tokens for the Duolingo Flame + GitHub Heatmap view
/// with full AA contrast across Dark Obsidian and Soft Sage Light themes.
class StreakHeatmapPalette {
  final Color flameTop;
  final Color flameMid;
  final Color flameCore;
  final Color flameCream;
  final Color flameInk;
  final Color flameSoft;
  final Color flameOff;
  final Color hmEmpty;
  final Color hmOver;
  final Color hmL1;
  final Color hmL2;
  final Color hmL3;
  final Color hmL4;
  final Color hmRing;
  final Color coral;
  final Color coralSoft;
  final Color accentInk;

  const StreakHeatmapPalette({
    required this.flameTop,
    required this.flameMid,
    required this.flameCore,
    required this.flameCream,
    required this.flameInk,
    required this.flameSoft,
    required this.flameOff,
    required this.hmEmpty,
    required this.hmOver,
    required this.hmL1,
    required this.hmL2,
    required this.hmL3,
    required this.hmL4,
    required this.hmRing,
    required this.coral,
    required this.coralSoft,
    required this.accentInk,
  });

  static StreakHeatmapPalette current() => AppColors.isDark ? dark : light;

  static const dark = StreakHeatmapPalette(
    flameTop: Color(0xFFFF5722),
    flameMid: Color(0xFFFF9600),
    flameCore: Color(0xFFFFD54F),
    flameCream: Color(0xFFFFF5C0),
    flameInk: Color(0xFFFFA726),
    flameSoft: Color(0x1EFF9600),
    flameOff: Color(0x24FFFFFF),
    hmEmpty: Color(0xFF171A23),
    hmOver: Color(0xFFFF6B4A),
    hmL1: Color(0xFF1B4332),
    hmL2: Color(0xFF2D6A4F),
    hmL3: Color(0xFF4FB35E),
    hmL4: Color(0xFFB8F255),
    hmRing: Color(0xFFFFFFFF),
    coral: Color(0xFFFF7052),
    coralSoft: Color(0x20FF7052),
    accentInk: Color(0xFFD4F442),
  );

  static const light = StreakHeatmapPalette(
    flameTop: Color(0xFFE64A19),
    flameMid: Color(0xFFF57C00),
    flameCore: Color(0xFFFFCA28),
    flameCream: Color(0xFFFFF8D6),
    flameInk: Color(0xFFA64B00),
    flameSoft: Color(0x1FF57C00),
    flameOff: Color(0x20111317),
    hmEmpty: Color(0xFFDFEAD7),
    hmOver: Color(0xFFD14022),
    hmL1: Color(0xFFBFE3AB),
    hmL2: Color(0xFF7AC46B),
    hmL3: Color(0xFF3A9440),
    hmL4: Color(0xFF1D6128),
    hmRing: Color(0xFF111317),
    coral: Color(0xFFC2381C),
    coralSoft: Color(0x18C2381C),
    accentInk: Color(0xFF3B5700),
  );

  Color colorForTier(HeatmapTier tier) {
    return switch (tier) {
      HeatmapTier.future || HeatmapTier.preTracking => hmEmpty,
      HeatmapTier.overQuota => hmOver,
      HeatmapTier.tight => hmL1,
      HeatmapTier.moderate => hmL2,
      HeatmapTier.light => hmL3,
      HeatmapTier.noSpend => hmL4,
    };
  }
}
