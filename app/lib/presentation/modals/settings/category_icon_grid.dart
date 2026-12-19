import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../core/l10n/locale_notifier.dart';
import '../../theme/app_colors.dart';
import '../../theme/category_icon_resolver.dart';

/// Searchable icon grid for Step 2 of [CategoryFormSheet].
class CategoryIconGrid extends StatefulWidget {
  final String selectedIcon;
  final Color accentColor;
  final ValueChanged<String> onIconSelected;

  const CategoryIconGrid({
    super.key,
    required this.selectedIcon,
    required this.accentColor,
    required this.onIconSelected,
  });

  @override
  State<CategoryIconGrid> createState() => _CategoryIconGridState();
}

class _CategoryIconGridState extends State<CategoryIconGrid> {
  String _query = '';

  @override
  Widget build(BuildContext context) {
    final l10n = AppL10n.of(context);
    final q = _query.trim().toLowerCase();
    final items = q.isEmpty
        ? CategoryIconResolver.availableIcons
        : CategoryIconResolver.availableIcons
            .where((i) =>
                CategoryIconResolver.localizedLabel(l10n, i.id).toLowerCase().contains(q) ||
                i.id.toLowerCase().contains(q))
            .toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        TextField(
          onChanged: (v) => setState(() => _query = v),
          style: GoogleFonts.plusJakartaSans(fontSize: 13, color: AppColors.textWhite),
          decoration: InputDecoration(
            hintText: l10n.catFlowIconSearch,
            hintStyle: GoogleFonts.plusJakartaSans(fontSize: 13, color: AppColors.textMuted),
            prefixIcon: Icon(Icons.search_rounded, size: 18, color: AppColors.textMuted),
            filled: true,
            fillColor: AppColors.canvasInputSearch,
            isDense: true,
            contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
          ),
        ),
        const SizedBox(height: 12),
        SizedBox(
          height: 156,
          child: GridView.builder(
            physics: const BouncingScrollPhysics(),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 6,
              mainAxisSpacing: 8,
              crossAxisSpacing: 8,
            ),
            itemCount: items.length,
            itemBuilder: (context, index) {
              final item = items[index];
              final isSelected = item.id == widget.selectedIcon;
              final isDarkIcon = ThemeData.estimateBrightnessForColor(widget.accentColor) == Brightness.light;
              return GestureDetector(
                key: Key('category_icon_${item.id}'),
                behavior: HitTestBehavior.opaque,
                onTap: () {
                  HapticFeedback.selectionClick();
                  widget.onIconSelected(item.id);
                },
                child: AnimatedScale(
                  scale: isSelected ? 1.06 : 1.0,
                  duration: const Duration(milliseconds: 160),
                  curve: Curves.easeOutBack,
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 180),
                    decoration: BoxDecoration(
                      color: isSelected ? widget.accentColor : AppColors.canvasInputSearch,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Center(
                      child: Icon(
                        item.icon,
                        size: 20,
                        color: isSelected
                            ? (isDarkIcon ? AppColors.textDarkPrimary : AppColors.textWhite)
                            : AppColors.textMuted,
                      ),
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
