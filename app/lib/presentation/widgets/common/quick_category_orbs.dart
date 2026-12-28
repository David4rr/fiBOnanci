import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../core/l10n/category_localizer.dart';
import '../../../core/l10n/locale_notifier.dart';
import '../../../data/database/app_database.dart';
import '../../theme/app_colors.dart';
import '../../theme/category_icon_resolver.dart';

/// Orders categories by usage frequency in [recentTransactions], ensuring
/// [selectedCategoryId] is kept visible inside the first row when [pinSelectedFirst]
/// is true or when it would otherwise fall beyond [firstRowCount].
List<CategoryEntry> sortCategoriesByUsage(
  List<CategoryEntry> categories,
  List<TransactionEntry> recentTransactions, {
  String? selectedCategoryId,
  int firstRowCount = 5,
  bool pinSelectedFirst = false,
}) {
  final freq = <String, int>{};
  for (final tx in recentTransactions) {
    if (tx.isDeleted) continue;
    freq[tx.categoryId] = (freq[tx.categoryId] ?? 0) + 1;
  }
  final copy = [...categories];
  copy.sort((a, b) => (freq[b.id] ?? 0).compareTo(freq[a.id] ?? 0));
  if (selectedCategoryId != null) {
    final idx = copy.indexWhere((c) => c.id == selectedCategoryId);
    if (idx >= 0 && (pinSelectedFirst || idx >= firstRowCount)) {
      final picked = copy.removeAt(idx);
      copy.insert(0, picked);
    }
  }
  return copy;
}

/// Minimalist 5-column circular icon category selector with inline 'Semua' expand.
class QuickCategoryOrbs extends StatefulWidget {
  final List<CategoryEntry> categories;
  final String? selectedCategoryId;
  final ValueChanged<String> onSelected;
  final bool initiallyExpanded;

  const QuickCategoryOrbs({
    super.key,
    required this.categories,
    required this.selectedCategoryId,
    required this.onSelected,
    this.initiallyExpanded = false,
  });

  @override
  State<QuickCategoryOrbs> createState() => _QuickCategoryOrbsState();
}

class _QuickCategoryOrbsState extends State<QuickCategoryOrbs> {
  static const int _collapsedCount = 5;
  late bool _expanded;

  @override
  void initState() {
    super.initState();
    _expanded = widget.initiallyExpanded;
  }

  Color _parseColor(String hex) {
    final v = int.tryParse('FF${hex.replaceAll('#', '').trim()}', radix: 16);
    return v != null ? Color(v) : AppColors.neoCyan;
  }

  String _shortName(String full) {
    final cleaned = full.trim();
    if (cleaned.length <= 10) return cleaned;
    final parts = cleaned.split(RegExp(r'\s+|&|/'));
    return parts.firstWhere((p) => p.isNotEmpty, orElse: () => cleaned);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppL10n.of(context);
    final canExpand = widget.categories.length > _collapsedCount;
    final selCat = widget.categories.where((c) => c.id == widget.selectedCategoryId).firstOrNull;
    final List<CategoryEntry> visible;
    if (_expanded || !canExpand) {
      // Keep stable order while expanded so tapping a category never jumps it to index 0.
      visible = widget.categories;
    } else {
      visible = widget.categories.take(_collapsedCount).toList();
      if (selCat != null && !visible.any((c) => c.id == selCat.id)) {
        visible[_collapsedCount - 1] = selCat;
      }
    }
    final headerText = _expanded
        ? l10n.txQuickAllCategoriesCount(widget.categories.length)
        : (selCat != null ? '${l10n.txCategoryLabel} · ${CategoryLocalizer.entry(context, selCat)}' : l10n.txCategoryLabel);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                headerText,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: GoogleFonts.plusJakartaSans(fontSize: 10.5, fontWeight: FontWeight.w600, color: AppColors.textMuted),
              ),
            ),
            if (canExpand)
              GestureDetector(
                key: const Key('tx_category_expand_toggle'),
                behavior: HitTestBehavior.opaque,
                onTap: () {
                  HapticFeedback.selectionClick();
                  setState(() => _expanded = !_expanded);
                },
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 2, horizontal: 2),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        _expanded ? l10n.txQuickCollapseCategories : l10n.txQuickAllCategories,
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                          color: _expanded ? AppColors.textAccent : AppColors.textMuted,
                        ),
                      ),
                      const SizedBox(width: 1),
                      Icon(
                        _expanded ? Icons.keyboard_arrow_up_rounded : Icons.chevron_right_rounded,
                        size: 14,
                        color: _expanded ? AppColors.textAccent : AppColors.textMuted,
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 10),
        AnimatedSize(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
          alignment: Alignment.topCenter,
          child: LayoutBuilder(
            builder: (_, constraints) {
              final itemW = constraints.maxWidth / _collapsedCount;
              final softBg = AppColors.isDark ? const Color(0x0EFFFFFF) : const Color(0x0C111317);
              return Wrap(
                runSpacing: 12,
                children: visible.map((c) {
                  final color = _parseColor(c.colorHex);
                  final isSelected = c.id == widget.selectedCategoryId;
                  final iconFg = isSelected
                      ? (color.computeLuminance() > 0.45 ? const Color(0xFF0C0E12) : Colors.white)
                      : color;
                  return SizedBox(
                    width: itemW,
                    child: GestureDetector(
                      key: Key('tx_category_option_${c.id}'),
                      behavior: HitTestBehavior.opaque,
                      onTap: () { HapticFeedback.selectionClick(); widget.onSelected(c.id); },
                      child: Column(mainAxisSize: MainAxisSize.min, children: [
                        AnimatedContainer(
                          duration: const Duration(milliseconds: 180), curve: Curves.easeOutCubic, width: 44, height: 44,
                          decoration: BoxDecoration(shape: BoxShape.circle, color: isSelected ? color : softBg),
                          child: Icon(CategoryIconResolver.mapCategoryIcon(c.iconName), size: 19, color: iconFg),
                        ),
                        const SizedBox(height: 5),
                        Text(
                          _shortName(CategoryLocalizer.entry(context, c)),
                          maxLines: 1, overflow: TextOverflow.ellipsis, textAlign: TextAlign.center,
                          style: GoogleFonts.plusJakartaSans(fontSize: 10.5, fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500, color: isSelected ? AppColors.textPrimary : AppColors.textMuted),
                        ),
                      ]),
                    ),
                  );
                }).toList(),
              );
            },
          ),
        ),
      ],
    );
  }
}
