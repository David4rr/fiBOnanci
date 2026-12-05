import 'dart:io';

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../core/l10n/locale_notifier.dart';
import '../../../data/database/app_database.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_typography.dart';

class PocketWishCoverBanner extends StatelessWidget {
  final PocketEntry pocket;

  const PocketWishCoverBanner({super.key, required this.pocket});

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(20),
      child: Stack(
        children: [
          Image.file(File(pocket.imagePath!), height: 156, width: double.infinity, fit: BoxFit.cover),
          Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [Colors.transparent, Colors.black.withValues(alpha: 0.70)],
                ),
              ),
            ),
          ),
          Positioned(
            left: 14,
            right: 14,
            bottom: 12,
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    pocket.name,
                    style: GoogleFonts.plusJakartaSans(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w800),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                if (pocket.autoSweepSurplus)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: const Color(0xFFD4F442),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      AppL10n.of(context).pocketAutoSweepActiveBadge,
                      style: GoogleFonts.plusJakartaSans(color: const Color(0xFF0C0D11), fontSize: 10, fontWeight: FontWeight.w800),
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

class PocketGoalReachedBanner extends StatelessWidget {
  final String pocketName;

  const PocketGoalReachedBanner({super.key, required this.pocketName});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      decoration: BoxDecoration(
        color: AppColors.neoChartreuse.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.neoChartreuse.withValues(alpha: 0.45)),
      ),
      child: Row(
        children: [
          Icon(Icons.celebration_rounded, size: 18, color: AppColors.textAccent),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              AppL10n.of(context).pocketGoalReachedMsg(pocketName),
              style: AppTypography.listTitle.copyWith(fontSize: 12.5, color: AppColors.textAccent),
            ),
          ),
        ],
      ),
    );
  }
}
