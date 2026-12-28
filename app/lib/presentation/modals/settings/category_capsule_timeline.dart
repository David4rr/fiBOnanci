import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../core/formatters/app_currency.dart';
import '../../../core/l10n/category_localizer.dart';
import '../../../core/l10n/locale_notifier.dart';
import '../../../bloc/finance/finance_bloc.dart';
import '../../../data/database/app_database.dart';
import '../../theme/app_colors.dart';
import '../../theme/category_icon_resolver.dart';
import 'category_capsule_peek_card.dart';
import 'category_flow_branch_painter.dart';
import 'category_flow_tree_math.dart';

/// Meaningful Flow-Tree category view: Root total splits into Sering / Sesekali / Belum
/// with node-matched gradient stems weighted by real transaction share.
class CategoryCapsuleTimeline extends StatelessWidget {
  final List<CategoryEntry> categories;
  final String? selectedCategoryId;
  final String? hiddenCategoryId;
  final GlobalKey Function(String categoryId)? capsuleKeyBuilder;
  final ValueChanged<String> onSelectCategory;
  final ValueChanged<CategoryEntry> onEditCategory;
  final ValueChanged<CategoryEntry> onDeleteCategory;

  const CategoryCapsuleTimeline({
    super.key, required this.categories, required this.selectedCategoryId, this.hiddenCategoryId,
    this.capsuleKeyBuilder, required this.onSelectCategory, required this.onEditCategory, required this.onDeleteCategory,
  });

  String _shortName(String full) {
    final c = full.trim();
    if (c.length <= 9) return c;
    final parts = c.split(RegExp(r'\s+|&|/'));
    return parts.firstWhere((p) => p.isNotEmpty, orElse: () => c);
  }

  @override
  Widget build(BuildContext context) {
    if (categories.isEmpty) return const SizedBox.shrink();
    final l10n = AppL10n.of(context);
    final code = AppCurrency.codeOf(context);
    final txs = context.watch<FinanceBloc>().state.transactions;
    final tree = CategoryFlowTreeData.build(categories: categories, transactions: txs);
    final selected = selectedCategoryId == null ? null : tree.byId[selectedCategoryId];
    final isExpense = categories.first.type == 'expense';
    final rootDotCol = isExpense ? AppColors.neoCoral : AppColors.neoMint;
    final totalFmt = tree.totalAmount.abs() >= 1000000 ? AppCurrency.formatCompact(tree.totalAmount, code) : AppCurrency.of(context).format(tree.totalAmount);

    Color branchColor(CategoryBranchTier tier, Color fallback) {
      if (selected != null && selected.tier == tier) return selected.color;
      final list = tree.nodesFor(tier);
      return list.isNotEmpty ? list.first.color : fallback;
    }

    double branchOpacity(CategoryBranchTier tier, double normal) {
      if (selected == null) return normal;
      return selected.tier == tier ? 1.0 : 0.36;
    }

    final freqCol = branchColor(CategoryBranchTier.frequent, AppColors.textSubtle);
    final occCol = branchColor(CategoryBranchTier.occasional, AppColors.textSubtle);
    final unusedCol = branchColor(CategoryBranchTier.unused, AppColors.textSubtle);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Center(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
            decoration: BoxDecoration(color: AppColors.canvasInputSearch, borderRadius: BorderRadius.circular(22), border: Border.all(color: AppColors.borderSubtle, width: 0.9)),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Container(width: 10, height: 10, decoration: BoxDecoration(shape: BoxShape.circle, color: rootDotCol)),
              const SizedBox(width: 8),
              Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
                Text(totalFmt, style: GoogleFonts.plusJakartaSans(fontSize: 12.5, fontWeight: FontWeight.w800, color: AppColors.textWhite, fontFeatures: const [FontFeature.tabularFigures()])),
                Text(l10n.catBranchTxMeta(tree.totalTxCount), style: GoogleFonts.plusJakartaSans(fontSize: 9.2, fontWeight: FontWeight.w500, color: AppColors.textSubtle, fontFeatures: const [FontFeature.tabularFigures()])),
              ]),
            ]),
          ),
        ),
        SizedBox(
          height: 46,
          width: double.infinity,
          child: CustomPaint(
            painter: CategoryFlowBranchPainter(
              frequentColor: freqCol, occasionalColor: occCol, unusedColor: unusedCol,
              frequentWidth: tree.branchStrokeWidth(CategoryBranchTier.frequent),
              occasionalWidth: tree.branchStrokeWidth(CategoryBranchTier.occasional),
              frequentOpacity: branchOpacity(CategoryBranchTier.frequent, tree.frequent.isEmpty ? 0.25 : 0.92),
              occasionalOpacity: branchOpacity(CategoryBranchTier.occasional, tree.occasional.isEmpty ? 0.25 : 0.78),
              unusedOpacity: branchOpacity(CategoryBranchTier.unused, 0.58),
            ),
          ),
        ),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final tier in CategoryBranchTier.values)
              Expanded(child: _buildBranchColumn(context, tree, tier, selected, branchColor(tier, AppColors.textSubtle), branchOpacity(tier, tier == CategoryBranchTier.unused ? 0.62 : 0.85))),
          ],
        ),
        const SizedBox(height: 18),
        Wrap(alignment: WrapAlignment.center, crossAxisAlignment: WrapCrossAlignment.center, spacing: 16, runSpacing: 6, children: [
          Row(mainAxisSize: MainAxisSize.min, children: [
            Container(width: 18, height: 3.5, decoration: BoxDecoration(color: freqCol, borderRadius: BorderRadius.circular(2))),
            const SizedBox(width: 6),
            Text(l10n.catBranchLegendThick, style: GoogleFonts.plusJakartaSans(fontSize: 9.2, color: AppColors.textSubtle)),
          ]),
          Row(mainAxisSize: MainAxisSize.min, children: [
            CategoryGradientStem(topColor: AppColors.textSubtle, bottomColor: AppColors.textSubtle, width: 1.3, height: 12, dashed: true, opacity: 0.7),
            const SizedBox(width: 6),
            Text(l10n.catBranchLegendDot, style: GoogleFonts.plusJakartaSans(fontSize: 9.2, color: AppColors.textSubtle)),
          ]),
        ]),
      ],
    );
  }

  Widget _buildBranchColumn(BuildContext context, CategoryFlowTreeData tree, CategoryBranchTier tier, CategoryNodeStats? selected, Color hdrColor, double branchOp) {
    final l10n = AppL10n.of(context);
    final nodes = tree.nodesFor(tier);
    final isUnused = tier == CategoryBranchTier.unused;
    final pct = tree.branchSharePct(tier);
    final cnt = tree.branchTxCount(tier);
    return Column(children: [
      Text(tier.label(l10n), maxLines: 1, style: GoogleFonts.plusJakartaSans(fontSize: 10.8, fontWeight: FontWeight.w800, color: isUnused ? AppColors.textSubtle : hdrColor.withValues(alpha: branchOp.clamp(0.45, 1.0)))),
      Text('$pct% · $cnt tx', maxLines: 1, style: GoogleFonts.plusJakartaSans(fontSize: 8.8, fontWeight: FontWeight.w600, color: AppColors.textSubtle, fontFeatures: const [FontFeature.tabularFigures()])),
      if (nodes.isNotEmpty) ...[
        const SizedBox(height: 4),
        CategoryGradientStem(topColor: hdrColor, bottomColor: nodes.first.color, width: nodes.first.stemWeight, height: 14, dashed: isUnused, opacity: branchOp),
      ],
      for (int i = 0; i < nodes.length; i++) ...[
        _buildNode(context, nodes[i], selected?.category.id == nodes[i].category.id, isUnused),
        if (i < nodes.length - 1)
          CategoryGradientStem(
            topColor: nodes[i].color, bottomColor: nodes[i + 1].color, width: nodes[i + 1].stemWeight, height: 14, dashed: isUnused,
            opacity: (selected != null && (selected.category.id == nodes[i].category.id || selected.category.id == nodes[i + 1].category.id)) ? 1.0 : branchOp,
          ),
      ],
    ]);
  }

  Widget _buildNode(BuildContext context, CategoryNodeStats node, bool isSel, bool isUnused) {
    final s = node.orbDiameter;
    final isLight = ThemeData.estimateBrightnessForColor(node.color) == Brightness.light;
    final softBg = AppColors.isDark ? const Color(0x0EFFFFFF) : const Color(0x0C111317);
    final isHidden = node.category.id == hiddenCategoryId;
    final label = _shortName(CategoryLocalizer.entry(context, node.category));
    return Opacity(
      opacity: isHidden ? 0.0 : 1.0,
      child: GestureDetector(
        key: Key('settings_cat_capsule_${node.category.id}'),
        behavior: HitTestBehavior.opaque,
        onTap: () { HapticFeedback.selectionClick(); onSelectCategory(node.category.id); },
        onLongPress: () { HapticFeedback.mediumImpact(); onSelectCategory(node.category.id); onEditCategory(node.category); },
        child: Column(children: [
          AnimatedScale(
            scale: isSel ? 1.08 : 1.0, duration: const Duration(milliseconds: 180), curve: Curves.easeOutBack,
            child: Container(
              key: capsuleKeyBuilder?.call(node.category.id),
              width: s, height: s,
              decoration: BoxDecoration(shape: BoxShape.circle, color: isUnused ? softBg : node.color, border: isSel ? Border.all(color: AppColors.textPrimary, width: 2.2) : null),
              child: Icon(CategoryIconResolver.mapCategoryIcon(node.category.iconName), size: isUnused ? 17 : 20, color: isUnused ? node.color.withValues(alpha: 0.78) : (isLight ? const Color(0xFF141008) : Colors.white)),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            isSel ? CategoryLocalizer.entry(context, node.category) : (node.txCount > 0 ? '$label · ${node.txCount}' : label),
            maxLines: isSel ? 2 : 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.center,
            style: GoogleFonts.plusJakartaSans(fontSize: isSel ? 10.5 : 9.5, fontWeight: isSel ? FontWeight.w800 : FontWeight.w500, color: isSel ? AppColors.textWhite : AppColors.textMuted, fontFeatures: const [FontFeature.tabularFigures()]),
          ),
          AnimatedSize(
            duration: const Duration(milliseconds: 220), curve: Curves.easeOutCubic, alignment: Alignment.topCenter,
            child: isSel
                ? CategoryNodeInlineActions(
                    key: ValueKey('inline_actions_${node.category.id}'),
                    category: node.category, txCount: node.txCount, totalAmount: node.totalAmount,
                    canDelete: categories.length > 1, onEdit: () => onEditCategory(node.category), onDelete: () => onDeleteCategory(node.category),
                  )
                : const SizedBox.shrink(),
          ),
        ]),
      ),
    );
  }
}
