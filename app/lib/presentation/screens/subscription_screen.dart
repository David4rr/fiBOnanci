import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../bloc/finance/finance_bloc.dart';
import '../../bloc/finance/finance_state.dart';
import '../../core/l10n/locale_notifier.dart';
import '../../domain/services/subscription_deck_sorter.dart';
import '../theme/app_colors.dart';
import '../theme/app_typography.dart';
import '../widgets/subscription_stacked_deck.dart';
import 'subscription/subscription_card_detail_sheet.dart';
import 'subscription/subscription_summary_banner.dart';
import '../widgets/common/common_widgets.dart';

export 'subscription/subscription_card_detail_sheet.dart';
export 'subscription/subscription_summary_banner.dart';

class SubscriptionScreen extends StatefulWidget {
  final VoidCallback? onAddSubscription;

  const SubscriptionScreen({super.key, this.onAddSubscription});

  @override
  State<SubscriptionScreen> createState() => _SubscriptionScreenState();
}

class _SubscriptionScreenState extends State<SubscriptionScreen> {
  String _filter = 'all';
  String? _walletFilter;
  String _searchQuery = '';
  final _searchController = TextEditingController();

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppL10n.of(context);
    final now = DateTime.now();

    return Scaffold(
      backgroundColor: AppColors.canvasBg,
      body: SafeArea(
        bottom: false,
        child: BlocBuilder<FinanceBloc, FinanceState>(
          builder: (context, state) {
            final subscriptions = state.subscriptions;
            final wallets = state.wallets;
            bool isCompleted(sub) =>
                sub.status == 'completed' ||
                (sub.isInstallment && sub.totalCycles != null && sub.paidCycles >= sub.totalCycles!);
            final activeCount = subscriptions.where((s) => !isCompleted(s)).length;

            final filtered = subscriptions.where((sub) {
              final completed = isCompleted(sub);
              final isPaid = sub.lastPaidDate != null &&
                  sub.lastPaidDate!.year == now.year &&
                  sub.lastPaidDate!.month == now.month;

              if (_filter == 'all' && completed) return false;
              if (_filter == 'unpaid' && (isPaid || completed)) return false;
              if (_filter == 'paid' && !isPaid && !completed) return false;
              if (_walletFilter != null && sub.walletId != _walletFilter) return false;

              if (_searchQuery.isNotEmpty) {
                final matchTitle = sub.title.toLowerCase().contains(_searchQuery.toLowerCase());
                final wallet = wallets.firstWhere((w) => w.id == sub.walletId, orElse: () => wallets.first);
                final matchWallet = wallet.name.toLowerCase().contains(_searchQuery.toLowerCase());
                return matchTitle || matchWallet;
              }
              return true;
            }).toList();
            final deckData = SubscriptionDeckSorter.sortForDeck(filtered, referenceDate: now);

            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 16, 20, 8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        l10n.subsTitle,
                        style: AppTypography.modalTitle,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        l10n.subsRegisteredCount(activeCount),
                        style: AppTypography.modalSubtitle,
                      ),
                    ],
                  ),
                ),
                if (subscriptions.isEmpty)
                  Expanded(
                    child: Center(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(24, 0, 24, 80),
                        child: CardlessEmptyView(
                          icon: Icons.receipt_long_outlined,
                          title: l10n.subsEmptyTitle,
                          description: l10n.subsEmptyDesc,
                          hint: l10n.subsEmptyHint,
                        ),
                      ),
                    ),
                  )
                else ...[
                  SubscriptionSearchBar(
                    searchController: _searchController,
                    searchQuery: _searchQuery,
                    filter: _filter,
                    walletFilter: _walletFilter,
                    wallets: wallets,
                    onSearchChanged: (val) => setState(() => _searchQuery = val.trim().toLowerCase()),
                    onClearSearch: () {
                      _searchController.clear();
                      setState(() => _searchQuery = '');
                    },
                    onFilterApplied: (status, walletId) => setState(() {
                      _filter = status;
                      _walletFilter = walletId;
                    }),
                    onClearStatusFilter: () => setState(() => _filter = 'all'),
                    onClearWalletFilter: () => setState(() => _walletFilter = null),
                  ),
                  Expanded(
                    child: filtered.isEmpty
                        ? Center(
                            child: Padding(
                              padding: const EdgeInsets.fromLTRB(24, 0, 24, 80),
                              child: CardlessEmptyView(
                                icon: Icons.search_off_rounded,
                                title: AppL10n.of(context).subsNotFoundTitle,
                                description: _searchQuery.isNotEmpty
                                    ? AppL10n.of(context).subsNotFoundQuery(_searchQuery)
                                    : AppL10n.of(context).subsNotFoundFilter,
                              ),
                            ),
                          )
                        : SubscriptionStackedDeck(
                            subscriptions: deckData.items,
                            initialFocusIndex: deckData.focusIndex,
                            wallets: wallets,
                            onTapCard: (sub, wallet, index) => SubscriptionCardDetailSheet.show(context, sub, wallet, indexOverride: index),
                          ),
                  ),
                ],
              ],
            );
          },
        ),
      ),
    );
  }
}
