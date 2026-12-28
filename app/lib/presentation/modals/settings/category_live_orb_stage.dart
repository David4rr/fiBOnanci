import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../core/l10n/locale_notifier.dart';
import '../../theme/app_colors.dart';
import '../../theme/category_icon_resolver.dart';
import 'category_flow_tree_math.dart';

/// Meaningful live orb preview inside Tambah/Edit Kategori:
/// Root dot -> weighted solid/dotted live stem -> bouncing 56px orb -> branch target.
class CategoryLiveOrbStage extends StatelessWidget {
  final GlobalKey orbKey;
  final String name;
  final String iconId;
  final Color accentColor;
  final String type;
  final bool isEditing;
  final int existingTxCount;
  final double existingShare; // 0..1
  final CategoryBranchTier tier;

  const CategoryLiveOrbStage({
    super.key,
    required this.orbKey,
    required this.name,
    required this.iconId,
    required this.accentColor,
    required this.type,
    required this.isEditing,
    required this.existingTxCount,
    required this.existingShare,
    required this.tier,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppL10n.of(context);
    final isExpense = type == 'expense';
    final rootColor = isExpense ? AppColors.neoCoral : AppColors.neoMint;
    final rootLabel = isExpense ? l10n.catFlowRootExpense : l10n.catFlowRootIncome;
    final isLightAccent = ThemeData.estimateBrightnessForColor(accentColor) == Brightness.light;
    final iconFg = isLightAccent ? const Color(0xFF141008) : Colors.white;
    final displayName = name.trim().isEmpty ? l10n.catFlowStepName : name.trim();
    final pct = (existingShare * 100).round().clamp(0, 100);
    final isUnused = !isEditing || tier == CategoryBranchTier.unused;
    final strokeW = !isEditing ? 1.8 : (tier == CategoryBranchTier.frequent ? 3.4 : (tier == CategoryBranchTier.occasional ? 2.4 : 1.8));
    final stemMeta = !isEditing ? l10n.catBranchNewMeta : l10n.catBranchEditMeta(existingTxCount, pct);
    final destLabel = !isEditing ? l10n.catBranchUnusedFull : (tier == CategoryBranchTier.unused ? l10n.catBranchUnusedFull : tier.label(l10n));
    final hint = !isEditing
        ? l10n.catBranchNewHint
        : switch (tier) {
            CategoryBranchTier.frequent => l10n.catBranchEditHintFrequent,
            CategoryBranchTier.occasional => l10n.catBranchEditHintOccasional,
            CategoryBranchTier.unused => l10n.catBranchEditHintUnused,
          };

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            SizedBox(
              width: 48,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(width: 13, height: 13, decoration: BoxDecoration(shape: BoxShape.circle, color: rootColor)),
                  const SizedBox(height: 5),
                  Text(rootLabel, maxLines: 1, overflow: TextOverflow.ellipsis, style: GoogleFonts.plusJakartaSans(fontSize: 9.5, fontWeight: FontWeight.w700, color: AppColors.textMuted)),
                ],
              ),
            ),
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(stemMeta, maxLines: 1, overflow: TextOverflow.ellipsis, style: GoogleFonts.plusJakartaSans(fontSize: 9.2, fontWeight: FontWeight.w700, color: isUnused ? AppColors.textSubtle : accentColor, fontFeatures: const [FontFeature.tabularFigures()])),
                  const SizedBox(height: 4),
                  _HorizontalLine(color: accentColor, width: strokeW, dashed: isUnused),
                  const SizedBox(height: 12),
                ],
              ),
            ),
            TweenAnimationBuilder<double>(
              key: ValueKey('${iconId}_${accentColor.toARGB32()}'),
              tween: Tween(begin: 0.86, end: 1.0),
              duration: const Duration(milliseconds: 240),
              curve: Curves.easeOutBack,
              builder: (_, scale, child) => Transform.scale(scale: scale, child: child),
              child: Container(
                key: orbKey,
                width: 56,
                height: 56,
                decoration: BoxDecoration(shape: BoxShape.circle, color: accentColor),
                child: Icon(CategoryIconResolver.mapCategoryIcon(iconId), size: 22, color: iconFg),
              ),
            ),
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const SizedBox(height: 16),
                  _HorizontalLine(color: isUnused ? AppColors.textSubtle : accentColor, width: strokeW, dashed: isUnused),
                  const SizedBox(height: 12),
                ],
              ),
            ),
            SizedBox(
              width: 64,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 11,
                    height: 11,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: isUnused ? Colors.transparent : accentColor,
                      border: isUnused ? Border.all(color: AppColors.textSubtle, width: 1.6) : null,
                    ),
                  ),
                  const SizedBox(height: 5),
                  Text(destLabel, maxLines: 1, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center, style: GoogleFonts.plusJakartaSans(fontSize: 9.0, fontWeight: isUnused ? FontWeight.w500 : FontWeight.w700, color: isUnused ? AppColors.textSubtle : accentColor)),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 6),
        Text(displayName, maxLines: 1, overflow: TextOverflow.ellipsis, style: GoogleFonts.plusJakartaSans(fontSize: 14.5, fontWeight: FontWeight.w800, color: AppColors.textWhite)),
        const SizedBox(height: 2),
        Text(hint, maxLines: 1, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center, style: GoogleFonts.plusJakartaSans(fontSize: 9.6, fontWeight: FontWeight.w500, color: AppColors.textSubtle)),
      ],
    );
  }
}

class _HorizontalLine extends StatelessWidget {
  final Color color;
  final double width;
  final bool dashed;
  const _HorizontalLine({required this.color, required this.width, required this.dashed});

  @override
  Widget build(BuildContext context) {
    if (!dashed) {
      return Container(height: width, decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(width)));
    }
    return SizedBox(
      height: width + 1,
      width: double.infinity,
      child: CustomPaint(painter: _HDashPainter(color: color, strokeWidth: width)),
    );
  }
}

class _HDashPainter extends CustomPainter {
  final Color color;
  final double strokeWidth;
  const _HDashPainter({required this.color, required this.strokeWidth});

  @override
  void paint(Canvas canvas, Size size) {
    final p = Paint()..color = color..strokeWidth = strokeWidth..strokeCap = StrokeCap.round;
    double x = 0;
    while (x < size.width) {
      final end = (x + 4.0).clamp(0.0, size.width);
      canvas.drawLine(Offset(x, size.height / 2), Offset(end, size.height / 2), p);
      x += 8.0;
    }
  }

  @override
  bool shouldRepaint(covariant _HDashPainter old) => old.color != color || old.strokeWidth != strokeWidth;
}
