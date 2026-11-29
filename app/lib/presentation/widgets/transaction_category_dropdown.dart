import 'package:flutter/material.dart';

import '../../core/l10n/category_localizer.dart';
import '../../core/l10n/locale_notifier.dart';
import '../../data/database/app_database.dart';
import '../theme/app_colors.dart';
import '../theme/category_icon_resolver.dart';
import 'common/common_widgets.dart';

/// Category selector built on top of [AppDropdownField] showing each category's
/// real icon and color badge.
class TransactionCategoryDropdown extends StatelessWidget {
  final String? selectedCategoryId;
  final List<CategoryEntry> categories;
  final ValueChanged<String?> onChanged;

  const TransactionCategoryDropdown({
    super.key,
    required this.selectedCategoryId,
    required this.categories,
    required this.onChanged,
  });

  Color _parseColor(String hex) {
    final val = int.tryParse('FF${hex.replaceAll('#', '').trim()}', radix: 16);
    return val != null ? Color(val) : AppColors.neoCyan;
  }

  @override
  Widget build(BuildContext context) {
    return AppDropdownField<String>(
      value: selectedCategoryId,
      hintText: AppL10n.of(context).txSelectCategory,
      onChanged: onChanged,
      options: categories.map((c) {
        final color = _parseColor(c.colorHex);
        return AppDropdownOption<String>(
          value: c.id,
          label: CategoryLocalizer.entry(context, c),
          accentColor: color,
          itemKey: Key('tx_category_option_${c.id}'),
          leading: Container(
            width: 26,
            height: 26,
            decoration: BoxDecoration(shape: BoxShape.circle, color: color.withValues(alpha: 0.16)),
            child: Icon(CategoryIconResolver.mapCategoryIcon(c.iconName), size: 14, color: color),
          ),
        );
      }).toList(),
    );
  }
}
