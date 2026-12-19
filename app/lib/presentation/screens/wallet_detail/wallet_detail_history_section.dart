import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';

import '../../../core/l10n/locale_notifier.dart';
import '../../../data/database/app_database.dart';
import '../../widgets/common/search_filter_chip.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_typography.dart';
import 'wallet_detail_search_bar.dart';
import 'wallet_detail_transaction_tile.dart';

export 'wallet_detail_search_bar.dart';

enum WalletTxFilter { all, income, expense, transfer }

class WalletDetailHistorySection extends StatelessWidget {
  final WalletEntry wallet;
  final List<TransactionEntry> filteredTx;
  final List<ReceivableEntry> receivables;
  final TextEditingController searchController;
  final String searchQuery;
  final WalletTxFilter selectedFilter;
  final NumberFormat currencyFormatter;
  final ValueChanged<String> onSearchChanged;
  final VoidCallback onClearSearch;
  final ValueChanged<WalletTxFilter> onFilterChanged;
  final ValueChanged<TransactionEntry>? onEditTransaction;

  const WalletDetailHistorySection({
    super.key,
    required this.wallet,
    required this.filteredTx,
    this.receivables = const [],
    required this.searchController,
    required this.searchQuery,
    required this.selectedFilter,
    required this.currencyFormatter,
    required this.onSearchChanged,
    required this.onClearSearch,
    required this.onFilterChanged,
    this.onEditTransaction,
  });

  String _getFilterTypeLabel(WalletTxFilter filter, BuildContext context) {
    final l10n = AppL10n.of(context);
    switch (filter) {
      case WalletTxFilter.income: return l10n.walletsFlowIn;
      case WalletTxFilter.expense: return l10n.walletsFlowOut;
      case WalletTxFilter.transfer: return l10n.txTypeTransfer;
      case WalletTxFilter.all: return l10n.filterAll;
    }
  }


  @override
  Widget build(BuildContext context) {
    return SliverMainAxisGroup(
      slivers: [
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
            child: WalletDetailSearchBar(
              searchController: searchController,
              searchQuery: searchQuery,
              selectedFilter: selectedFilter,
              onSearchChanged: onSearchChanged,
              onClearSearch: onClearSearch,
              onFilterChanged: onFilterChanged,
            ),
          ),
        ),
        if (selectedFilter != WalletTxFilter.all)
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 2),
              child: Row(
                children: [
                  SearchFilterChip(
                    label: _getFilterTypeLabel(selectedFilter, context).toUpperCase(),
                    onClear: () => onFilterChanged(WalletTxFilter.all),
                  ),
                ],
              ),
            ),
          ),
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 6),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Text(
                    searchQuery.isNotEmpty ? AppL10n.of(context).walletDetailSearchResults(filteredTx.length) : AppL10n.of(context).walletDetailHistoryTitle,
                    style: AppTypography.sectionTitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                Text(AppL10n.of(context).walletDetailTxCount(filteredTx.length), style: AppTypography.listSubtitle.copyWith(fontSize: 12)),
              ],
            ),
          ),
        ),
        if (filteredTx.isEmpty)
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 36),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: AppColors.surfaceSubtle,
                      border: Border.all(color: AppColors.borderSubtle),
                    ),
                    child: Center(
                      child: Icon(
                        searchQuery.isNotEmpty ? Icons.search_off_rounded : Icons.receipt_long_outlined,
                        size: 20,
                        color: AppColors.textSubtle,
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    searchQuery.isNotEmpty ? AppL10n.of(context).walletDetailNoMatch : AppL10n.of(context).walletDetailNoMutations,
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 13.0,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textMuted,
                    ),
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
          )
        else
          SliverList(
            delegate: SliverChildBuilderDelegate(
              (context, index) {
                final tx = filteredTx[index];
                final linked = receivables.where((r) => !r.isDeleted && r.transactionId == tx.id).toList();
                return WalletDetailTransactionTile(
                  key: ValueKey(tx.id),
                  tx: tx,
                  walletId: wallet.id,
                  currencyFormatter: currencyFormatter,
                  onEditTransaction: onEditTransaction,
                  linkedReceivables: linked,
                );
              },
              childCount: filteredTx.length,
            ),
          ),
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 24, 20, 48),
            child: Center(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 7),
                decoration: BoxDecoration(color: AppColors.canvasCardSurface, borderRadius: BorderRadius.circular(20), border: Border.all(color: AppColors.canvasBorder, width: 0.8)),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(width: 6, height: 6, decoration: const BoxDecoration(shape: BoxShape.circle, color: AppColors.neoMint)),
                    const SizedBox(width: 8),
                    Text(AppL10n.of(context).walletDetailOfflineBadge, style: GoogleFonts.plusJakartaSans(fontSize: 11, fontWeight: FontWeight.w600, color: AppColors.textMuted)),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
