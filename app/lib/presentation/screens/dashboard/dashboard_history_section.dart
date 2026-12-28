import 'package:flutter/material.dart';

import '../../../core/l10n/locale_notifier.dart';
import '../../../data/database/app_database.dart';
import '../../../domain/services/dashboard_cashflow_insight_service.dart';
import '../../modals/all_transactions_modal.dart';
import '../../modals/report/financial_report_tab.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_typography.dart';
import '../../widgets/dashboard/empty_vault_ledger_illustration.dart';
import '../../widgets/inline_cashflow_strip.dart';
import '../../widgets/overlapping_deck.dart';
import 'dashboard_cashflow_ledger_card.dart';
import 'dashboard_cashflow_sheets.dart';
import 'dashboard_split_bill_strip.dart';

/// V2 Dashboard history section uniting the calm Arus Kas ledger card,
/// optional single-line Split Bill strip, bare Riwayat header with inline
/// search toggle, bespoke empty illustration, and full unclipped card deck.
class DashboardHistorySection extends StatefulWidget {
  final String searchQuery;
  final bool isFiltering, isBalanceHidden, isSearchOpen;
  final String? walletFilter;
  final VoidCallback? onToggleSearch;
  final Widget? searchBar;
  final double? monthlyIncomeTarget;
  final List<TransactionEntry> filteredTransactions, allTransactions;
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
    this.isSearchOpen = false,
    this.onToggleSearch,
    this.searchBar,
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
    final visible = widget.filteredTransactions;
    final pendingReceivables = widget.isFiltering ? const <ReceivableEntry>[] : widget.receivables.where((r) => !r.isDeleted && !r.isSettled).toList();
    final totals = InlineCashflowTotals.fromTransactions(visible, receivables: widget.receivables, walletId: widget.walletFilter);
    final insight = DashboardCashflowInsightService.compute(
      earning: totals.income, spending: totals.expense, filteredTransactions: visible, allTransactions: widget.allTransactions,
      wallets: widget.wallets, categories: widget.categories ?? const [], receivables: widget.receivables,
      isFiltering: widget.isFiltering, walletFilter: widget.walletFilter, monthlyIncomeTarget: widget.monthlyIncomeTarget,
    );
    final expandedIdx = _expandedTxId != null ? visible.indexWhere((t) => t.id == _expandedTxId) : -1;
    final deckHeight = !hasTxs ? (widget.isFiltering ? 180.0 : 284.0) : OverlappingDeckItem.naturalDeckHeight(visible.length, expandedIndex: expandedIdx, bottomPadding: 14.0);
    final showSearch = widget.searchBar != null && (widget.isSearchOpen || widget.isFiltering);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: DashboardCashflowLedgerCard(
            insight: insight, isBalanceHidden: widget.isBalanceHidden,
            onTapEarning: () => showDashboardReportSheet(context, initialFlowType: ReportFlowType.income),
            onTapSpending: () => showDashboardReportSheet(context, initialFlowType: ReportFlowType.expense),
          ),
        ),
        if (pendingReceivables.isNotEmpty)
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
            child: DashboardSplitBillStrip(pendingReceivables: pendingReceivables, isBalanceHidden: widget.isBalanceHidden, onTap: () => showSplitReceivablesSheet(context)),
          ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
          child: Row(
            children: [
              Expanded(
                child: Row(
                  children: [
                    Flexible(child: Text(widget.searchQuery.isNotEmpty ? l10n.dashboardSearchResults(visible.length) : l10n.dashboardHistoryShortTitle, style: AppTypography.sectionTitle, overflow: TextOverflow.ellipsis)),
                    if (!widget.isFiltering) ...[
                      const SizedBox(width: 8),
                      Text(l10n.dashboardHistoryCountToday(visible.length), style: AppTypography.listSubtitle.copyWith(fontSize: 11, color: AppColors.textSubtle, fontFeatures: const [FontFeature.tabularFigures()])),
                    ],
                  ],
                ),
              ),
              if (widget.onToggleSearch != null)
                GestureDetector(
                  key: const Key('dashboard_inline_search_toggle'),
                  behavior: HitTestBehavior.opaque,
                  onTap: widget.onToggleSearch,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    child: Icon(showSearch ? Icons.close_rounded : Icons.search_rounded, size: 18, color: showSearch ? AppColors.textAccent : AppColors.textMuted),
                  ),
                ),
              const SizedBox(width: 4),
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => AllTransactionsModal.show(context, allTransactions: widget.allTransactions, wallets: widget.wallets),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                  child: Text(l10n.dashboardViewAll, style: AppTypography.cardMetricLabel.copyWith(color: AppColors.textAccent, fontSize: 12, fontWeight: FontWeight.w700)),
                ),
              ),
            ],
          ),
        ),
        AnimatedSize(
          duration: const Duration(milliseconds: 220), curve: Curves.easeOutCubic,
          child: showSearch ? Padding(padding: const EdgeInsets.only(bottom: 10), child: widget.searchBar!) : const SizedBox.shrink(),
        ),
        AnimatedContainer(
          duration: const Duration(milliseconds: 250), curve: Curves.easeOutCubic, height: deckHeight,
          child: Hero(
            tag: 'expense_history_card_history',
            flightShuttleBuilder: (flightContext, animation, flightDirection, fromHeroContext, toHeroContext) =>
                Material(color: Colors.transparent, child: toHeroContext.widget),
            child: !hasTxs
                ? _buildEmptyState(l10n)
                : StackedCardDeckScrollList(
                    transactions: visible, allTransactions: widget.allTransactions, wallets: widget.wallets,
                    categories: widget.categories, pockets: widget.pockets, expandedTxId: _expandedTxId,
                    onToggleExpand: (id) => setState(() => _expandedTxId = id), bottomPadding: 14.0, enableInternalScroll: true,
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

  Widget _buildEmptyState(dynamic l10n) {
    if (widget.isFiltering) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [Icon(Icons.search_off_rounded, size: 36, color: AppColors.textSubtle), const SizedBox(height: 8), Text(l10n.dashboardNoMatchingTx, style: AppTypography.listSubtitle)],
        ),
      );
    }
    return Center(
      child: LayoutBuilder(
        builder: (context, constraints) {
          final w = constraints.maxWidth.isFinite && constraints.maxWidth > 0 ? constraints.maxWidth : 320.0;
          return FittedBox(
            fit: BoxFit.scaleDown,
            child: SizedBox(
              width: w,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 8),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    EmptyVaultLedgerIllustration(isDark: AppColors.isDark),
                    const SizedBox(height: 14),
                    Text(l10n.dashboardNoTxToday, textAlign: TextAlign.center, style: AppTypography.listTitle.copyWith(fontSize: 14.5, fontWeight: FontWeight.w700)),
                    const SizedBox(height: 6),
                    Text(l10n.dashboardEmptyTodayHint, textAlign: TextAlign.center, style: AppTypography.listSubtitle.copyWith(height: 1.4)),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
