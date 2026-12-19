import '../../data/database/app_database.dart';
import 'pocket_ledger_matcher.dart';
import 'pocket_trend_service.dart';
import 'split_bill_service.dart';

export 'pocket_trend_service.dart' show PocketStockTrendResult;

/// Value object representing aggregated income & expense for the current month.
class MonthlyCashflow {
  final double income;
  final double expense;

  const MonthlyCashflow({this.income = 0.0, this.expense = 0.0});

  @override
  bool operator ==(Object other) =>
      identical(this, other) || (other is MonthlyCashflow && income == other.income && expense == other.expense);

  @override
  int get hashCode => Object.hash(income, expense);
}

/// Pure domain service for transaction analytics and cashflow calculations.
class CashflowAnalyticsService {
  static int calendarDayDiff(DateTime from, DateTime to) =>
      DateTime.utc(to.year, to.month, to.day).difference(DateTime.utc(from.year, from.month, from.day)).inDays;

  static bool _isPocketWithdrawRef(TransactionEntry tx) =>
      tx.destinationWalletId == null && PocketLedgerMatcher.isPocketRef(tx.externalRef) && PocketLedgerMatcher.isWithdrawal(tx);

  static bool _isWalletTransferIn(TransactionEntry tx, String walletId) =>
      tx.type == 'transfer' &&
      ((tx.destinationWalletId == walletId && tx.walletId != walletId) || (tx.walletId == walletId && _isPocketWithdrawRef(tx)));

  static bool _isWalletTransferOut(TransactionEntry tx, String walletId) =>
      tx.type == 'transfer' && tx.walletId == walletId && tx.destinationWalletId != walletId && !_isPocketWithdrawRef(tx);

  /// Aggregates total income and expense for the current month.
  static MonthlyCashflow calculateMonthlyCashflow(
    List<TransactionEntry> transactions, {
    DateTime? referenceDate,
    List<ReceivableEntry> receivables = const [],
  }) {
    final now = (referenceDate ?? DateTime.now()).toLocal();
    final recTotals = SplitBillService.totalsByTransaction(receivables);
    double income = 0.0, expense = 0.0;
    for (final tx in transactions) {
      if (tx.isDeleted || PocketLedgerMatcher.isPocketRef(tx.externalRef)) continue;
      if (!tx.amount.isFinite || tx.amount <= 0) continue;
      final localTx = tx.transactionDate.toLocal();
      if (localTx.year == now.year && localTx.month == now.month) {
        if (tx.type == 'income' && !SplitBillService.isReimbursementTransaction(tx)) {
          income += tx.amount;
        } else if (tx.type == 'expense') {
          expense += SplitBillService.effectiveExpenseAmount(tx, recTotals);
        }
      }
    }
    return MonthlyCashflow(income: income, expense: expense);
  }

  /// Computes 30-day daily aggregation series for income or expense (DST-safe).
  static List<double> compute30DaySeries(
    List<TransactionEntry> transactions, {
    required String type,
    String? walletId,
    DateTime? referenceDate,
    List<ReceivableEntry> receivables = const [],
  }) {
    final now = (referenceDate ?? DateTime.now()).toLocal();
    final recTotals = walletId == null ? SplitBillService.totalsByTransaction(receivables) : const <String, double>{};
    final dailyValues = List<double>.filled(30, 0.0);

    for (final tx in transactions) {
      if (tx.isDeleted || !tx.amount.isFinite || tx.amount <= 0) continue;
      double value = tx.amount;
      if (walletId != null) {
        if (tx.type == 'transfer' && tx.destinationWalletId == tx.walletId) continue;
        final isOut = (!SplitBillService.isBarterSettlementTransaction(tx) && tx.type == 'expense' && tx.walletId == walletId) || _isWalletTransferOut(tx, walletId);
        final isIn = (tx.type == 'income' && tx.walletId == walletId) || _isWalletTransferIn(tx, walletId);
        if (type == 'expense' && !isOut) continue;
        if (type == 'income' && !isIn) continue;
        if (type != 'expense' && type != 'income' && (tx.type != type || (tx.walletId != walletId && tx.destinationWalletId != walletId))) {
          continue;
        }
      } else {
        if (PocketLedgerMatcher.isPocketRef(tx.externalRef)) continue;
        if (type == 'income' && (tx.type != 'income' || SplitBillService.isReimbursementTransaction(tx))) continue;
        if (type == 'expense') {
          if (tx.type != 'expense') continue;
          value = SplitBillService.effectiveExpenseAmount(tx, recTotals);
          if (value <= 0) continue;
        }
        if (type != 'expense' && type != 'income' && tx.type != type) continue;
      }
      final diff = calendarDayDiff(tx.transactionDate.toLocal(), now);
      if (diff >= 0 && diff < 30) dailyValues[29 - diff] += value;
    }
    return dailyValues;
  }

  /// Computes real 7-day daily spending/income (Sen–Min) for the week of [referenceDate].
  static List<double> computeWeeklySpending(
    List<TransactionEntry> transactions, {
    DateTime? referenceDate,
    String? walletId,
    String? categoryId,
    String? type,
    List<ReceivableEntry> receivables = const [],
  }) {
    final ref = (referenceDate ?? DateTime.now()).toLocal();
    final monday = DateTime(ref.year, ref.month, ref.day - (ref.weekday - 1));
    final recTotals = walletId == null ? SplitBillService.totalsByTransaction(receivables) : const <String, double>{};
    final dailySpend = List<double>.filled(7, 0.0);

    for (final tx in transactions) {
      if (tx.isDeleted || !tx.amount.isFinite || tx.amount <= 0) continue;
      if (categoryId != null && tx.categoryId != categoryId) continue;
      double value = tx.amount;
      if (walletId != null) {
        if (tx.type == 'transfer' && tx.destinationWalletId == tx.walletId) continue;
        final isIn = (tx.type == 'income' && tx.walletId == walletId) || _isWalletTransferIn(tx, walletId);
        final isOut = (!SplitBillService.isBarterSettlementTransaction(tx) && tx.type == 'expense' && tx.walletId == walletId) || _isWalletTransferOut(tx, walletId);
        if (type == 'income' && !isIn) continue;
        if (type == 'transfer' && (tx.type != 'transfer' || (tx.walletId != walletId && tx.destinationWalletId != walletId))) continue;
        if (type != 'income' && type != 'transfer' && !isOut) continue;
      } else {
        if (PocketLedgerMatcher.isPocketRef(tx.externalRef)) continue;
        if (type == 'income') {
          if (tx.type != 'income' || SplitBillService.isReimbursementTransaction(tx)) continue;
        } else if (type == 'transfer') {
          if (tx.type != 'transfer') continue;
        } else {
          if (tx.type != 'expense') continue;
          value = SplitBillService.effectiveExpenseAmount(tx, recTotals);
          if (value <= 0) continue;
        }
      }
      final diff = calendarDayDiff(monday, tx.transactionDate.toLocal());
      if (diff >= 0 && diff < 7) dailySpend[diff] += value;
    }
    return dailySpend;
  }

  /// Generates 30 labels with 5 evenly spaced date interval markers.
  static List<String> compute30DayLabels({DateTime? referenceDate}) {
    final now = (referenceDate ?? DateTime.now()).toLocal();
    return List.generate(30, (i) {
      if (i == 0 || i == 7 || i == 14 || i == 21 || i == 29) {
        final d = DateTime(now.year, now.month, now.day - (29 - i));
        return '${d.day}/${d.month}';
      }
      return '';
    });
  }

  /// Pure filtering and searching logic for active transaction list views.
  static List<TransactionEntry> filterTransactions({
    required List<TransactionEntry> transactions,
    required List<WalletEntry> wallets,
    String query = '',
    String typeFilter = 'all',
    String? walletFilter,
  }) {
    final cleanQuery = query.trim().toLowerCase();
    final walletNames = {for (final w in wallets) w.id: w.name.toLowerCase()};

    return transactions.where((tx) {
      if (tx.isDeleted) return false;
      if (cleanQuery.isNotEmpty) {
        final notes = (tx.notes ?? '').toLowerCase();
        final type = tx.type.toLowerCase();
        final amt = tx.amount.toString();
        final walletName = walletNames[tx.walletId] ?? '';
        final destWalletName = tx.destinationWalletId != null ? (walletNames[tx.destinationWalletId!] ?? '') : '';
        final typeIndo = tx.type == 'income' ? 'pemasukan masuk' : (tx.type == 'expense' ? 'pengeluaran keluar' : 'transfer mutasi');
        final match = notes.contains(cleanQuery) || type.contains(cleanQuery) || typeIndo.contains(cleanQuery) ||
            amt.contains(cleanQuery) || walletName.contains(cleanQuery) || destWalletName.contains(cleanQuery);
        if (!match) return false;
      }
      if (typeFilter != 'all' && tx.type != typeFilter) return false;
      if (walletFilter != null && tx.walletId != walletFilter && tx.destinationWalletId != walletFilter) return false;
      return true;
    }).toList();
  }

  /// Computes historical stock-like balance trajectory for Kantong Tabungan.
  static PocketStockTrendResult computePocketTrendSeries({
    required double currentTotal, required List<TransactionEntry> transactions, required String filter, DateTime? referenceDate,
  }) =>
      PocketTrendService.computePocketTrendSeries(currentTotal: currentTotal, transactions: transactions, filter: filter, referenceDate: referenceDate);
}
