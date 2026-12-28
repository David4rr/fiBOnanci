import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../core/formatters/app_currency.dart';
import '../../../core/l10n/category_localizer.dart';
import '../../../core/l10n/locale_notifier.dart';
import '../../../domain/services/dashboard_cashflow_insight_service.dart';
import '../../theme/app_colors.dart';
import '../../widgets/dashboard/dashboard_v2_painters.dart';
import 'dashboard_card_shared.dart';
import 'dashboard_cashflow_parts.dart';

/// V2 calm editorial Arus Kas Hari Ini card uniting Masuk, Keluar,
/// proportional ratio ribbon, and borderless Top-3 category legend.
class DashboardCashflowLedgerCard extends StatefulWidget {
  final DashboardCashflowInsight insight;
  final bool isBalanceHidden;
  final VoidCallback? onTapEarning;
  final VoidCallback? onTapSpending;

  const DashboardCashflowLedgerCard({
    super.key,
    required this.insight,
    this.isBalanceHidden = false,
    this.onTapEarning,
    this.onTapSpending,
  });

  @override
  State<DashboardCashflowLedgerCard> createState() => _DashboardCashflowLedgerCardState();
}

class _DashboardCashflowLedgerCardState extends State<DashboardCashflowLedgerCard> {
  static const _dotColorsDark = [AppColors.neoCoral, AppColors.neoCyan, Color(0xFF82889C)];
  static const _dotColorsLight = [Color(0xFFDC4C2E), Color(0xFF0E7490), Color(0xFF646F60)];
  int? _selectedIndex;

  @override
  void didUpdateWidget(covariant DashboardCashflowLedgerCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_selectedIndex != null && _selectedIndex! >= widget.insight.topCategories.length) _selectedIndex = null;
  }

  String _shortCategory(BuildContext context, SpendingCategoryShare item) =>
      CategoryLocalizer.name(context, id: item.categoryId, rawName: item.rawName)
          .split(RegExp(r'\s+'))
          .first
          .replaceAll('&', '')
          .trim();

  @override
  Widget build(BuildContext context) {
    final l10n = AppL10n.of(context);
    final fmt = AppCurrency.of(context);
    final isDark = AppColors.isDark;
    final surface = isDark ? const Color(0xFF12141B) : Colors.white;
    final border = isDark ? Colors.white.withValues(alpha: 0.07) : const Color(0xFF111317).withValues(alpha: 0.06);
    final hairline = isDark ? Colors.white.withValues(alpha: 0.08) : const Color(0xFF111317).withValues(alpha: 0.08);
    final mint = isDark ? AppColors.neoMint : AppColors.textIncome;
    final coralBar = isDark ? AppColors.neoCoral : const Color(0xFFDC4C2E);
    final coralText = isDark ? const Color(0xFFFF9178) : const Color(0xFFB9381D);
    final dots = isDark ? _dotColorsDark : _dotColorsLight;

    final cats = widget.insight.topCategories;
    final activeIdx = (_selectedIndex != null && _selectedIndex! < cats.length) ? _selectedIndex : null;
    final selected = activeIdx != null ? cats[activeIdx] : null;
    final earning = widget.insight.earning;
    final spending = selected?.amount ?? widget.insight.spending;
    final isEmpty = earning + widget.insight.spending <= 0;
    final net = widget.insight.net;
    final netText = widget.isBalanceHidden
        ? 'Net ••••'
        : 'Net ${net > 0 ? '+' : (net < 0 ? '-' : '')}${fmt.format(net.abs())}';
    final netColor = isEmpty ? AppColors.textSubtle : (net >= 0 ? mint : coralText);
    final outLabel = selected != null ? _shortCategory(context, selected) : l10n.dashboardCardSpending;
    final activeOutColor = selected != null ? dots[activeIdx! % dots.length] : (spending > 0 ? coralText : AppColors.textPrimary);

    return ClipRRect(
      key: const Key('dashboard_cashflow_summary_bar'),
      borderRadius: BorderRadius.circular(22),
      child: Container(
        decoration: BoxDecoration(color: surface, borderRadius: BorderRadius.circular(22), border: Border.all(color: border)),
        child: CustomPaint(
          painter: CashflowCornerArcsPainter(mintColor: mint, coralColor: coralBar),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(18, 13, 18, 13),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(l10n.dashboardCashflowTitle, maxLines: 1, overflow: TextOverflow.ellipsis, style: GoogleFonts.plusJakartaSans(fontSize: 11, fontWeight: FontWeight.w600, color: AppColors.textMuted)),
                    ),
                    const SizedBox(width: 8),
                    Text(netText, maxLines: 1, style: GoogleFonts.plusJakartaSans(fontSize: 11, fontWeight: FontWeight.w700, color: netColor, fontFeatures: const [FontFeature.tabularFigures()])),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: CashflowFigureColumn(
                        tapKey: const Key('dashboard_card_earning'),
                        valueKey: const Key('inline_cashflow_in'),
                        semanticsId: 'dashboard_cashflow_income',
                        label: l10n.dashboardCardEarning,
                        amountText: earning > 0 ? '+${fmt.format(earning)}' : fmt.format(0),
                        icon: Icons.north_east_rounded,
                        iconColor: earning > 0 ? mint : AppColors.textSubtle,
                        labelColor: AppColors.textMuted,
                        valueColor: earning > 0 ? mint : AppColors.textPrimary,
                        isRightAligned: false,
                        isBalanceHidden: widget.isBalanceHidden,
                        onTap: widget.onTapEarning,
                      ),
                    ),
                    Container(width: 1, height: 24, margin: const EdgeInsets.symmetric(horizontal: 10), color: hairline),
                    Expanded(
                      child: CashflowFigureColumn(
                        tapKey: const Key('dashboard_card_spending'),
                        valueKey: const Key('inline_cashflow_out'),
                        semanticsId: 'dashboard_cashflow_expense',
                        label: outLabel,
                        amountText: spending > 0 ? '-${fmt.format(spending)}' : fmt.format(0),
                        icon: Icons.south_west_rounded,
                        iconColor: spending > 0 ? activeOutColor : AppColors.textSubtle,
                        labelColor: selected != null ? activeOutColor : AppColors.textMuted,
                        valueColor: activeOutColor,
                        isRightAligned: true,
                        isBalanceHidden: widget.isBalanceHidden,
                        onTap: widget.onTapSpending,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 11),
                PrecisionCashflowRibbon(earning: earning, spending: widget.insight.spending, mint: mint, coral: coralBar, track: hairline),
                if (cats.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 14,
                    runSpacing: 5,
                    children: [
                      for (var i = 0; i < cats.length; i++)
                        GestureDetector(
                          key: Key('spending_cat_bar_$i'),
                          behavior: HitTestBehavior.opaque,
                          onTap: () { HapticFeedback.selectionClick(); setState(() => _selectedIndex = _selectedIndex == i ? null : i); },
                          child: AnimatedOpacity(
                            duration: const Duration(milliseconds: 160),
                            opacity: activeIdx != null && activeIdx != i ? 0.36 : 1.0,
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Container(width: 5.5, height: 5.5, decoration: BoxDecoration(color: dots[i % dots.length], shape: BoxShape.circle)),
                                const SizedBox(width: 5),
                                Text(
                                  widget.isBalanceHidden ? _shortCategory(context, cats[i]) : '${_shortCategory(context, cats[i])} ${compactCardAmount(cats[i].amount, fmt)}',
                                  style: GoogleFonts.plusJakartaSans(fontSize: 10, fontWeight: activeIdx == i ? FontWeight.w700 : FontWeight.w500, color: activeIdx == i ? AppColors.textPrimary : AppColors.textMuted, fontFeatures: const [FontFeature.tabularFigures()]),
                                ),
                              ],
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}
