import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';

import '../../../core/l10n/category_localizer.dart';
import '../../../core/l10n/locale_notifier.dart';
import '../../../domain/services/dashboard_cashflow_insight_service.dart';
import '../../theme/app_colors.dart';
import '../../widgets/common/common_widgets.dart';
import 'dashboard_card_shared.dart';
import 'spending_category_bar_row.dart';

/// Clean solid Obsidian Spending card with an interactive Top-3 category bar chart.
/// Tap a category row to inspect its exact amount and share inline; tap elsewhere to open the report.
class SpendingCarouselCard extends StatefulWidget {
  final DashboardCashflowInsight insight;
  final NumberFormat fmt;
  final bool isBalanceHidden;
  final VoidCallback? onTapMore;

  const SpendingCarouselCard({
    super.key,
    required this.insight,
    required this.fmt,
    required this.isBalanceHidden,
    this.onTapMore,
  });

  @override
  State<SpendingCarouselCard> createState() => _SpendingCarouselCardState();
}

class _SpendingCarouselCardState extends State<SpendingCarouselCard> {
  static const _barColors = [AppColors.neoCoral, Color(0xFF26D9D9), Color(0xFF94A3B8)];
  int? _selectedIndex;

  @override
  void didUpdateWidget(covariant SpendingCarouselCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_selectedIndex != null && _selectedIndex! >= widget.insight.topCategories.length) {
      _selectedIndex = null;
    }
  }

  String _shortCategory(BuildContext context, SpendingCategoryShare item) {
    final full = CategoryLocalizer.name(context, id: item.categoryId, rawName: item.rawName);
    return full.split(RegExp(r'\s+')).first.replaceAll('&', '').trim();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppL10n.of(context);
    final cats = widget.insight.topCategories;
    final activeIdx = (_selectedIndex != null && _selectedIndex! < cats.length) ? _selectedIndex : null;
    final selected = activeIdx != null ? cats[activeIdx] : null;
    final displayAmount = selected?.amount ?? widget.insight.spending;
    final valueText = displayAmount > 0 ? '-${widget.fmt.format(displayAmount)}' : widget.fmt.format(0);
    final headerText = selected != null ? _shortCategory(context, selected) : l10n.dashboardCardSpending;
    final maxAmount = cats.isEmpty ? 1.0 : cats.first.amount;

    final heroStyle = GoogleFonts.plusJakartaSans(
      fontSize: 20,
      fontWeight: FontWeight.w800,
      color: Colors.white,
      letterSpacing: -0.6,
      fontFeatures: const [FontFeature.tabularFigures()],
    );

    return GestureDetector(
      key: const Key('dashboard_card_spending'),
      behavior: HitTestBehavior.opaque,
      onTap: widget.onTapMore,
      child: Container(
        padding: const EdgeInsets.fromLTRB(13, 12, 13, 11),
        decoration: BoxDecoration(
          color: const Color(0xFF14161D),
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: AppColors.isDark ? AppColors.canvasBorder : Colors.transparent, width: 1.0),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(
                  Icons.trending_down_rounded,
                  size: 15,
                  color: activeIdx != null ? _barColors[activeIdx % _barColors.length] : AppColors.neoCoral,
                ),
                const SizedBox(width: 5),
                Expanded(
                  child: Text(
                    headerText,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: Colors.white.withValues(alpha: selected != null ? 0.92 : 0.72),
                    ),
                  ),
                ),
                if (selected != null)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 1.5),
                    decoration: BoxDecoration(
                      color: _barColors[activeIdx! % _barColors.length].withValues(alpha: 0.2),
                      borderRadius: BorderRadius.circular(999),
                    ),
                    child: Text(
                      '${(selected.share * 100).round()}%',
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 9.5,
                        fontWeight: FontWeight.w800,
                        color: _barColors[activeIdx % _barColors.length],
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 5),
            Semantics(
              identifier: 'dashboard_cashflow_expense',
              container: true,
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: widget.isBalanceHidden
                    ? PeekableBalanceText(
                        key: const Key('inline_cashflow_out'),
                        text: valueText,
                        isHidden: true,
                        style: heroStyle,
                        iconSize: 15,
                      )
                    : Text(valueText, key: const Key('inline_cashflow_out'), maxLines: 1, style: heroStyle),
              ),
            ),
            const Spacer(),
            if (cats.isEmpty)
              Center(
                child: Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Text(
                    l10n.dashboardRadarEmpty,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w600,
                      color: Colors.white.withValues(alpha: 0.48),
                    ),
                  ),
                ),
              )
            else
              for (var i = 0; i < cats.length; i++) ...[
                if (i > 0) const SizedBox(height: 6),
                SpendingCategoryBarRow(
                  key: Key('spending_cat_bar_$i'),
                  label: _shortCategory(context, cats[i]),
                  amountText: widget.isBalanceHidden ? '••' : compactCardAmount(cats[i].amount, widget.fmt),
                  fraction: maxAmount > 0 ? (cats[i].amount / maxAmount).clamp(0.08, 1.0) : 0.0,
                  color: _barColors[i % _barColors.length],
                  isSelected: activeIdx == i,
                  dimmed: activeIdx != null && activeIdx != i,
                  onTap: () {
                    HapticFeedback.selectionClick();
                    setState(() => _selectedIndex = _selectedIndex == i ? null : i);
                  },
                ),
              ],
          ],
        ),
      ),
    );
  }
}
