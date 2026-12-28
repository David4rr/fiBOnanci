import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../bloc/finance/finance_bloc.dart';
import '../../../bloc/finance/finance_state.dart';
import '../../../core/formatters/app_currency.dart';
import '../../../data/database/app_database.dart';
import '../../../domain/services/pocket_ledger_matcher.dart';
import '../../../domain/services/safe_to_spend_service.dart';
import '../../../l10n/app_localizations.dart';
import '../../screens/subscription_screen.dart';
import '../../widgets/common/status_bar_blur_scroll_host.dart';
import '../../widgets/common/transaction_window_loader.dart';
import '../../widgets/pocket_card_theme.dart';
import '../../widgets/transaction_detail_modal.dart';
import '../add_pocket_modal.dart';
import '../pocket/pocket_detail_tab.dart';
import '../pocket/pocket_detail_views.dart';
import '../pocket/pocket_transfer_form.dart';
import '../safe_to_spend_modal.dart';

/// Inline sub-routes inside [FinancialHealthTab] / [ProfileModal] (no stacked modals).
enum HealthSubRoute {
  subscriptions,
  pocketDetail,
  addPocket,
  safeToSpend;

  String localizedTitle(AppLocalizations l10n, {PocketEntry? emergencyPocket}) => switch (this) {
    HealthSubRoute.subscriptions => l10n.subsTitle,
    HealthSubRoute.pocketDetail => emergencyPocket?.name ?? l10n.addPocketTitle,
    HealthSubRoute.addPocket => l10n.addPocketTitle,
    HealthSubRoute.safeToSpend => 'Smart Safe-to-Spend',
  };

  String localizedSubtitle(AppLocalizations l10n, FinanceState state, {PocketEntry? emergencyPocket}) => switch (this) {
    HealthSubRoute.subscriptions => l10n.subsRegisteredCount(SubscriptionScreen.countActive(state.subscriptions)),
    HealthSubRoute.pocketDetail => emergencyPocket != null ? getPocketTypeLabel(emergencyPocket.type, l10n) : l10n.financialHealthTitle,
    HealthSubRoute.addPocket => l10n.addPocketSubtitle,
    HealthSubRoute.safeToSpend => l10n.stsStatusPrefix(switch (state.metrics.healthStatus) {
      FinancialHealthStatus.comfortable => l10n.healthStatusComfortable,
      FinancialHealthStatus.caution => l10n.healthStatusCaution,
      FinancialHealthStatus.deficit => l10n.healthStatusDeficit,
    }),
  };
}

class HealthSubPageView extends StatefulWidget {
  final HealthSubRoute route;
  final String initialPocketType;
  final VoidCallback onClose;

  const HealthSubPageView({
    super.key,
    required this.route,
    this.initialPocketType = 'emergency',
    required this.onClose,
  });

  @override
  State<HealthSubPageView> createState() => _HealthSubPageViewState();
}

class _HealthSubPageViewState extends State<HealthSubPageView> {
  bool? _transferIsDeposit;
  TransactionEntry? _editingTx;

  @override
  void didUpdateWidget(covariant HealthSubPageView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.route != widget.route) {
      _transferIsDeposit = null;
      _editingTx = null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final topInset = FloatingTopBarInset.topOf(context);
    final bottomPad = 28.0 + MediaQuery.of(context).viewInsets.bottom;

    return BlocBuilder<FinanceBloc, FinanceState>(
      builder: (context, state) {
        return switch (widget.route) {
          HealthSubRoute.subscriptions => Padding(
              padding: EdgeInsets.only(top: topInset),
              child: const SubscriptionScreen(showHeader: false),
            ),
          HealthSubRoute.safeToSpend => SingleChildScrollView(
              physics: const BouncingScrollPhysics(),
              padding: EdgeInsets.fromLTRB(20, 12 + topInset, 20, bottomPad),
              child: SafeToSpendModal.buildContent(context, state.wallets, isInline: true),
            ),
          HealthSubRoute.addPocket => SingleChildScrollView(
              physics: const BouncingScrollPhysics(),
              padding: EdgeInsets.fromLTRB(20, 12 + topInset, 20, bottomPad),
              child: AddPocketSheetContent(
                initialType: widget.initialPocketType,
                isInline: true,
                onDone: widget.onClose,
              ),
            ),
          HealthSubRoute.pocketDetail => _buildInlinePocket(context, state, topInset, bottomPad),
        };
      },
    );
  }

  Widget _buildInlinePocket(BuildContext context, FinanceState state, double topInset, double bottomPad) {
    final emergency = state.pockets.where((p) => !p.isDeleted && p.type == 'emergency').firstOrNull;
    if (emergency == null) {
      return SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        padding: EdgeInsets.fromLTRB(20, 12 + topInset, 20, bottomPad),
        child: AddPocketSheetContent(initialType: widget.initialPocketType, isInline: true, onDone: widget.onClose),
      );
    }
    if (_editingTx != null) {
      return Padding(
        padding: EdgeInsets.only(top: topInset),
        child: TransactionDetailModal(
          key: ValueKey('health_tx_${_editingTx!.id}'),
          transaction: _editingTx!,
          isInline: true,
          onClose: () => setState(() => _editingTx = null),
          onSaved: () => setState(() => _editingTx = null),
          onDeleted: () => setState(() => _editingTx = null),
        ),
      );
    }
    if (_transferIsDeposit != null) {
      return SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        padding: EdgeInsets.fromLTRB(24, 12 + topInset, 24, bottomPad),
        child: PocketTransferForm(
          key: ValueKey('health_transfer_${_transferIsDeposit}_${emergency.id}'),
          pocket: emergency,
          isDeposit: _transferIsDeposit!,
          onSuccess: () => setState(() => _transferIsDeposit = null),
        ),
      );
    }
    final idx = state.pockets.indexWhere((p) => p.id == emergency.id);
    final theme = PocketCardThemeConfig.resolve(emergency, idx >= 0 ? idx : 0, allPockets: state.pockets);
    final initialTxs = state.transactions.where((t) => PocketLedgerMatcher.matchesPocket(t, emergency.id)).toList();
    return ScopedTransactionsLoader(
      state: state,
      scopeKey: 'health_pocket_${emergency.id}',
      initialTransactions: initialTxs,
      loader: (ctx) => TransactionWindowLoader.loadPocket(ctx, emergency.id),
      builder: (ctx, txs) => PocketDetailTab(
        pocket: emergency,
        pocketColor: theme.backgroundColor,
        themeConfig: theme,
        transactions: txs,
        wallets: state.wallets,
        currencyFormatter: AppCurrency.forCode(state.profile.currency),
        onDeposit: () => setState(() => _transferIsDeposit = true),
        onWithdraw: () => setState(() => _transferIsDeposit = false),
        onEditTransaction: (tx) => setState(() => _editingTx = tx),
      ),
    );
  }
}
