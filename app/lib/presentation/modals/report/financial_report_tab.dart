import 'package:flutter/material.dart';

import '../../../bloc/finance/finance_state.dart';
import '../../../data/database/app_database.dart';
import '../../../domain/services/financial_report_service.dart';
import '../../widgets/common/transaction_window_loader.dart';
import 'financial_report_breakdown_cards.dart';
import 'financial_report_filter_bar.dart';
import 'financial_report_summary_card.dart';

class FinancialReportTab extends StatefulWidget {
  final FinanceState state;

  const FinancialReportTab({super.key, required this.state});

  @override
  State<FinancialReportTab> createState() => _FinancialReportTabState();
}

class _FinancialReportTabState extends State<FinancialReportTab> {
  ReportFlowType _flowType = ReportFlowType.expense;
  ReportGranularity _granularity = ReportGranularity.month;
  int _periodOffset = 0;
  int _rangeGen = 0;
  List<TransactionEntry>? _rangeTransactions;

  late DateTime _cachedDay;
  late ReportDateRange _cachedRange;
  late FinancialReportData _cachedReport;

  @override
  void initState() {
    super.initState();
    _recomputeReport(widget.state, DateTime.now());
  }

  @override
  void didUpdateWidget(covariant FinancialReportTab oldWidget) {
    super.didUpdateWidget(oldWidget);
    final now = DateTime.now();
    final sameDay = now.year == _cachedDay.year && now.month == _cachedDay.month && now.day == _cachedDay.day;
    final prev = oldWidget.state;
    final next = widget.state;
    final inputsUnchanged = sameDay &&
        identical(prev.wallets, next.wallets) &&
        identical(prev.pockets, next.pockets) &&
        identical(prev.categories, next.categories) &&
        identical(prev.transactions, next.transactions) &&
        prev.totalTransactionCount == next.totalTransactionCount &&
        identical(prev.subscriptions, next.subscriptions) &&
        identical(prev.receivables, next.receivables);
    if (!inputsUnchanged) _recomputeReport(next, now);
  }

  void _recomputeReport(FinanceState s, DateTime now, {List<TransactionEntry>? overrideTxs}) {
    _cachedDay = DateTime(now.year, now.month, now.day);
    _cachedRange = FinancialReportService.resolveGranularityRange(_granularity, _periodOffset, now);
    final needsOlder = overrideTxs == null && TransactionWindowLoader.needsOlderRange(s, _cachedRange.start);
    final effectiveTxs = overrideTxs ?? (needsOlder ? const <TransactionEntry>[] : s.transactions);
    if (overrideTxs == null) _rangeTransactions = needsOlder ? null : s.transactions;
    _cachedReport = FinancialReportService.generate(
      wallets: s.wallets,
      pockets: s.pockets,
      categories: s.categories,
      transactions: effectiveTxs,
      subscriptions: s.subscriptions,
      receivables: s.receivables,
      granularity: _granularity,
      periodOffset: _periodOffset,
      referenceDate: now,
    );
    if (needsOlder && mounted) {
      final gen = ++_rangeGen;
      final endExclusive = DateTime(_cachedRange.end.year, _cachedRange.end.month, _cachedRange.end.day + 1);
      TransactionWindowLoader.loadRange(context, startInclusive: _cachedRange.start, endExclusive: endExclusive).then((rows) {
        if (!mounted || gen != _rangeGen || rows == null) return;
        setState(() {
          _rangeTransactions = rows;
          _recomputeReport(widget.state, DateTime.now(), overrideTxs: rows);
        });
      });
    } else if (!needsOlder && overrideTxs == null) {
      _rangeGen++;
    }
  }

  @override
  Widget build(BuildContext context) {
    final activeTxs = _rangeTransactions ?? widget.state.transactions;
    return ListView(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(20, 8, 20, 36),
      children: [
        FinancialReportFilterBar(
          flowType: _flowType,
          granularity: _granularity,
          periodOffset: _periodOffset,
          onFlowTypeChanged: (t) => setState(() => _flowType = t),
          onGranularityChanged: (g) => setState(() {
            _granularity = g;
            _periodOffset = 0;
            _recomputeReport(widget.state, DateTime.now());
          }),
          onPeriodOffsetChanged: (offset) => setState(() {
            _periodOffset = offset;
            _recomputeReport(widget.state, DateTime.now());
          }),
        ),
        const SizedBox(height: 16),
        FinancialReportSummaryCard(
          financeState: widget.state,
          data: _cachedReport,
          flowType: _flowType,
          allTransactions: activeTxs,
          wallets: widget.state.wallets,
          periodRange: DateTimeRange(start: _cachedRange.start, end: _cachedRange.end),
        ),
        const SizedBox(height: 22),
        FinancialReportBreakdownCards(data: _cachedReport),
      ],
    );
  }
}
