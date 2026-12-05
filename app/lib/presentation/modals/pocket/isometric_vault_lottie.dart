import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:lottie/lottie.dart';

import '../../theme/app_colors.dart';
import '../../theme/app_typography.dart';
import '../../theme/isometric_lottie_theme.dart';

/// Real-time progress-driven 2.5D isometric Lottie vault for goal/savings pockets.
class IsometricVaultLottieCard extends StatefulWidget {
  final double progress;
  final Color accentColor;
  final bool isGoalReached;

  const IsometricVaultLottieCard({
    super.key,
    required this.progress,
    required this.accentColor,
    this.isGoalReached = false,
  });

  @override
  State<IsometricVaultLottieCard> createState() => _IsometricVaultLottieCardState();
}

class _IsometricVaultLottieCardState extends State<IsometricVaultLottieCard> with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;

  double get _clampedProgress => widget.progress.isNaN || widget.progress.isInfinite ? 0.0 : widget.progress.clamp(0.0, 1.0);

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(vsync: this, duration: const Duration(milliseconds: 900));
    _ctrl.animateTo(_clampedProgress, duration: const Duration(milliseconds: 750), curve: Curves.easeOutCubic);
  }

  @override
  void didUpdateWidget(covariant IsometricVaultLottieCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if ((oldWidget.progress - widget.progress).abs() > 0.001) {
      _ctrl.animateTo(_clampedProgress, duration: const Duration(milliseconds: 650), curve: Curves.easeOutCubic);
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final pct = (_clampedProgress * 100).round();
    final badgeColor = widget.isGoalReached ? AppColors.neoMint : widget.accentColor;

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      decoration: BoxDecoration(
        color: AppColors.canvasCardSurface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: badgeColor.withValues(alpha: 0.28)),
      ),
      child: Row(
        children: [
          RepaintBoundary(
            child: SizedBox(
              width: 112,
              height: 94,
              child: Lottie.asset(
                'assets/lottie/iso_vault_progress.json',
                controller: _ctrl,
                fit: BoxFit.contain,
                repeat: false,
                delegates: IsometricLottieTheme.vaultProgressDelegates(context),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: badgeColor.withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    '$pct%',
                    style: AppTypography.tabularFigures.copyWith(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w800,
                      color: badgeColor,
                    ),
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  widget.isGoalReached ? 'Target Impian Tercapai' : 'Progres Celengan Real-Time',
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textWhite,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  widget.isGoalReached
                      ? 'Brankas isometric terisi penuh 100%'
                      : 'Isi brankas naik otomatis setiap kali setor dana',
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 11,
                    color: AppColors.textMuted,
                    height: 1.3,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
