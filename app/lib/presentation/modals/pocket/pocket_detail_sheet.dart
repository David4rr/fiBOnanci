import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../bloc/finance/finance_bloc.dart';
import '../../../bloc/finance/finance_state.dart';
import '../../../core/formatters/app_currency.dart';
import '../../../core/l10n/locale_notifier.dart';
import '../../../data/database/app_database.dart';
import '../../../domain/services/pocket_ledger_matcher.dart';
import '../../theme/app_colors.dart';
import '../../widgets/common/common_widgets.dart';
import '../../widgets/common/transaction_window_loader.dart';
import '../../widgets/pocket_card_theme.dart';
import '../../widgets/transaction_detail_modal.dart';
import 'pocket_detail_tab.dart';
import 'pocket_detail_views.dart';
import 'pocket_transfer_form.dart';

class PocketDetailSheet extends StatefulWidget {
  final PocketEntry pocket;
  final int initialTab;
  final bool initialIsDeposit;
  const PocketDetailSheet({super.key, required this.pocket, this.initialTab = 0, this.initialIsDeposit = true});

  @override
  State<PocketDetailSheet> createState() => _PocketDetailSheetState();
}

class _PocketDetailSheetState extends State<PocketDetailSheet> {
  final _sheetKey = GlobalKey<ExpandableModalSheetState>();
  late final PageController _pageController;
  late int _currentTab, _subTab;
  late bool _isDeposit;
  String? _selectedTransactionId;
  @override
  void initState() {
    super.initState();
    _currentTab = widget.initialTab;
    _subTab = widget.initialTab != 0 ? widget.initialTab : 1;
    _isDeposit = widget.initialIsDeposit;
    _pageController = PageController(initialPage: widget.initialTab == 0 ? 0 : 1);
  }

  @override
  void dispose() { _pageController.dispose(); super.dispose(); }
  void _goToTransfer({required bool isDeposit}) {
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() { _isDeposit = isDeposit; _subTab = 1; _currentTab = 1; });
    SmoothPageView.animateTo(_pageController, 1);
  }

  void _goToEditTx(TransactionEntry tx) {
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() { _selectedTransactionId = tx.id; _subTab = 2; _currentTab = 2; });
    SmoothPageView.animateTo(_pageController, 1);
  }

  void _goToDetails() {
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() => _currentTab = 0);
    SmoothPageView.animateTo(_pageController, 0);
  }
  String _getTitle(PocketEntry latestPocket) {
    final l10n = AppL10n.of(context);
    if (_currentTab == 1) return _isDeposit ? l10n.pocketDepositSheetTitle : l10n.pocketWithdrawSheetTitle;
    if (_currentTab == 2) return l10n.txEditTitle;
    return latestPocket.name;
  }

  String _getSubtitle(PocketEntry latestPocket, TransactionEntry? selectedTx) {
    final l10n = AppL10n.of(context);
    if (_currentTab == 1) {
      return _isDeposit
          ? l10n.pocketDepositSheetSub(latestPocket.name)
          : l10n.pocketWithdrawSheetSub(latestPocket.name);
    }
    if (_currentTab == 2) {
      final notes = selectedTx?.notes?.trim();
      return notes != null && notes.isNotEmpty ? notes : l10n.txEditSubDefault;
    }
    final target = latestPocket.targetAmount;
    if (target != null && target > 0) {
      return '${getPocketTypeLabel(latestPocket.type, l10n)} • Target: ${AppCurrency.read(context).format(target)}';
    }
    return getPocketTypeLabel(latestPocket.type, l10n);
  }
  IconData get _closeIcon => (_currentTab == 0 || (widget.initialTab == 1 && _currentTab == 1))
      ? Icons.keyboard_arrow_down_rounded
      : Icons.keyboard_arrow_left_rounded;

  void _handleClose() => (_currentTab == 0 || (widget.initialTab == 1 && _currentTab == 1))
      ? Navigator.of(context).pop()
      : _goToDetails();

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<FinanceBloc, FinanceState>(builder: (context, state) {
      final latestPocket = state.pockets.firstWhere((p) => p.id == widget.pocket.id, orElse: () => widget.pocket);
      final pocketIdx = state.pockets.indexWhere((p) => p.id == latestPocket.id);
      final themeConfig = PocketCardThemeConfig.resolve(latestPocket, pocketIdx >= 0 ? pocketIdx : 0, allPockets: state.pockets);
      final pocketColor = themeConfig.backgroundColor;
      final fallbackPocketTxs = state.transactions.where((tx) => PocketLedgerMatcher.matchesPocket(tx, latestPocket.id)).toList();
      return ScopedTransactionsLoader(
        state: state, scopeKey: 'pocket_${latestPocket.id}', initialTransactions: fallbackPocketTxs,
        loader: (ctx) => TransactionWindowLoader.loadPocket(ctx, latestPocket.id),
        builder: (ctx, pocketTxs) {
          final selectedTx = _selectedTransactionId == null ? null : (pocketTxs.where((t) => t.id == _selectedTransactionId && !t.isDeleted).firstOrNull ?? state.transactions.where((t) => t.id == _selectedTransactionId && !t.isDeleted).firstOrNull);
          final canPop = _currentTab == 0 || (widget.initialTab == 1 && _currentTab == 1);
          return PopScope(
          canPop: canPop,
          onPopInvokedWithResult: (didPop, _) {
            if (!didPop) _goToDetails();
          },
          child: ExpandableModalSheet(
            key: _sheetKey,
            initialChildSize: 1.0,
            minChildSize: 0.25,
            maxChildSize: 1.0,
            snapSizes: const [1.0],
            backgroundColor: AppColors.canvasBg,
            builder: (ctx, scrollController, currentSize) {
              return Column(
                children: [
                  GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onVerticalDragStart: (d) => _sheetKey.currentState?.handleHeaderDragStart(d),
                    onVerticalDragUpdate: (d) => _sheetKey.currentState?.handleHeaderDragUpdate(d),
                    onVerticalDragEnd: (d) => _sheetKey.currentState?.handleHeaderDragEnd(d),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        SizedBox(
                          height: 24,
                          child: AnimatedSwitcher(
                            duration: SmoothPageView.defaultDuration,
                            child: _currentTab == 0
                                ? const Center(key: ValueKey('pocket_grab'), child: ModalGrabHandle(padding: EdgeInsets.zero))
                                : const SizedBox.shrink(key: ValueKey('pocket_no_grab')),
                          ),
                        ),
                        ModalHeader(
                          padding: const EdgeInsets.fromLTRB(20, 4, 20, 12),
                          title: _getTitle(latestPocket),
                          subtitle: _getSubtitle(latestPocket, selectedTx),
                          closeIcon: _closeIcon,
                          onClose: _handleClose,
                        ),
                      ],
                    ),
                  ),
                  Expanded(
                    child: SmoothPageView(
                      controller: _pageController,
                      children: [
                        PocketDetailTab(
                          pocket: latestPocket,
                          pocketColor: pocketColor,
                          themeConfig: themeConfig,
                          transactions: pocketTxs,
                          wallets: state.wallets,
                          currencyFormatter: AppCurrency.forCode(state.profile.currency),
                          scrollController: scrollController,
                          onDeposit: () => _goToTransfer(isDeposit: true),
                          onWithdraw: () => _goToTransfer(isDeposit: false),
                          onEditTransaction: _goToEditTx,
                        ),
                        (_subTab == 2 && selectedTx != null)
                            ? TransactionDetailModal(
                                key: ValueKey(selectedTx.id),
                                transaction: selectedTx,
                                isInline: true,
                                onClose: _goToDetails,
                                onSaved: _goToDetails,
                                onDeleted: _goToDetails,
                              )
                            : SingleChildScrollView(
                                controller: scrollController,
                                padding: EdgeInsets.fromLTRB(24, 0, 24, 24 + MediaQuery.of(context).viewInsets.bottom),
                                child: PocketTransferForm(
                                  key: ValueKey('transfer_${_isDeposit}_${latestPocket.id}'),
                                  pocket: latestPocket,
                                  isDeposit: _isDeposit,
                                  onSuccess: _handleClose,
                                ),
                              ),
                      ],
                    ),
                  ),
                ],
              );
            },
          ),
        );
          },
        );
      },
    );
  }
}
