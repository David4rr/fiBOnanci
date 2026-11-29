import 'package:flutter/material.dart';

import '../../../theme/app_colors.dart';

enum ProfileShareTheme {
  obsidianVault,
  swissPaper,
  neonGlass,
}

class ProfileSharePalette {
  final String label;
  final Color background;
  final Color surface;
  final Color textPrimary;
  final Color textSecondary;
  final Color accent;
  final Color accentText;
  final Color hairline;
  final Color wordmarkAccent;

  const ProfileSharePalette({
    required this.label,
    required this.background,
    required this.surface,
    required this.textPrimary,
    required this.textSecondary,
    required this.accent,
    required this.accentText,
    required this.hairline,
    required this.wordmarkAccent,
  });

  static ProfileSharePalette of(ProfileShareTheme theme) {
    switch (theme) {
      case ProfileShareTheme.obsidianVault:
        return ProfileSharePalette(
          label: 'Obsidian',
          background: AppColors.canvasBg,
          surface: AppColors.canvasCardSurface,
          textPrimary: AppColors.textWhite,
          textSecondary: AppColors.textMuted,
          accent: AppColors.neoChartreuse,
          accentText: AppColors.textDarkPrimary,
          hairline: AppColors.textWhite.withValues(alpha: 0.08),
          wordmarkAccent: AppColors.neoChartreuse,
        );
      case ProfileShareTheme.swissPaper:
        return ProfileSharePalette(
          label: 'Swiss Paper',
          background: const Color(0xFFF3F1EA),
          surface: const Color(0xFFE7E4DA),
          textPrimary: const Color(0xFF101216),
          textSecondary: const Color(0xFF636872),
          accent: const Color(0xFF101216),
          accentText: const Color(0xFFF3F1EA),
          hairline: const Color(0xFF101216).withValues(alpha: 0.12),
          wordmarkAccent: const Color(0xFF4F772D),
        );
      case ProfileShareTheme.neonGlass:
        return ProfileSharePalette(
          label: 'Neon Mint',
          background: const Color(0xFF0A1412),
          surface: const Color(0xFF122320),
          textPrimary: AppColors.textWhite,
          textSecondary: const Color(0xFF8FA8A2),
          accent: AppColors.neoMint,
          accentText: AppColors.textDarkPrimary,
          hairline: AppColors.neoMint.withValues(alpha: 0.16),
          wordmarkAccent: AppColors.neoMint,
        );
    }
  }
}
