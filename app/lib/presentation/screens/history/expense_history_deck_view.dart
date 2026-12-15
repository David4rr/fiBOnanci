import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../core/l10n/locale_notifier.dart';
import '../../../data/database/app_database.dart';
import '../../theme/app_colors.dart';
import '../../widgets/inline_cashflow_strip.dart';
import '../../widgets/overlapping_deck.dart';
import 'daily_calendar_bar.dart';

class ExpenseHistoryDeckView extends StatelessWidget {
  final bool isFiltering;
  final String searchQuery;
  final List<TransactionEntry> filtered;
  final List<String> sortedDays;
  final String currentDayKey;
  final List<TransactionEntry> currentDayTxs;
  final List<TransactionEntry> allTransactions;
  final List<WalletEntry> wallets;
  final List<CategoryEntry>? categories;
  final List<PocketEntry>? pockets;
  final List<ReceivableEntry> receivables;
  final ValueChanged<TransactionEntry>? onManageTransaction;
  final GestureDragUpdateCallback? onDownwardDrag;
  final GestureDragEndCallback? onDownwardDragEnd;

  const ExpenseHistoryDeckView({
    super.key, required this.isFiltering, required this.searchQuery, required this.filtered,
    required this.sortedDays, required this.currentDayKey, required this.currentDayTxs,
    required this.allTransactions, required this.wallets,
    this.categories, this.pockets, this.receivables = const [],
    this.onManageTransaction,
    this.onDownwardDrag, this.onDownwardDragEnd,
  });
  @override
  Widget build(BuildContext context) {
    final isToday = currentDayKey.isNotEmpty && DailyDateHelper.formatDayTabLabel(currentDayKey) == 'Hari Ini';
    final listToDisplay = isFiltering ? filtered : currentDayTxs;
    final totals = InlineCashflowTotals.fromTransactions(listToDisplay, receivables: receivables);

    return Expanded(
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 8, 20, 4),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                if (isFiltering)
                  Text(
                    searchQuery.isNotEmpty ? AppL10n.of(context).historySearchCount(filtered.length) : AppL10n.of(context).historyFilterCount(filtered.length),
                    style: GoogleFonts.plusJakartaSans(fontSize: 11, fontWeight: FontWeight.w700, color: AppColors.textAccent),
                  )
                else if (sortedDays.isNotEmpty) ...[
                  Text(
                    DailyDateHelper.formatDayTabLabel(currentDayKey).toUpperCase(),
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 1.0,
                      color: isToday ? AppColors.textAccent : AppColors.textWhite,
                    ),
                  ),
                  Text(
                    AppL10n.of(context).historyDayTxCount(currentDayTxs.length),
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.8,
                      color: isToday ? AppColors.textAccent : AppColors.textMuted,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (!totals.isEmpty)
            InlineCashflowStrip(
              income: totals.income,
              expense: totals.expense,
              padding: const EdgeInsets.fromLTRB(20, 2, 20, 2),
            ),
          const SizedBox(height: 6),
          Expanded(
            child: Hero(
              tag: 'expense_history_card_history',
              flightShuttleBuilder: (flightContext, animation, flightDirection, fromHeroContext, toHeroContext) {
                return Material(color: Colors.transparent, child: toHeroContext.widget);
              },
              child: listToDisplay.isEmpty
                  ? GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onVerticalDragUpdate: onDownwardDrag,
                      onVerticalDragEnd: onDownwardDragEnd,
                      child: Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.receipt_long_outlined, size: 48, color: AppColors.textSubtle),
                            const SizedBox(height: 12),
                            Text(AppL10n.of(context).historyEmptyDate, style: GoogleFonts.plusJakartaSans(fontSize: 15, fontWeight: FontWeight.w700, color: AppColors.textWhite)),
                          ],
                        ),
                      ),
                    )
                  : StackedCardDeckScrollList(
                      transactions: listToDisplay,
                      allTransactions: allTransactions,
                      wallets: wallets,
                      categories: categories,
                      pockets: pockets,
                      onManageTransaction: onManageTransaction,
                      onDownwardDrag: onDownwardDrag,
                      onDownwardDragEnd: onDownwardDragEnd,
                    ),
            ),
          ),
        ],
      ),
    );
  }
}
