import 'package:flutter/material.dart';
import '../../../core/l10n/locale_notifier.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_typography.dart';
import '../../theme/category_icon_resolver.dart';

class CategoryIconPicker extends StatelessWidget {
  final String selectedIcon;
  final ValueChanged<String> onIconChanged;
  final Color? accentColor;

  const CategoryIconPicker({
    super.key,
    required this.selectedIcon,
    required this.onIconChanged,
    this.accentColor,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppL10n.of(context);
    final activeColor = accentColor ?? AppColors.neoChartreuse;
    final currentItem = CategoryIconResolver.availableIcons.firstWhere(
      (item) => item.id == selectedIcon,
      orElse: () => CategoryIconResolver.availableIcons.first,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              l10n.catPickIconHeader,
              style: AppTypography.badgeLabel.copyWith(
                color: AppColors.textSubtle,
                letterSpacing: 1.2,
                fontSize: 10,
              ),
            ),
            Row(
              children: [
                Icon(currentItem.icon, size: 13, color: activeColor),
                const SizedBox(width: 4),
                Text(
                  CategoryIconResolver.localizedLabel(l10n, currentItem.id),
                  style: AppTypography.badgeLabel.copyWith(
                    color: activeColor,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ],
        ),
        const SizedBox(height: 8),
        SizedBox(
          height: 48,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            itemCount: CategoryIconResolver.availableIcons.length,
            separatorBuilder: (_, _) => const SizedBox(width: 8),
            itemBuilder: (context, index) {
              final item = CategoryIconResolver.availableIcons[index];
              final isSelected = item.id == selectedIcon;

              return GestureDetector(
                key: Key('category_icon_${item.id}'),
                behavior: HitTestBehavior.opaque,
                onTap: () => onIconChanged(item.id),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: isSelected
                        ? activeColor.withValues(alpha: 0.15)
                        : AppColors.surfaceSubtle,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: isSelected ? activeColor : AppColors.borderSubtle,
                      width: isSelected ? 1.5 : 1.0,
                    ),
                  ),
                  child: Center(
                    child: Icon(
                      item.icon,
                      size: 20,
                      color: isSelected ? activeColor : AppColors.textMuted,
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}
