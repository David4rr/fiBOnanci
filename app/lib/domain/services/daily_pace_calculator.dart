import '../../data/database/app_database.dart';
import 'pocket_ledger_matcher.dart';
import 'safe_to_spend_service.dart';
import 'split_bill_service.dart';

/// Start-of-day quota and remaining daily allowance after today's spending.
class DailyPaceSnapshot {
  final double dailyLimit;
  final double todayExpense;
  final double remainingQuota;
  final double displayAmount;

  const DailyPaceSnapshot({
    required this.dailyLimit,
    required this.todayExpense,
    required this.remainingQuota,
    required this.displayAmount,
  });

  bool get isOverBudget => remainingQuota < 0;
}

/// Today's operational expense and actual wallet debit scoped to Safe-to-Spend wallets.
class TodayPaceUsage {
  final double effectiveExpense;
  final double operationalWalletDebit;

  const TodayPaceUsage({
    required this.effectiveExpense,
    required this.operationalWalletDebit,
  });
}

/// Pure calculations keeping Card 4, DailyPaceModal, and nudges on one exact number
/// without double-counting today's already-debited spending across remaining days.
class DailyPaceCalculator {
  DailyPaceCalculator._();

  /// Computes today's effective personal expense and actual wallet debit strictly
  /// across the active Safe-to-Spend wallets (excluding pocket refs and barter debits).
  static TodayPaceUsage computeTodayUsage({
    required List<TransactionEntry> todayTransactions,
    required List<ReceivableEntry> receivables,
    required SafeToSpendMetrics metrics,
  }) {
    final recTotals = SplitBillService.totalsByTransaction(receivables);
    var effectiveExpense = 0.0;
    var walletDebit = 0.0;
    for (final tx in todayTransactions) {
      if (tx.isDeleted || tx.type != 'expense' || !tx.amount.isFinite || tx.amount <= 0) continue;
      if (PocketLedgerMatcher.isPocketRef(tx.externalRef)) continue;
      if (!metrics.isAllWallets && !metrics.selectedWalletIds.contains(tx.walletId)) continue;
      effectiveExpense += SplitBillService.effectiveExpenseAmount(tx, recTotals);
      if (!SplitBillService.isBarterSettlementTransaction(tx)) {
        walletDebit += tx.amount;
      }
    }
    return TodayPaceUsage(effectiveExpense: effectiveExpense, operationalWalletDebit: walletDebit);
  }

  /// Derives the remaining daily quota for today.
  /// When [todayOperationalDebit] is supplied, restores today's debited amount onto
  /// [SafeToSpendMetrics.safeToSpendMonthly] to obtain the true start-of-day quota
  /// before subtracting [todayExpense] (avoiding double-counting).
  static DailyPaceSnapshot calculate({
    required SafeToSpendMetrics metrics,
    required double todayExpense,
    double? todayOperationalDebit,
  }) {
    final spend = (todayExpense.isFinite && todayExpense > 0) ? todayExpense : 0.0;
    final divisor = metrics.daysRemainingInMonth > 0 ? metrics.daysRemainingInMonth : 1;
    final double dailyLimit;
    if (todayOperationalDebit != null && todayOperationalDebit.isFinite && todayOperationalDebit >= 0) {
      final startOfDayMonthly = metrics.safeToSpendMonthly + todayOperationalDebit;
      dailyLimit = startOfDayMonthly > 0 ? (startOfDayMonthly / divisor) : 0.0;
    } else {
      dailyLimit = (metrics.safeToSpendDaily.isFinite && metrics.safeToSpendDaily > 0) ? metrics.safeToSpendDaily : 0.0;
    }
    final remaining = dailyLimit - spend;
    return DailyPaceSnapshot(
      dailyLimit: dailyLimit,
      todayExpense: spend,
      remainingQuota: remaining,
      displayAmount: remaining > 0 ? remaining : 0.0,
    );
  }

  /// Resolves the exact start-of-day spending limit for [referenceDate] from all
  /// transactions without double-counting today's operational spending.
  static double resolveTodayDailyLimit({
    required List<TransactionEntry> transactions,
    required List<ReceivableEntry> receivables,
    required SafeToSpendMetrics metrics,
    DateTime? referenceDate,
  }) {
    final n = (referenceDate ?? DateTime.now()).toLocal();
    final todayTxs = transactions.where((t) {
      final d = t.transactionDate.toLocal();
      return d.year == n.year && d.month == n.month && d.day == n.day;
    }).toList();
    final usage = computeTodayUsage(todayTransactions: todayTxs, receivables: receivables, metrics: metrics);
    return calculate(metrics: metrics, todayExpense: usage.effectiveExpense, todayOperationalDebit: usage.operationalWalletDebit).dailyLimit;
  }
}
