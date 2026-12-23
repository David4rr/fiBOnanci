import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../bloc/finance/finance_bloc.dart';
import '../../../bloc/finance/finance_state.dart';
import '../../../core/formatters/app_currency.dart';
import '../../../data/database/app_database.dart';
import '../../widgets/common/common_widgets.dart';
import 'subscription_detail_app_bar.dart';
import 'subscription_detail_content.dart';
import 'subscription_detail_edit_tab.dart';
import 'subscription_detail_modal_route.dart';

export 'subscription_detail_actions.dart';
export 'subscription_detail_app_bar.dart';
export 'subscription_detail_content.dart';
export 'subscription_detail_edit_tab.dart';
export 'subscription_detail_hero_card.dart';
export 'subscription_detail_modal_route.dart';
export 'subscription_detail_specs_card.dart';
/// Full-screen modal screen for subscription and installment details with
/// shared-component animations, reactive balance deduction, and gesture drag dismiss.
class SubscriptionDetailScreen extends StatefulWidget {
  final String subscriptionId;
  final WalletEntry initialWallet;
  final int? indexOverride;
  final double initialChildSize;

  const SubscriptionDetailScreen({
    super.key,
    required this.subscriptionId,
    required this.initialWallet,
    this.indexOverride,
    this.initialChildSize = 1.0,
  });

  static Future<void> show(
    BuildContext context, {
    required SubscriptionEntry subscription,
    required WalletEntry wallet,
    int? indexOverride,
    double initialChildSize = 1.0,
  }) {
    return SubscriptionDetailModalRoute.show(
      context,
      subscription: subscription,
      wallet: wallet,
      indexOverride: indexOverride,
      initialChildSize: initialChildSize,
    );
  }

  @override
  State<SubscriptionDetailScreen> createState() => _SubscriptionDetailScreenState();
}

class _SubscriptionDetailScreenState extends State<SubscriptionDetailScreen> {
  final _sheetKey = GlobalKey<ExpandableModalSheetState>();
  late final PageController _pageController;
  int _currentTab = 0;
  @override
  void initState() {
    super.initState();
    _pageController = PageController(initialPage: 0);
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  void _goToEditTab() {
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() => _currentTab = 1);
    SmoothPageView.animateTo(_pageController, 1);
  }

  void _goToDetailsTab() {
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() => _currentTab = 0);
    SmoothPageView.animateTo(_pageController, 0);
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<FinanceBloc, FinanceState>(
      builder: (context, state) {
        final currencyFormatter = AppCurrency.forCode(state.profile.currency);
        final subMatches = state.subscriptions.where((s) => s.id == widget.subscriptionId);
        if (subMatches.isEmpty) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) Navigator.of(context).maybePop();
          });
          return const SizedBox.shrink();
        }

        final sub = subMatches.first;
        final wallet = state.wallets.firstWhere(
          (w) => w.id == sub.walletId,
          orElse: () => widget.initialWallet,
        );
        final effectiveIndex = sub.cardThemeIndex ?? widget.indexOverride;

        return PopScope(
          canPop: _currentTab == 0,
          onPopInvokedWithResult: (didPop, result) {
            if (!didPop && _currentTab == 1) {
              _goToDetailsTab();
            }
          },
          child: ExpandableModalSheet(
            key: _sheetKey,
            initialChildSize: widget.initialChildSize,
            minChildSize: 0.25,
            maxChildSize: 1.0,
            snapSizes: [widget.initialChildSize, 1.0],
            safeAreaTop: false,
            builder: (ctx, scrollController, currentSize) {
              return StatusBarBlurScrollHost(
                resetKey: '$_currentTab',
                estimatedHeaderHeight: 84.0,
                floatingHeader: SubscriptionDetailAppBar(
                  subscription: sub,
                  currencyFormatter: currencyFormatter,
                  isEditing: _currentTab == 1,
                  onReturnToDetails: _goToDetailsTab,
                  onDragUpdate: (d) => _sheetKey.currentState?.handleHeaderDragUpdate(d),
                  onDragEnd: (d) => _sheetKey.currentState?.handleHeaderDragEnd(d),
                ),
                child: Builder(
                  builder: (innerCtx) => SmoothPageView(
                    controller: _pageController,
                    allowImplicitScrolling: false,
                    children: [
                      SubscriptionDetailContent(
                        subscription: sub,
                        wallet: wallet,
                        indexOverride: effectiveIndex,
                        currencyFormatter: currencyFormatter,
                        scrollController: scrollController,
                        onEdit: _goToEditTab,
                      ),
                      Padding(
                        padding: EdgeInsets.only(top: FloatingTopBarInset.topOf(innerCtx)),
                        child: SubscriptionDetailEditTab(
                          subscription: sub,
                          onSaved: () => Navigator.of(context).maybePop(),
                          onReturnToDetails: _goToDetailsTab,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        );
      },
    );
  }
}
