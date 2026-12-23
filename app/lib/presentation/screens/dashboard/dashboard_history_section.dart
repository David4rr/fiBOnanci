import 'package:flutter/material.dart';

import '../../../core/l10n/locale_notifier.dart';
import '../../../data/database/app_database.dart';
import '../../../domain/services/dashboard_cashflow_insight_service.dart';
import '../../modals/all_transactions_modal.dart';
import '../../modals/report/financial_report_tab.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_typography.dart';
import '../../widgets/inline_cashflow_strip.dart';
import '../../widgets/overlapping_deck.dart';
import 'dashboard_cashflow_carousel.dart';
import 'dashboard_cashflow_sheets.dart';

class DashboardHistorySection extends StatefulWidget {
  static const int maxPreviewCards = 5;

  final String searchQuery;
  final bool isFiltering;
  final String? walletFilter;
  final bool isBalanceHidden;
  final double? monthlyIncomeTarget;
  final List<TransactionEntry> filteredTransactions;
  final List<TransactionEntry> allTransactions;
  final List<WalletEntry> wallets;
  final List<CategoryEntry>? categories;
  final List<PocketEntry>? pockets;
  final List<ReceivableEntry> receivables;

  const DashboardHistorySection({
    super.key,
    required this.searchQuery,
    required this.isFiltering,
    this.walletFilter,
    this.isBalanceHidden = false,
    this.monthlyIncomeTarget,
    required this.filteredTransactions,
    required this.allTransactions,
    required this.wallets,
    this.categories,
    this.pockets,
    this.receivables = const [],
  });

  @override
  State<DashboardHistorySection> createState() => _DashboardHistorySectionState();
}

class _DashboardHistorySectionState extends State<DashboardHistorySection> {
  String? _expandedTxId;

  @override
  Widget build(BuildContext context) {
    final l10n = AppL10n.of(context);
    final hasTxs = widget.filteredTransactions.isNotEmpty;
    final visibleTransactions = widget.isFiltering
        ? widget.filteredTransactions
        : widget.filteredTransactions.take(DashboardHistorySection.maxPreviewCards).toList();
    final pendingReceivables = widget.isFiltering
        ? const <ReceivableEntry>[]
        : widget.receivables.where((r) => !r.isDeleted && !r.isSettled).toList();
    final totals = InlineCashflowTotals.fromTransactions(
      widget.filteredTransactions,
      receivables: widget.receivables,
      walletId: widget.walletFilter,
    );
    final insight = DashboardCashflowInsightService.compute(
      earning: totals.income,
      spending: totals.expense,
      filteredTransactions: widget.filteredTransactions,
      allTransactions: widget.allTransactions,
      wallets: widget.wallets,
      categories: widget.categories ?? const [],
      receivables: widget.receivables,
      isFiltering: widget.isFiltering,
      walletFilter: widget.walletFilter,
      monthlyIncomeTarget: widget.monthlyIncomeTarget,
    );
    final showCarousel = hasTxs || !totals.isEmpty || pendingReceivables.isNotEmpty;
    final expandedIdx = _expandedTxId != null ? visibleTransactions.indexWhere((t) => t.id == _expandedTxId) : -1;
    final cardListHeight = OverlappingDeckItem.naturalDeckHeight(
      visibleTransactions.length,
      expandedIndex: expandedIdx,
      bottomPadding: 14.0,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (showCarousel)
          DashboardCashflowCarousel(
            insight: insight,
            pendingReceivables: pendingReceivables,
            isBalanceHidden: widget.isBalanceHidden,
            padding: const EdgeInsets.fromLTRB(0, 4, 0, 8),
            onTapEarning: () => showDashboardReportSheet(context, initialFlowType: ReportFlowType.income),
            onTapSpending: () => showDashboardReportSheet(context, initialFlowType: ReportFlowType.expense),
            onTapSplitBill: () => showSplitReceivablesSheet(context),
          ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 6),
          child: Row(
            children: [
              Expanded(
                child: Row(
                  children: [
                    Flexible(
                      child: Text(
                        widget.searchQuery.isNotEmpty
                            ? l10n.dashboardSearchResults(widget.filteredTransactions.length)
                            : l10n.dashboardHistoryTitle,
                        style: AppTypography.sectionTitle,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    if (!widget.isFiltering) ...[
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                        decoration: BoxDecoration(
                          color: AppColors.surfaceSubtle,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          l10n.dashboardCashflowToday,
                          style: AppTypography.listSubtitle.copyWith(fontSize: 10, fontWeight: FontWeight.w600),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 8),
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => AllTransactionsModal.show(context, allTransactions: widget.allTransactions, wallets: widget.wallets),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                  child: Text(
                    l10n.dashboardViewAll,
                    style: AppTypography.cardMetricLabel.copyWith(
                      color: AppColors.textAccent,
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        AnimatedContainer(
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeOutCubic,
          height: cardListHeight,
          child: Hero(
            tag: 'expense_history_card_history',
            flightShuttleBuilder: (flightContext, animation, flightDirection, fromHeroContext, toHeroContext) {
              return Material(color: Colors.transparent, child: toHeroContext.widget);
            },
            child: !hasTxs
                ? Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(widget.isFiltering ? Icons.search_off_rounded : Icons.receipt_long_outlined, size: 36, color: AppColors.textSubtle),
                        const SizedBox(height: 8),
                        Text(widget.isFiltering ? l10n.dashboardNoMatchingTx : l10n.dashboardNoTxToday, style: AppTypography.listSubtitle),
                      ],
                    ),
                  )
                : StackedCardDeckScrollList(
                    transactions: visibleTransactions,
                    allTransactions: widget.allTransactions,
                    wallets: widget.wallets,
                    categories: widget.categories,
                    pockets: widget.pockets,
                    expandedTxId: _expandedTxId,
                    onToggleExpand: (id) => setState(() => _expandedTxId = id),
                    bottomPadding: 14.0,
                    enableInternalScroll: true,
                    onDownwardDrag: (d) {
                      final pos = Scrollable.maybeOf(context)?.position;
                      if (pos == null || !pos.hasPixels) return;
                      final delta = d.primaryDelta ?? 0.0;
                      if (delta > 0) pos.jumpTo((pos.pixels - delta).clamp(pos.minScrollExtent, pos.maxScrollExtent));
                    },
                  ),
          ),
        ),
      ],
    );
  }
}
