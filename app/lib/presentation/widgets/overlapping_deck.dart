import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../data/database/app_database.dart';
import '../../domain/services/cashflow_analytics_service.dart';
import 'expense_category_helpers.dart';
import 'overlapping_deck_item.dart';
import 'overlapping_deck_math.dart';
import 'transaction_detail_modal.dart';

export 'expense_category_helpers.dart';
export 'overlapping_deck_item.dart';

/// Interactive stacked card deck supporting both internal scrolling and
/// outer-scroll Passbook docking (no bottom clipping, smooth 14px header stack).
class StackedCardDeckScrollList extends StatefulWidget {
  final List<TransactionEntry> transactions;
  final List<TransactionEntry>? allTransactions;
  final List<WalletEntry> wallets;
  final List<CategoryEntry>? categories;
  final List<PocketEntry>? pockets;
  final String? expandedTxId;
  final ValueChanged<String?>? onToggleExpand;
  final ValueChanged<TransactionEntry>? onManageTransaction;
  final GestureDragUpdateCallback? onDownwardDrag;
  final GestureDragEndCallback? onDownwardDragEnd;
  final double bottomPadding;
  final bool enableInternalScroll;

  const StackedCardDeckScrollList({
    super.key, required this.transactions, this.allTransactions, required this.wallets,
    this.categories, this.pockets, this.expandedTxId, this.onToggleExpand,
    this.onManageTransaction, this.onDownwardDrag, this.onDownwardDragEnd,
    this.bottomPadding = 110.0, this.enableInternalScroll = true,
  });

  @override
  State<StackedCardDeckScrollList> createState() => _StackedCardDeckScrollListState();
}

class _StackedCardDeckScrollListState extends State<StackedCardDeckScrollList> with SingleTickerProviderStateMixin {
  double _scrollOffset = 0.0;
  double _outerDockOffset = 0.0;
  bool _isDraggingDownward = false;
  bool _usingOuterSync = false;
  String? _internalExpandedId;
  ScrollPosition? _outerPosition;
  late final AnimationController _flingController;
  Animation<double>? _flingAnimation;

  @override
  void initState() {
    super.initState();
    _internalExpandedId = widget.expandedTxId;
    _flingController = AnimationController(vsync: this)..addListener(() {
      if (_flingAnimation != null) setState(() => _scrollOffset = _flingAnimation!.value);
    });
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncOuterScrollSubscription();
  }

  @override
  void didUpdateWidget(covariant StackedCardDeckScrollList oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.expandedTxId != oldWidget.expandedTxId) _internalExpandedId = widget.expandedTxId;
    if (widget.enableInternalScroll != oldWidget.enableInternalScroll) _syncOuterScrollSubscription();
    if (!widget.enableInternalScroll) WidgetsBinding.instance.addPostFrameCallback((_) => _updateOuterDock());
  }

  void _syncOuterScrollSubscription() {
    final nextPos = widget.enableInternalScroll ? null : Scrollable.maybeOf(context)?.position;
    if (identical(_outerPosition, nextPos)) return;
    _outerPosition?.removeListener(_updateOuterDock);
    _outerPosition = nextPos;
    _usingOuterSync = nextPos != null;
    if (nextPos != null) {
      nextPos.addListener(_updateOuterDock);
      WidgetsBinding.instance.addPostFrameCallback((_) => _updateOuterDock());
    } else if (_outerDockOffset != 0.0) {
      _outerDockOffset = 0.0;
    }
  }

  void _updateOuterDock() {
    if (!mounted || widget.enableInternalScroll || _outerPosition == null) return;
    final deckBox = context.findRenderObject() as RenderBox?;
    final scrollBox = _outerPosition!.context.notificationContext?.findRenderObject() as RenderBox?;
    if (deckBox == null || !deckBox.hasSize || scrollBox == null || !scrollBox.hasSize) return;
    final dy = deckBox.localToGlobal(Offset.zero, ancestor: scrollBox).dy;
    final threshold = MediaQuery.paddingOf(context).top + 12.0;
    final currentExpandedId = widget.onToggleExpand != null ? widget.expandedTxId : _internalExpandedId;
    final expandedIdx = currentExpandedId != null ? widget.transactions.indexWhere((t) => t.id == currentExpandedId) : -1;
    final maxDock = OverlappingDeckMath.maxOuterDockOffset(widget.transactions.length, expandedIdx);
    final next = (threshold - dy).clamp(0.0, maxDock);
    if ((next - _outerDockOffset).abs() >= 0.5 || (next == 0.0 && _outerDockOffset != 0.0)) {
      setState(() => _outerDockOffset = next);
    }
  }

  @override
  void dispose() {
    _outerPosition?.removeListener(_updateOuterDock);
    _flingController.dispose();
    super.dispose();
  }

  void _onDragUpdate(DragUpdateDetails details, double maxScroll) {
    if (_flingController.isAnimating) _flingController.stop();
    final delta = details.primaryDelta ?? 0.0;
    if ((_scrollOffset <= 0.0 && delta > 0) || _isDraggingDownward) {
      _isDraggingDownward = true;
      widget.onDownwardDrag?.call(details);
      return;
    }
    setState(() => _scrollOffset = (_scrollOffset - delta).clamp(0.0, maxScroll));
  }

  void _onDragEnd(DragEndDetails details, double maxScroll) {
    if (_isDraggingDownward) {
      _isDraggingDownward = false;
      widget.onDownwardDragEnd?.call(details);
      return;
    }
    final velocity = details.primaryVelocity ?? 0.0;
    if (_scrollOffset <= 0.0 && velocity > 0) { widget.onDownwardDragEnd?.call(details); return; }
    if (velocity.abs() > 100) {
      final target = (_scrollOffset - velocity * 0.22).clamp(0.0, maxScroll);
      _flingAnimation = Tween<double>(begin: _scrollOffset, end: target)
          .animate(CurvedAnimation(parent: _flingController, curve: Curves.easeOutCubic));
      _flingController.duration = const Duration(milliseconds: 320);
      _flingController.forward(from: 0.0);
    }
  }

  @override
  Widget build(BuildContext context) {
    final list = widget.transactions;
    if (list.isEmpty) return const SizedBox.shrink();
    final currentExpandedId = widget.onToggleExpand != null ? widget.expandedTxId : _internalExpandedId;
    final sourceTransactions = widget.allTransactions ?? list;
    final isOuterScrolling = _usingOuterSync && (_outerPosition?.isScrollingNotifier.value ?? false);
    final animDuration = isOuterScrolling ? Duration.zero : const Duration(milliseconds: 200);

    return LayoutBuilder(builder: (context, constraints) {
      final maxScroll = OverlappingDeckMath.maxInternalScroll(list.length, currentExpandedId, constraints.maxHeight, widget.bottomPadding);
      final expandedIdx = currentExpandedId != null ? list.indexWhere((t) => t.id == currentExpandedId) : -1;
      final rendered = OverlappingDeckMath.visibleIndices(
        count: list.length, expandedIdx: expandedIdx, internalScroll: widget.enableInternalScroll,
        internalOffset: _scrollOffset, viewportHeight: constraints.maxHeight,
      );

      return GestureDetector(
        behavior: HitTestBehavior.translucent,
        onVerticalDragUpdate: widget.enableInternalScroll ? (d) => _onDragUpdate(d, maxScroll) : null,
        onVerticalDragEnd: widget.enableInternalScroll ? (d) => _onDragEnd(d, maxScroll) : null,
        onVerticalDragCancel: widget.enableInternalScroll ? () {
          if (_isDraggingDownward) { _isDraggingDownward = false; widget.onDownwardDragEnd?.call(DragEndDetails(primaryVelocity: 0.0)); }
        } : null,
        child: Padding(
          padding: EdgeInsets.fromLTRB(20, 0, 20, widget.bottomPadding),
          child: Stack(clipBehavior: Clip.none, children: [
            for (final i in rendered) _buildCard(context, list[i], i, expandedIdx, currentExpandedId, sourceTransactions, animDuration),
          ]),
        ),
      );
    });
  }

  Widget _buildCard(BuildContext context, TransactionEntry tx, int i, int expandedIdx, String? currentExpandedId, List<TransactionEntry> sourceTxs, Duration animDuration) {
    final isExpanded = currentExpandedId == tx.id;
    final wallet = widget.wallets.firstWhere((w) => w.id == tx.walletId, orElse: () => widget.wallets.first);
    final destWallet = tx.destinationWalletId != null ? widget.wallets.where((w) => w.id == tx.destinationWalletId).firstOrNull : null;
    final visual = TransactionVisualResolver.resolve(tx: tx, categories: widget.categories, pockets: widget.pockets, destWalletName: destWallet?.name);
    final weekly = isExpanded ? CashflowAnalyticsService.computeWeeklySpending(sourceTxs, referenceDate: tx.transactionDate, walletId: tx.walletId, type: tx.type == 'income' ? 'income' : null) : null;
    final top = OverlappingDeckMath.cardTop(index: i, expandedIdx: expandedIdx, internalScroll: widget.enableInternalScroll, internalOffset: _scrollOffset, outerDockOffset: _outerDockOffset);

    return AnimatedPositioned(
      key: ValueKey(tx.id), duration: animDuration, curve: Curves.easeOutCubic, top: top, left: 0, right: 0,
      child: OverlappingDeckItem(
        title: visual.title, category: visual.categoryLabel, amount: tx.amount,
        isExpense: tx.type == 'expense' || tx.type == 'transfer', categoryColor: visual.cardColor, iconData: visual.iconData,
        isExpanded: isExpanded, transactionDate: tx.transactionDate, weeklySpending: weekly,
        subtitle: '${wallet.name}${destWallet != null ? ' → ${destWallet.name}' : ''} • ${DateFormat('dd MMM yyyy, HH:mm').format(tx.transactionDate)}',
        onTap: () => widget.onToggleExpand != null ? widget.onToggleExpand!(isExpanded ? null : tx.id) : setState(() => _internalExpandedId = isExpanded ? null : tx.id),
        onManage: () => widget.onManageTransaction != null ? widget.onManageTransaction!(tx) : TransactionDetailModal.show(context, transaction: tx),
      ),
    );
  }
}
