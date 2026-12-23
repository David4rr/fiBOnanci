import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../data/database/app_database.dart';
import '../../widgets/common/common_widgets.dart';
import 'tactile_hero_card.dart';
import 'wallet_detail_actions_and_chart.dart';
import 'wallet_detail_history_section.dart';

class WalletDetailScrollView extends StatelessWidget {
  final ScrollController scrollController;
  final WalletEntry wallet;
  final int cardIndex;
  final NumberFormat currencyFormatter;
  final Color cardColor;
  final List<WalletEntry> allWallets;
  final List<TransactionEntry> transactions;
  final List<TransactionEntry> filteredTx;
  final List<ReceivableEntry> receivables;
  final TextEditingController searchController;
  final String searchQuery;
  final WalletTxFilter selectedFilter;
  final ValueChanged<String> onSearchChanged;
  final VoidCallback onClearSearch;
  final ValueChanged<WalletTxFilter> onFilterChanged;
  final VoidCallback? onEditBalance;
  final VoidCallback? onAddTransaction;
  final ValueChanged<TransactionEntry>? onEditTransaction;

  const WalletDetailScrollView({
    super.key,
    required this.scrollController,
    required this.wallet,
    required this.cardIndex,
    required this.currencyFormatter,
    required this.cardColor,
    required this.allWallets,
    required this.transactions,
    required this.filteredTx,
    this.receivables = const [],
    required this.searchController,
    required this.searchQuery,
    required this.selectedFilter,
    required this.onSearchChanged,
    required this.onClearSearch,
    required this.onFilterChanged,
    this.onEditBalance,
    this.onAddTransaction,
    this.onEditTransaction,
  });

  @override
  Widget build(BuildContext context) {
    return CustomScrollView(
      // ignore: deprecated_member_use
      cacheExtent: 800,
      physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
      slivers: [
        SliverToBoxAdapter(
          child: RepaintBoundary(
            child: Padding(
              padding: EdgeInsets.fromLTRB(20, 4 + FloatingTopBarInset.topOf(context), 20, 0),
              child: Center(
                child: TactileHeroCard(
                  wallet: wallet,
                  cardIndex: cardIndex >= 0 ? cardIndex : 0,
                  fmt: currencyFormatter,
                  cardColor: cardColor,
                  allWallets: allWallets,
                ),
              ),
            ),
          ),
        ),
        const SliverToBoxAdapter(child: SizedBox(height: 16)),
        SliverToBoxAdapter(
          child: RepaintBoundary(
            child: WalletDetailActionsAndChart(
              wallet: wallet,
              cardColor: cardColor,
              transactions: transactions,
              onEditBalance: onEditBalance,
              onAddTransaction: onAddTransaction,
            ),
          ),
        ),
        const SliverToBoxAdapter(child: SizedBox(height: 14)),
        WalletDetailHistorySection(
          wallet: wallet,
          filteredTx: filteredTx,
          receivables: receivables,
          searchController: searchController,
          searchQuery: searchQuery,
          selectedFilter: selectedFilter,
          currencyFormatter: currencyFormatter,
          onSearchChanged: onSearchChanged,
          onClearSearch: onClearSearch,
          onFilterChanged: onFilterChanged,
          onEditTransaction: onEditTransaction,
        ),
        const SliverToBoxAdapter(child: SizedBox(height: 32)),
      ],
    );
  }
}
