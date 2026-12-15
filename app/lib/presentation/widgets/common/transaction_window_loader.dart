import 'dart:developer' as dev;

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:provider/provider.dart';

import '../../../bloc/finance/finance_bloc.dart';
import '../../../bloc/finance/finance_state.dart';
import '../../../data/database/app_database.dart';

/// Shared helper and scoped widget for loading indexed SQLite transaction windows
/// when user navigation moves beyond [FinanceState.transactionsWindowStart].
class TransactionWindowLoader {
  TransactionWindowLoader._();

  static const _logName = 'fibonanci.ui.tx_window';

  static FinanceBloc? maybeBloc(BuildContext context) {
    try {
      return context.read<FinanceBloc>();
    } on ProviderNotFoundException {
      return null;
    }
  }

  static bool needsOlderRange(FinanceState? state, DateTime rangeStart) =>
      state != null &&
      state.hasOlderTransactions &&
      rangeStart.toUtc().isBefore(state.transactionsWindowStart!);

  static Future<List<TransactionEntry>?> loadRange(
    BuildContext context, {
    required DateTime startInclusive,
    required DateTime endExclusive,
    String? walletId,
  }) async {
    final bloc = maybeBloc(context);
    if (bloc == null) return null;
    final pId = bloc.state.activeProfile?.id ?? 'default_profile_1';
    try {
      return await bloc.repository.getTransactionsInRange(
        profileId: pId,
        startInclusive: startInclusive,
        endExclusive: endExclusive,
        walletId: walletId,
      );
    } on Object catch (e, st) {
      dev.log('loadRange failed: ${e.runtimeType}', name: _logName, error: e, stackTrace: st);
      return null;
    }
  }

  static Future<List<TransactionEntry>?> loadPocket(BuildContext context, String pocketId) async {
    final bloc = maybeBloc(context);
    if (bloc == null) return null;
    final pId = bloc.state.activeProfile?.id ?? 'default_profile_1';
    try {
      return await bloc.repository.getTransactionsForPocket(profileId: pId, pocketId: pocketId);
    } on Object catch (e, st) {
      dev.log('loadPocket failed: ${e.runtimeType}', name: _logName, error: e, stackTrace: st);
      return null;
    }
  }

  static Future<List<TransactionEntry>?> loadWallet(BuildContext context, String walletId) async {
    final bloc = maybeBloc(context);
    if (bloc == null) return null;
    final pId = bloc.state.activeProfile?.id ?? 'default_profile_1';
    try {
      return await bloc.repository.getTransactionsForWallet(profileId: pId, walletId: walletId);
    } on Object catch (e, st) {
      dev.log('loadWallet failed: ${e.runtimeType}', name: _logName, error: e, stackTrace: st);
      return null;
    }
  }

  static Future<List<TransactionEntry>?> loadAll(BuildContext context) async {
    final bloc = maybeBloc(context);
    if (bloc == null) return null;
    final pId = bloc.state.activeProfile?.id ?? 'default_profile_1';
    try {
      return await bloc.repository.getTransactions(profileId: pId, limit: null);
    } on Object catch (e, st) {
      dev.log('loadAll failed: ${e.runtimeType}', name: _logName, error: e, stackTrace: st);
      return null;
    }
  }
}

/// Fetches a full scoped transaction list from SQLite only when older rows exist outside the rolling window.
class ScopedTransactionsLoader extends StatefulWidget {
  final FinanceState state;
  final String scopeKey;
  final List<TransactionEntry> initialTransactions;
  final Future<List<TransactionEntry>?> Function(BuildContext context) loader;
  final Widget Function(BuildContext context, List<TransactionEntry> transactions) builder;

  const ScopedTransactionsLoader({
    super.key,
    required this.state,
    required this.scopeKey,
    required this.initialTransactions,
    required this.loader,
    required this.builder,
  });

  @override
  State<ScopedTransactionsLoader> createState() => _ScopedTransactionsLoaderState();
}

class _ScopedTransactionsLoaderState extends State<ScopedTransactionsLoader> {
  List<TransactionEntry>? _loaded;
  int _gen = 0;

  @override
  void initState() {
    super.initState();
    _maybeLoad();
  }

  @override
  void didUpdateWidget(covariant ScopedTransactionsLoader oldWidget) {
    super.didUpdateWidget(oldWidget);
    final changed = oldWidget.scopeKey != widget.scopeKey ||
        oldWidget.state.totalTransactionCount != widget.state.totalTransactionCount ||
        !identical(oldWidget.state.transactions, widget.state.transactions);
    if (changed) {
      if (!widget.state.hasOlderTransactions) {
        _loaded = null;
      } else {
        _maybeLoad();
      }
    }
  }

  void _maybeLoad() {
    if (!widget.state.hasOlderTransactions) return;
    final gen = ++_gen;
    widget.loader(context).then((rows) {
      if (!mounted || gen != _gen || rows == null) return;
      setState(() => _loaded = rows);
    });
  }

  @override
  Widget build(BuildContext context) => widget.builder(context, _loaded ?? widget.initialTransactions);
}
