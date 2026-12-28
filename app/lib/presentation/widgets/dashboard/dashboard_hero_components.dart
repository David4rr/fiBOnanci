import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../theme/app_colors.dart';

/// Sleek V2 daily quota track with vertical precision pace needle.
class DailyPaceTrack extends StatelessWidget {
  final double ratio;
  const DailyPaceTrack({super.key, required this.ratio});

  @override
  Widget build(BuildContext context) {
    final pct = ratio.isFinite ? ratio.clamp(0.0, 1.0) : 0.0;
    return SizedBox(
      height: 12,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final w = constraints.maxWidth.isFinite ? constraints.maxWidth : 0.0;
          final fillW = (w * pct).clamp(0.0, w);
          final showNeedle = pct > 0.02 && pct < 0.99;
          return Stack(
            alignment: Alignment.centerLeft,
            clipBehavior: Clip.none,
            children: [
              Container(
                height: 5.5,
                width: double.infinity,
                decoration: BoxDecoration(
                  color: AppColors.textDarkPrimary.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
              if (fillW > 0)
                Container(
                  height: 5.5,
                  width: fillW,
                  decoration: BoxDecoration(
                    color: AppColors.textDarkPrimary,
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
              if (showNeedle)
                Positioned(
                  left: (fillW - 1.25).clamp(0.0, (w - 2.5).clamp(0.0, w)),
                  child: Container(
                    width: 2.5,
                    height: 11.5,
                    decoration: BoxDecoration(
                      color: AppColors.textDarkPrimary,
                      borderRadius: BorderRadius.circular(1.25),
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

/// Quiet borderless streak badge nested inside the Hero Folder shoulder notch.
class HeroStreakNotchBadge extends StatelessWidget {
  final String label;
  const HeroStreakNotchBadge({super.key, required this.label});

  @override
  Widget build(BuildContext context) {
    final isDark = AppColors.isDark;
    final bg = isDark ? const Color(0xFF171A10) : const Color(0xFFE1ECCE);
    final fg = isDark ? AppColors.palette.neoChartreuse : const Color(0xFF354F00);
    return Container(
      key: const Key('dashboard_streak_badge'),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4.5),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(12)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.local_fire_department_rounded, size: 13, color: fg),
          const SizedBox(width: 3),
          Text(
            label,
            style: GoogleFonts.plusJakartaSans(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: fg,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }
}
