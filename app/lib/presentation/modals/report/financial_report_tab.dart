import 'package:flutter/material.dart';

import '../../../bloc/finance/finance_state.dart';
import '../../../data/database/app_database.dart';
import '../../../domain/services/financial_report_service.dart';
import '../../screens/expense_history_screen.dart';
import '../../widgets/common/common_widgets.dart';
import '../../widgets/common/transaction_window_loader.dart';
import 'financial_ai_advisor_sheet.dart';
import 'financial_report_breakdown_cards.dart';
import 'financial_report_filter_bar.dart';
import 'financial_report_sub_route.dart';
import 'financial_report_summary_card.dart';

export '../../../domain/services/financial_report_service.dart' show ReportFlowType;
export 'financial_report_sub_route.dart';

class FinancialReportTab extends StatefulWidget {
  final FinanceState state;
  final ReportSubRoute? activeRoute;
  final ValueChanged<ReportSubRoute?>? onNavigate;
  final ReportFlowType initialFlowType;

  const FinancialReportTab({
    super.key,
    required this.state,
    this.activeRoute,
    this.onNavigate,
    this.initialFlowType = ReportFlowType.expense,
  });

  @override
  State<FinancialReportTab> createState() => _FinancialReportTabState();
}

class _FinancialReportTabState extends State<FinancialReportTab> {
  late ReportFlowType _flowType = widget.initialFlowType;
  ReportGranularity _granularity = ReportGranularity.month;
  int _periodOffset = 0, _rangeGen = 0;
  List<TransactionEntry>? _rangeTransactions;
  ReportSubRoute? _localRoute, _displayedSubRoute;
  bool _wasSubOpen = false;
  late final PageController _pageController = PageController(initialPage: _route != null ? 1 : 0);

  late DateTime _cachedDay;
  late ReportDateRange _cachedRange;
  late FinancialReportData _cachedReport;
  FinancialReportData? _subReport;
  DateTimeRange? _subRange;
  List<TransactionEntry>? _subTxs;

  ReportSubRoute? get _route => widget.onNavigate != null ? widget.activeRoute : _localRoute;

  @override
  void initState() {
    super.initState();
    _displayedSubRoute = _route;
    _wasSubOpen = _route != null;
    _recomputeReport(widget.state, DateTime.now());
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(covariant FinancialReportTab oldWidget) {
    super.didUpdateWidget(oldWidget);
    final now = DateTime.now();
    final sameDay = now.year == _cachedDay.year && now.month == _cachedDay.month && now.day == _cachedDay.day;
    final prev = oldWidget.state, next = widget.state;
    final inputsUnchanged = sameDay &&
        identical(prev.wallets, next.wallets) &&
        identical(prev.pockets, next.pockets) &&
        identical(prev.categories, next.categories) &&
        identical(prev.transactions, next.transactions) &&
        prev.totalTransactionCount == next.totalTransactionCount &&
        identical(prev.subscriptions, next.subscriptions) &&
        identical(prev.receivables, next.receivables);
    if (!inputsUnchanged) _recomputeReport(next, now);

    final nextRoute = _route;
    if (nextRoute != null) _displayedSubRoute = nextRoute;
    final isSubOpen = nextRoute != null;
    if (isSubOpen != _wasSubOpen) {
      _wasSubOpen = isSubOpen;
      SmoothPageView.animateTo(_pageController, isSubOpen ? 1 : 0);
    }
  }

  void _openSub(ReportSubRoute route, List<TransactionEntry> activeTxs) {
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      _displayedSubRoute = route;
      _subReport = _cachedReport;
      _subRange = DateTimeRange(start: _cachedRange.start, end: _cachedRange.end);
      _subTxs = activeTxs;
      if (widget.onNavigate == null) _localRoute = route;
    });
    if (widget.onNavigate != null) {
      widget.onNavigate!(route);
    } else {
      _wasSubOpen = true;
      SmoothPageView.animateTo(_pageController, 1);
    }
  }

  void _recomputeReport(FinanceState s, DateTime now, {List<TransactionEntry>? overrideTxs}) {
    _cachedDay = DateTime(now.year, now.month, now.day);
    _cachedRange = FinancialReportService.resolveGranularityRange(_granularity, _periodOffset, now);
    final needsOlder = overrideTxs == null && TransactionWindowLoader.needsOlderRange(s, _cachedRange.start);
    final effectiveTxs = overrideTxs ?? (needsOlder ? const <TransactionEntry>[] : s.transactions);
    if (overrideTxs == null) _rangeTransactions = needsOlder ? null : s.transactions;
    _cachedReport = FinancialReportService.generate(
      wallets: s.wallets, pockets: s.pockets, categories: s.categories, transactions: effectiveTxs,
      subscriptions: s.subscriptions, receivables: s.receivables,
      granularity: _granularity, periodOffset: _periodOffset, referenceDate: now,
    );
    if (needsOlder && mounted) {
      final gen = ++_rangeGen;
      final endExclusive = DateTime(_cachedRange.end.year, _cachedRange.end.month, _cachedRange.end.day + 1);
      TransactionWindowLoader.loadRange(context, startInclusive: _cachedRange.start, endExclusive: endExclusive).then((rows) {
        if (!mounted || gen != _rangeGen || rows == null) return;
        setState(() { _rangeTransactions = rows; _recomputeReport(widget.state, DateTime.now(), overrideTxs: rows); });
      });
    } else if (!needsOlder && overrideTxs == null) {
      _rangeGen++;
    }
  }

  @override
  Widget build(BuildContext context) {
    final activeTxs = _rangeTransactions ?? widget.state.transactions;
    final sub = _displayedSubRoute;
    final hasParentHeader = widget.onNavigate != null;

    return SmoothPageView(
      controller: _pageController,
      children: [
        ListView(
          physics: const BouncingScrollPhysics(),
          padding: EdgeInsets.fromLTRB(20, 8 + FloatingTopBarInset.topOf(context), 20, 36),
          children: [
            FinancialReportFilterBar(
              flowType: _flowType, granularity: _granularity, periodOffset: _periodOffset,
              onFlowTypeChanged: (t) => setState(() => _flowType = t),
              onGranularityChanged: (g) => setState(() { _granularity = g; _periodOffset = 0; _recomputeReport(widget.state, DateTime.now()); }),
              onPeriodOffsetChanged: (offset) => setState(() { _periodOffset = offset; _recomputeReport(widget.state, DateTime.now()); }),
            ),
            const SizedBox(height: 16),
            FinancialReportSummaryCard(
              financeState: widget.state, data: _cachedReport, flowType: _flowType,
              allTransactions: activeTxs, wallets: widget.state.wallets,
              periodRange: DateTimeRange(start: _cachedRange.start, end: _cachedRange.end),
              onOpenHistory: () => _openSub(ReportSubRoute.history, activeTxs),
              onOpenAiAdvisor: () => _openSub(ReportSubRoute.aiAdvisor, activeTxs),
            ),
            const SizedBox(height: 22),
            FinancialReportBreakdownCards(data: _cachedReport),
          ],
        ),
        switch (sub) {
          ReportSubRoute.aiAdvisor => FinancialAiAdvisorSheet(
              state: widget.state, report: _subReport ?? _cachedReport, periodTransactions: _subTxs ?? activeTxs, isInlineSubPage: hasParentHeader,
              onClose: hasParentHeader ? null : () { setState(() => _localRoute = null); _wasSubOpen = false; SmoothPageView.animateTo(_pageController, 0); },
            ),
          ReportSubRoute.history => ExpenseHistoryScreen(
              allTransactions: _subTxs ?? activeTxs, wallets: widget.state.wallets, initialDateRange: _subRange, isInline: hasParentHeader,
            ),
          null => const SizedBox.shrink(),
        },
      ],
    );
  }
}
