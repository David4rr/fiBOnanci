import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../core/l10n/locale_notifier.dart';
import '../../theme/app_colors.dart';
import '../../theme/category_icon_resolver.dart';

/// Circular icon orb grid matching QuickCategoryOrbs, with collapsible inline search.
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
  bool _searchOpen = false;

  @override
  Widget build(BuildContext context) {
    final l10n = AppL10n.of(context);
    final q = _query.trim().toLowerCase();
    final items = q.isEmpty
        ? CategoryIconResolver.availableIcons
        : CategoryIconResolver.availableIcons
            .where((i) => CategoryIconResolver.localizedLabel(l10n, i.id).toLowerCase().contains(q) || i.id.toLowerCase().contains(q))
            .toList();
    final isLightAccent = ThemeData.estimateBrightnessForColor(widget.accentColor) == Brightness.light;
    final softBg = AppColors.isDark ? const Color(0x0EFFFFFF) : const Color(0x0C111317);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(l10n.catFlowIconLabel, style: GoogleFonts.plusJakartaSans(fontSize: 10.5, fontWeight: FontWeight.w600, color: AppColors.textMuted)),
            GestureDetector(
              key: const Key('category_icon_search_toggle'),
              behavior: HitTestBehavior.opaque,
              onTap: () => setState(() {
                _searchOpen = !_searchOpen;
                if (!_searchOpen) _query = '';
              }),
              child: Text(
                _searchOpen ? l10n.catFlowSearchClose : l10n.catFlowSearchOpen,
                style: GoogleFonts.plusJakartaSans(fontSize: 10.5, fontWeight: FontWeight.w600, color: AppColors.textSubtle),
              ),
            ),
          ],
        ),
        AnimatedSize(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
          child: !_searchOpen
              ? const SizedBox(height: 10)
              : Padding(
                  padding: const EdgeInsets.only(top: 8, bottom: 10),
                  child: TextField(
                    onChanged: (v) => setState(() => _query = v),
                    style: GoogleFonts.plusJakartaSans(fontSize: 12.5, color: AppColors.textPrimary),
                    decoration: InputDecoration(
                      hintText: l10n.catFlowIconSearch,
                      hintStyle: GoogleFonts.plusJakartaSans(fontSize: 12.5, color: AppColors.textSubtle),
                      prefixIcon: Icon(Icons.search_rounded, size: 17, color: AppColors.textMuted),
                      filled: true,
                      fillColor: AppColors.canvasInputSearch,
                      isDense: true,
                      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
                    ),
                  ),
                ),
        ),
        SizedBox(
          height: 120,
          child: GridView.builder(
            physics: const BouncingScrollPhysics(),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 6,
              mainAxisSpacing: 10,
              crossAxisSpacing: 10,
            ),
            itemCount: items.length,
            itemBuilder: (_, index) {
              final item = items[index];
              final isSelected = item.id == widget.selectedIcon;
              return GestureDetector(
                key: Key('category_icon_${item.id}'),
                behavior: HitTestBehavior.opaque,
                onTap: () {
                  HapticFeedback.selectionClick();
                  widget.onIconSelected(item.id);
                },
                child: AnimatedScale(
                  scale: isSelected ? 1.08 : 1.0,
                  duration: const Duration(milliseconds: 160),
                  curve: Curves.easeOutBack,
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 180),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: isSelected ? widget.accentColor : softBg,
                    ),
                    child: Center(
                      child: Icon(
                        item.icon,
                        size: 19,
                        color: isSelected ? (isLightAccent ? const Color(0xFF141008) : Colors.white) : AppColors.textMuted,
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
