import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../core/l10n/locale_notifier.dart';
import '../../theme/app_colors.dart';
import '../../theme/category_icon_resolver.dart';

/// Centered 4-node connected pipeline preview (Name -> Icon -> Color -> Type)
/// with Apple-standard cubic deceleration and unified capsule merge on confirm.
class CategoryFormPreview extends StatelessWidget {
  static const _appleCurve = Cubic(0.22, 1.0, 0.36, 1.0);

  final int currentStep;
  final int highestUnlockedStep;
  final double mergeProgress;
  final GlobalKey mergedCapsuleKey;
  final String name;
  final String iconId;
  final Color accentColor;
  final String type;
  final ValueChanged<int> onStepTap;

  const CategoryFormPreview({
    super.key,
    required this.currentStep,
    required this.highestUnlockedStep,
    required this.mergeProgress,
    required this.mergedCapsuleKey,
    required this.name,
    required this.iconId,
    required this.accentColor,
    required this.type,
    required this.onStepTap,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppL10n.of(context);
    final isDarkIcon = ThemeData.estimateBrightnessForColor(accentColor) == Brightness.light;
    final displayName = name.trim().isEmpty ? l10n.catFlowStepName : name.trim();
    final shortType = type == 'income' ? l10n.txTypeIncome : l10n.txTypeExpense;

    final easedMerge = _appleCurve.transform(mergeProgress.clamp(0.0, 1.0));
    final nodeFade = (1.0 - easedMerge * 1.35).clamp(0.0, 1.0);
    final stemWidth = lerpDouble(16.0, 0.0, easedMerge)!;
    final capsuleScale = lerpDouble(0.82, 1.0, easedMerge)!;

    return SizedBox(
      height: 70,
      width: double.infinity,
      child: Stack(
        alignment: Alignment.center,
        children: [
          if (nodeFade > 0.01)
            Center(
              child: Opacity(
                opacity: nodeFade,
                child: Transform.scale(
                  scale: lerpDouble(1.0, 0.78, easedMerge)!,
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: AnimatedSize(
                      alignment: Alignment.center,
                      duration: const Duration(milliseconds: 340),
                      curve: _appleCurve,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          _buildNode(0, null, displayName, isActive: currentStep == 0),
                          if (highestUnlockedStep >= 1) ...[
                            _stem(stemWidth),
                            _animatedReveal(1, _buildIconNode(1, isActive: currentStep == 1)),
                          ],
                          if (highestUnlockedStep >= 2) ...[
                            _stem(stemWidth),
                            _animatedReveal(2, _buildColorNode(2, isActive: currentStep == 2)),
                          ],
                          if (highestUnlockedStep >= 3) ...[
                            _stem(stemWidth),
                            _animatedReveal(3, _buildNode(3, type == 'income' ? Icons.arrow_downward_rounded : Icons.arrow_upward_rounded, shortType, isActive: currentStep == 3)),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          if (easedMerge > 0.0)
            Opacity(
              opacity: ((easedMerge - 0.12) / 0.88).clamp(0.0, 1.0),
              child: Transform.scale(
                scale: capsuleScale,
                child: Container(
                  key: mergedCapsuleKey,
                  width: 54,
                  height: 66,
                  decoration: BoxDecoration(color: accentColor, borderRadius: BorderRadius.circular(999)),
                  child: Center(
                    child: Icon(
                      CategoryIconResolver.mapCategoryIcon(iconId),
                      size: 22,
                      color: isDarkIcon ? AppColors.textDarkPrimary : AppColors.textWhite,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _animatedReveal(int step, Widget child) {
    return TweenAnimationBuilder<double>(
      key: ValueKey('reveal_node_$step'),
      tween: Tween(begin: 0.0, end: 1.0),
      duration: const Duration(milliseconds: 340),
      curve: _appleCurve,
      builder: (_, v, c) => Opacity(
        opacity: v.clamp(0.0, 1.0),
        child: Transform.scale(scale: lerpDouble(0.84, 1.0, v)!, child: c),
      ),
      child: child,
    );
  }

  Widget _stem(double width) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 280),
      curve: _appleCurve,
      width: width,
      height: 2.5,
      margin: EdgeInsets.symmetric(horizontal: width > 2 ? 3 : 0),
      decoration: BoxDecoration(color: accentColor, borderRadius: BorderRadius.circular(999)),
    );
  }

  Widget _buildNode(int step, IconData? icon, String label, {required bool isActive}) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => onStepTap(step),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 240),
        curve: _appleCurve,
        constraints: const BoxConstraints(maxWidth: 96),
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
        decoration: BoxDecoration(color: isActive ? accentColor.withValues(alpha: 0.16) : AppColors.canvasInputSearch, borderRadius: BorderRadius.circular(12)),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              Icon(icon, size: 13, color: isActive ? accentColor : AppColors.textWhite),
              const SizedBox(width: 5),
            ],
            Flexible(
              child: Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: GoogleFonts.plusJakartaSans(fontSize: 11, fontWeight: isActive ? FontWeight.w800 : FontWeight.w600, color: isActive ? accentColor : AppColors.textWhite)),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildIconNode(int step, {required bool isActive}) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => onStepTap(step),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 240),
        curve: _appleCurve,
        width: 34,
        height: 34,
        decoration: BoxDecoration(color: isActive ? accentColor.withValues(alpha: 0.18) : AppColors.canvasInputSearch, shape: BoxShape.circle),
        child: Icon(CategoryIconResolver.mapCategoryIcon(iconId), size: 16, color: isActive ? accentColor : AppColors.textWhite),
      ),
    );
  }

  Widget _buildColorNode(int step, {required bool isActive}) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () => onStepTap(step),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 240),
        curve: _appleCurve,
        width: 32,
        height: 32,
        padding: const EdgeInsets.all(5),
        decoration: BoxDecoration(color: isActive ? accentColor.withValues(alpha: 0.18) : AppColors.canvasInputSearch, shape: BoxShape.circle),
        child: DecoratedBox(decoration: BoxDecoration(color: accentColor, shape: BoxShape.circle)),
      ),
    );
  }
}
