import 'package:flutter/material.dart';

import '../../../core/formatters/app_currency.dart';
import '../../../data/database/app_database.dart';
import '../../../domain/services/dashboard_cashflow_insight_service.dart';
import 'dashboard_earning_card.dart';
import 'dashboard_spending_card.dart';
import 'dashboard_split_bill_card.dart';

/// Swipeable horizontal carousel showing Earning (Neo-Chartreuse),
/// Spending (Obsidian + Radar Chart), and optional Split Bill cards.
class DashboardCashflowCarousel extends StatefulWidget {
  final DashboardCashflowInsight insight;
  final List<ReceivableEntry> pendingReceivables;
  final bool isBalanceHidden;
  final VoidCallback? onTapEarning;
  final VoidCallback? onTapSpending;
  final VoidCallback? onTapSplitBill;
  final EdgeInsetsGeometry padding;

  const DashboardCashflowCarousel({
    super.key,
    required this.insight,
    this.pendingReceivables = const [],
    this.isBalanceHidden = false,
    this.onTapEarning,
    this.onTapSpending,
    this.onTapSplitBill,
    this.padding = const EdgeInsets.fromLTRB(0, 0, 0, 8),
  });

  @override
  State<DashboardCashflowCarousel> createState() => _DashboardCashflowCarouselState();
}

class _DashboardCashflowCarouselState extends State<DashboardCashflowCarousel> {
  PageController? _controller;
  double _lastFraction = 0.0;
  int _activeIndex = 0;

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  PageController _ensureController(double fraction, int cardCount) {
    if (_controller == null || (fraction - _lastFraction).abs() > 0.001) {
      final safePage = _activeIndex.clamp(0, cardCount - 1);
      _controller?.dispose();
      _controller = PageController(viewportFraction: fraction, initialPage: safePage);
      _lastFraction = fraction;
      _activeIndex = safePage;
    }
    return _controller!;
  }

  @override
  Widget build(BuildContext context) {
    final fmt = AppCurrency.of(context);
    final showSplit = widget.pendingReceivables.isNotEmpty;
    final cards = <Widget>[
      EarningCarouselCard(
        insight: widget.insight,
        fmt: fmt,
        isBalanceHidden: widget.isBalanceHidden,
        onTapMore: widget.onTapEarning,
      ),
      SpendingCarouselCard(
        insight: widget.insight,
        fmt: fmt,
        isBalanceHidden: widget.isBalanceHidden,
        onTapMore: widget.onTapSpending,
      ),
      if (showSplit)
        SplitBillCarouselCard(
          pendingReceivables: widget.pendingReceivables,
          fmt: fmt,
          isBalanceHidden: widget.isBalanceHidden,
          onTap: widget.onTapSplitBill,
        ),
    ];

    final textScale = MediaQuery.textScalerOf(context).scale(1.0).clamp(1.0, 1.3);
    final cardHeight = 148.0 + (textScale - 1.0) * 52.0;

    return Padding(
      key: const Key('dashboard_cashflow_summary_bar'),
      padding: widget.padding,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final width = constraints.maxWidth > 0 ? constraints.maxWidth : 390.0;
          final leftPad = width <= 350.0 ? 16.0 : 20.0;
          final gap = width <= 350.0 ? 8.0 : 10.0;
          if (!showSplit) {
            return Padding(
              padding: EdgeInsets.symmetric(horizontal: leftPad),
              child: SizedBox(
                height: cardHeight,
                child: Row(
                  children: [
                    Expanded(child: RepaintBoundary(child: cards[0])),
                    SizedBox(width: gap),
                    Expanded(child: RepaintBoundary(child: cards[1])),
                  ],
                ),
              ),
            );
          }

          final peekWidth = width <= 350.0 ? 18.0 : 24.0;
          final available = width - leftPad;
          final cardWidth = ((available - peekWidth - gap * 2) / 2).clamp(120.0, 260.0);
          final fraction = ((cardWidth + gap) / available).clamp(0.42, 0.52);
          final ctrl = _ensureController(fraction, cards.length);

          return SizedBox(
            height: cardHeight,
            child: Padding(
              padding: EdgeInsets.only(left: leftPad),
              child: PageView.builder(
                key: const Key('dashboard_cashflow_page_view'),
                controller: ctrl,
                padEnds: false,
                clipBehavior: Clip.none,
                physics: const PageScrollPhysics(parent: BouncingScrollPhysics()),
                itemCount: cards.length,
                onPageChanged: (idx) {
                  final next = idx.clamp(0, cards.length - 2);
                  if (_activeIndex != next) _activeIndex = next;
                },
                itemBuilder: (context, index) => Padding(
                  padding: EdgeInsets.only(right: index == cards.length - 1 ? leftPad : gap),
                  child: RepaintBoundary(child: cards[index]),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
