import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';

import '../../bloc/finance/finance_bloc.dart';
import '../../bloc/finance/finance_state.dart';
import '../../core/l10n/locale_notifier.dart';
import '../../data/database/app_database.dart';
import '../widgets/wallet_card.dart';
import '../widgets/common/common_widgets.dart';
import '../widgets/common/transaction_window_loader.dart';
import 'wallet_detail/wallet_detail_app_bar.dart';
import 'wallet_detail/wallet_detail_history_section.dart';
import 'wallet_detail/wallet_detail_modal_route.dart';
import 'wallet_detail/wallet_detail_page_view.dart';
export 'wallet_detail/tactile_hero_card.dart';
export 'wallet_detail/wallet_detail_actions_and_chart.dart';
export 'wallet_detail/wallet_detail_app_bar.dart';
export 'wallet_detail/wallet_detail_edit_tab.dart';
export 'wallet_detail/wallet_detail_history_section.dart';
export 'wallet_detail/wallet_detail_modal_route.dart';
export 'wallet_detail/wallet_detail_page_view.dart';
export 'wallet_detail/wallet_detail_scroll_view.dart';

class WalletDetailScreen extends StatefulWidget {
  final String walletId;
  final NumberFormat currencyFormatter;
  final double initialChildSize;

  const WalletDetailScreen({
    super.key,
    required this.walletId,
    required this.currencyFormatter,
    this.initialChildSize = 1.0,
  });

  static Future<void> show(BuildContext context, {required WalletEntry wallet, double initialChildSize = 1.0}) =>
      WalletDetailModalRoute.show(context, wallet: wallet, initialChildSize: initialChildSize);

  static Future<void> push(BuildContext context, {required WalletEntry wallet, double initialChildSize = 1.0}) =>
      WalletDetailModalRoute.show(context, wallet: wallet, initialChildSize: initialChildSize);
  @override
  State<WalletDetailScreen> createState() => _WalletDetailScreenState();
}

class _WalletDetailScreenState extends State<WalletDetailScreen> {
  final _sheetKey = GlobalKey<ExpandableModalSheetState>();
  final _searchController = TextEditingController();
  late final PageController _pageController;
  final ValueNotifier<double> _headerOpacity = ValueNotifier<double>(0.0);
  WalletTxFilter _selectedFilter = WalletTxFilter.all;
  String _searchQuery = '';
  int _currentTab = 0, _subTab = 1;
  bool _isPickingApp = false;
  TransactionEntry? _selectedTransaction;

  @override
  void initState() {
    super.initState();
    _pageController = PageController(initialPage: 0);
  }

  @override
  void dispose() {
    _pageController.dispose();
    _headerOpacity.dispose();
    _searchController.dispose();
    super.dispose();
  }

  void _goToSubTab(int tab, [TransactionEntry? tx]) {
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      _isPickingApp = false;
      if (tx != null) _selectedTransaction = tx;
      if (tab != 0) _subTab = tab;
      _currentTab = tab;
    });
    SmoothPageView.animateTo(_pageController, tab == 0 ? 0 : 1);
  }

  void _goToEditTab() => _goToSubTab(1);
  void _goToAddTxTab() => _goToSubTab(2);
  void _goToEditTxTab(TransactionEntry tx) => _goToSubTab(3, tx);
  void _goToDetailsTab() => _goToSubTab(0);
  @override
  Widget build(BuildContext context) {
    return BlocBuilder<FinanceBloc, FinanceState>(
      builder: (context, state) {
        final wallet = state.wallets.firstWhere((w) => w.id == widget.walletId, orElse: () => state.wallets.first);
        final cardIndex = state.wallets.indexWhere((w) => w.id == widget.walletId);
        final cardColor = getWalletColor(cardIndex >= 0 ? cardIndex : 0, wallet.colorHex);
        final fallbackTx = state.transactions.where((tx) => tx.walletId == wallet.id || tx.destinationWalletId == wallet.id).toList();
        return ScopedTransactionsLoader(
          state: state, scopeKey: 'wallet_${wallet.id}', initialTransactions: fallbackTx,
          loader: (ctx) => TransactionWindowLoader.loadWallet(ctx, wallet.id),
          builder: (ctx, walletTx) {
        final filteredTx = walletTx.where((tx) {
          if (_selectedFilter == WalletTxFilter.income && tx.type != 'income' && (tx.type != 'transfer' || tx.destinationWalletId != wallet.id)) return false;
          if (_selectedFilter == WalletTxFilter.expense && tx.type != 'expense' && (tx.type != 'transfer' || tx.walletId != wallet.id)) return false;
          if (_selectedFilter == WalletTxFilter.transfer && tx.type != 'transfer') return false;
          if (_searchQuery.isNotEmpty) {
            final notes = (tx.notes ?? '').toLowerCase();
            final amountStr = widget.currencyFormatter.format(tx.amount).toLowerCase();
            if (!notes.contains(_searchQuery) && !amountStr.contains(_searchQuery)) return false;
          }
          return true;
        }).toList();

        return ExpandableModalSheet(
          key: _sheetKey,
          initialChildSize: widget.initialChildSize,
          minChildSize: 0.25,
          maxChildSize: 1.0,
          snapSizes: [widget.initialChildSize, 1.0],
          builder: (ctx, scrollController, currentSize) {
            return Column(
              children: [
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onVerticalDragStart: (d) => _sheetKey.currentState?.handleHeaderDragStart(d),
                  onVerticalDragUpdate: (d) => _sheetKey.currentState?.handleHeaderDragUpdate(d),
                  onVerticalDragEnd: (d) => _sheetKey.currentState?.handleHeaderDragEnd(d),
                  child: WalletDetailAppBar(
                    wallet: wallet,
                    headerBalanceOpacity: _headerOpacity.value,
                    headerOpacityListenable: _headerOpacity,
                    currencyFormatter: widget.currencyFormatter,
                    isEditing: _currentTab != 0,
                    onReturnToDetails: (_currentTab == 1 && _isPickingApp) ? () => setState(() => _isPickingApp = false) : _goToDetailsTab,
                    customTitle: (_currentTab == 1 && _isPickingApp)
                        ? AppL10n.of(context).walletDetailPickAppTitle
                        : (_currentTab == 1 ? AppL10n.of(context).walletDetailAdjustTitle(wallet.name) : (_currentTab == 2 ? AppL10n.of(context).walletDetailTxTitle : (_currentTab == 3 ? AppL10n.of(context).txEditTitle : null))),
                    customSubtitle: (_currentTab == 1 && _isPickingApp)
                        ? AppL10n.of(context).walletDetailPickAppSub
                        : (_currentTab == 1 ? AppL10n.of(context).walletDetailAdjustSub : (_currentTab == 2 ? AppL10n.of(context).walletDetailTxSub(wallet.name) : (_currentTab == 3 ? (_selectedTransaction?.notes?.isNotEmpty == true ? _selectedTransaction!.notes! : AppL10n.of(context).txEditSubDefault) : null))),
                  ),
                ),
                Expanded(
                  child: WalletDetailPageView(
                    pageController: _pageController,
                    activeSubTab: _subTab,
                    scrollController: scrollController,
                    wallet: wallet,
                    cardIndex: cardIndex >= 0 ? cardIndex : 0,
                    currencyFormatter: widget.currencyFormatter,
                    cardColor: cardColor,
                    allWallets: state.wallets,
                    transactions: walletTx,
                    filteredTx: filteredTx,
                    receivables: state.receivables,
                    searchController: _searchController,
                    searchQuery: _searchQuery,
                    selectedFilter: _selectedFilter,
                    onSearchChanged: (q) => setState(() => _searchQuery = q.trim().toLowerCase()),
                    onClearSearch: () {
                      _searchController.clear();
                      setState(() => _searchQuery = '');
                    },
                    onFilterChanged: (f) => setState(() => _selectedFilter = f),
                    onScrollOffsetChanged: (off) {
                      final next = (off / 160.0).clamp(0.0, 1.0);
                      if ((next - _headerOpacity.value).abs() > 0.01 || next == 0.0 || next == 1.0) {
                        _headerOpacity.value = next;
                      }
                    },
                    onEditBalance: _goToEditTab,
                    onAddTransaction: _goToAddTxTab,
                    onEditTransaction: _goToEditTxTab,
                    selectedTransaction: _selectedTransaction,
                    onReturnToDetails: _goToDetailsTab,
                    isPickingApp: _isPickingApp,
                    onPickingAppChanged: (val) => setState(() => _isPickingApp = val),
                  ),
                ),
              ],
            );
          },
        );
          },
        );
      },
    );
  }
}
