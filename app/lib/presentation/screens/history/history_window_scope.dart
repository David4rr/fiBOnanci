import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../bloc/finance/finance_bloc.dart';
import '../../../data/database/app_database.dart';
import '../../widgets/common/transaction_window_loader.dart';

/// Loads full SQLite history for [ExpenseHistoryScreen] when searching or filtering
/// dates older than the active rolling window in [FinanceState].
class HistoryWindowScope extends StatefulWidget {
  final List<TransactionEntry> initialTransactions;
  final DateTimeRange? dateRange;
  final bool isSearching;
  final Widget Function(BuildContext context, List<TransactionEntry> transactions) builder;

  const HistoryWindowScope({
    super.key,
    required this.initialTransactions,
    required this.dateRange,
    required this.isSearching,
    required this.builder,
  });

  @override
  State<HistoryWindowScope> createState() => _HistoryWindowScopeState();
}

class _HistoryWindowScopeState extends State<HistoryWindowScope> {
  List<TransactionEntry>? _loaded;
  int _gen = 0;

  @override
  void initState() {
    super.initState();
    _maybeLoad();
  }

  @override
  void didUpdateWidget(covariant HistoryWindowScope oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.dateRange != widget.dateRange ||
        oldWidget.isSearching != widget.isSearching ||
        !identical(oldWidget.initialTransactions, widget.initialTransactions)) {
      _maybeLoad();
    }
  }

  void _maybeLoad() {
    final bloc = TransactionWindowLoader.maybeBloc(context);
    final state = bloc?.state;
    if (state == null || !state.hasOlderTransactions) {
      _loaded = null;
      return;
    }
    final range = widget.dateRange;
    final needsRange = range != null && TransactionWindowLoader.needsOlderRange(state, range.start);
    if (!needsRange && !widget.isSearching) {
      _loaded = null;
      return;
    }
    final gen = ++_gen;
    final future = needsRange
        ? TransactionWindowLoader.loadRange(
            context,
            startInclusive: range.start,
            endExclusive: DateTime(range.end.year, range.end.month, range.end.day + 1),
          )
        : TransactionWindowLoader.loadAll(context);
    future.then((rows) {
      if (!mounted || gen != _gen || rows == null) return;
      setState(() => _loaded = rows);
    });
  }

  @override
  Widget build(BuildContext context) {
    final blocState = context.watch<FinanceBloc?>()?.state;
    final fallback = (blocState != null && blocState.transactions.isNotEmpty)
        ? blocState.transactions
        : widget.initialTransactions;
    return widget.builder(context, _loaded ?? fallback);
  }
}
