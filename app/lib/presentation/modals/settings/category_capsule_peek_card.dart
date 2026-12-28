import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../core/formatters/app_currency.dart';
import '../../../core/l10n/category_localizer.dart';
import '../../../core/l10n/locale_notifier.dart';
import '../../../data/database/app_database.dart';
import '../../theme/app_colors.dart';
import '../../theme/category_icon_resolver.dart';

/// Compact inline action dock that blossoms directly beneath a selected tree node.
class CategoryNodeInlineActions extends StatelessWidget {
  final CategoryEntry category;
  final int txCount;
  final double totalAmount;
  final bool canDelete;
  final VoidCallback onEdit, onDelete;

  const CategoryNodeInlineActions({
    super.key, required this.category, required this.txCount, required this.totalAmount,
    required this.canDelete, required this.onEdit, required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppL10n.of(context);
    final code = AppCurrency.codeOf(context);
    final fmtTotal = totalAmount.abs() >= 1000000 ? AppCurrency.formatCompact(totalAmount, code) : AppCurrency.of(context).format(totalAmount);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        const SizedBox(height: 2),
        Text(
          txCount > 0 ? fmtTotal : l10n.catTimelineTxCount(0),
          maxLines: 1, overflow: TextOverflow.ellipsis,
          style: GoogleFonts.plusJakartaSans(fontSize: 9.0, fontWeight: FontWeight.w600, color: AppColors.textSubtle, fontFeatures: const [FontFeature.tabularFigures()]),
        ),
        const SizedBox(height: 7),
        Row(mainAxisSize: MainAxisSize.min, children: [
          _btn(key: Key('settings_edit_cat_${category.id}'), icon: Icons.edit_rounded, bg: AppColors.canvasInputSearch, fg: AppColors.textWhite, onTap: onEdit),
          if (canDelete) ...[
            const SizedBox(width: 8),
            _btn(key: Key('settings_delete_cat_${category.id}'), icon: Icons.delete_outline_rounded, bg: AppColors.neoCoral.withValues(alpha: 0.14), fg: AppColors.neoCoral, onTap: onDelete),
          ],
        ]),
        const SizedBox(height: 2),
      ],
    );
  }

  Widget _btn({required Key key, required IconData icon, required Color bg, required Color fg, required VoidCallback onTap}) => GestureDetector(
    key: key, behavior: HitTestBehavior.opaque, onTap: onTap,
    child: Container(
      width: 34, height: 34,
      decoration: BoxDecoration(shape: BoxShape.circle, color: bg, border: Border.all(color: fg.withValues(alpha: 0.18), width: 0.9)),
      child: Icon(icon, color: fg, size: 16),
    ),
  );
}

/// Cardless, minimalist detail strip shown only when a category capsule is selected.
class CategoryCapsulePeekCard extends StatelessWidget {
  final CategoryEntry category;
  final Color color;
  final int txCount;
  final double totalAmount;
  final bool canDelete;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  const CategoryCapsulePeekCard({
    super.key,
    required this.category,
    required this.color,
    required this.txCount,
    required this.totalAmount,
    required this.canDelete,
    required this.onEdit,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppL10n.of(context);
    final fmt = AppCurrency.of(context);
    final code = AppCurrency.codeOf(context);
    final catName = CategoryLocalizer.entry(context, category);
    final formattedTotal = totalAmount.abs() >= 10000000
        ? AppCurrency.formatCompact(totalAmount, code)
        : fmt.format(totalAmount);

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(shape: BoxShape.circle, color: color.withValues(alpha: 0.16)),
              child: Icon(CategoryIconResolver.mapCategoryIcon(category.iconName), color: color, size: 17),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    catName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.plusJakartaSans(fontSize: 13.5, fontWeight: FontWeight.w700, color: AppColors.textWhite),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    txCount > 0 ? '${l10n.catTimelineTxCount(txCount)} • $formattedTotal' : l10n.catTimelineTxCount(0),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.plusJakartaSans(fontSize: 11, color: AppColors.textMuted, fontFeatures: const [FontFeature.tabularFigures()]),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            _iconBtn(
              key: Key('settings_edit_cat_${category.id}'),
              icon: Icons.edit_rounded,
              color: AppColors.textWhite,
              onTap: onEdit,
            ),
            if (canDelete) ...[
              const SizedBox(width: 6),
              _iconBtn(
                key: Key('settings_delete_cat_${category.id}'),
                icon: Icons.delete_outline_rounded,
                color: AppColors.neoCoral,
                onTap: onDelete,
              ),
            ],
          ],
        ),
        const SizedBox(height: 14),
        Divider(height: 1, thickness: 1, color: AppColors.canvasBorder.withValues(alpha: 0.45)),
      ],
    );
  }

  Widget _iconBtn({required Key key, required IconData icon, required Color color, required VoidCallback onTap}) {
    return GestureDetector(
      key: key,
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: Container(
        width: 34,
        height: 34,
        decoration: BoxDecoration(shape: BoxShape.circle, color: AppColors.canvasInputSearch),
        child: Icon(icon, color: color, size: 17),
      ),
    );
  }
}
