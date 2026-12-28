import '../../data/database/app_database.dart';
import 'calendar/cashflow_calendar_models.dart';
import 'calendar/cashflow_streak_calculator.dart';
import 'pocket_ledger_matcher.dart';
import 'split_bill_service.dart';

export 'calendar/cashflow_calendar_models.dart';
export 'calendar/cashflow_streak_calculator.dart';

class CashflowCalendarService {
  static int getDaysInMonth(int year, int month) => DateTime(year, month + 1, 0).day;

  static String formatCompactAmount(double amount) {
    if (!amount.isFinite) return '0';
    final abs = amount.abs();
    if (abs >= 1000000000) return '${(abs / 1000000000).toStringAsFixed(abs >= 10000000000 ? 0 : 1)}B';
    if (abs >= 1000000) return '${(abs / 1000000).toStringAsFixed(abs >= 10000000 ? 0 : 1)}M';
    if (abs >= 1000) return '${(abs / 1000).toStringAsFixed(0)}k';
    return abs.toInt().toString();
  }

  static String getCellLabel(DailyCashflowSummary summary) {
    if (summary.status == DayActivityStatus.neutral) return '';
    if (summary.isNoSpendDay && summary.totalIncome == 0.0) return 'Rp 0';
    if (summary.totalIncome > summary.totalExpense) return '+${formatCompactAmount(summary.netCashflow)}';
    if (summary.totalExpense > 0) return formatCompactAmount(summary.totalExpense);
    return '';
  }

  static bool isOperationalTransaction(TransactionEntry t) =>
      !t.isDeleted &&
      t.amount.isFinite &&
      t.amount > 0 &&
      (t.type == 'income' || t.type == 'expense') &&
      !PocketLedgerMatcher.isPocketRef(t.externalRef) &&
      !SplitBillService.isReimbursementTransaction(t);

  static bool _inOperationalWallets(TransactionEntry t, Set<String>? walletIds) =>
      walletIds == null || walletIds.isEmpty || walletIds.contains(t.walletId);

  /// Accumulates effective daily operational expenses up to [maxDay] and returns
  /// the earliest operational transaction day encountered in [transactions].
  static DateTime? accumulateDailyExpenses({
    required List<TransactionEntry> transactions, required Map<String, double> recTotals,
    required DateTime maxDay, required Map<DateTime, double> target, DateTime? earliestSoFar,
    Set<String>? operationalWalletIds,
  }) {
    var earliest = earliestSoFar;
    for (final t in transactions) {
      if (!isOperationalTransaction(t)) continue;
      final txDay = _localDay(t.transactionDate);
      if (txDay.isAfter(maxDay)) continue;
      if (earliest == null || txDay.isBefore(earliest)) earliest = txDay;
      if (t.type == 'expense' && _inOperationalWallets(t, operationalWalletIds)) {
        final eff = SplitBillService.effectiveExpenseAmount(t, recTotals);
        if (eff.isFinite && eff > 0) target[txDay] = (target[txDay] ?? 0.0) + eff;
      }
    }
    return earliest;
  }

  static DateTime _localDay(DateTime d) {
    final l = d.toLocal();
    return DateTime(l.year, l.month, l.day);
  }

  static int calculateCurrentStreak({
    required List<TransactionEntry> transactions,
    required double dailySafePace,
    List<ReceivableEntry> receivables = const [],
    Set<String>? operationalWalletIds,
    Map<DateTime, double>? dailyPaceSnapshots,
    bool includeToday = false,
    DateTime? referenceDate,
    DateTime? trackingStartDate,
  }) {
    final today = _localDay(referenceDate ?? DateTime.now());
    final safePace = (dailySafePace.isFinite && dailySafePace > 0) ? dailySafePace : 0.0;
    final recTotals = SplitBillService.totalsByTransaction(receivables);
    final allDailyExpenses = <DateTime, double>{};
    final start = accumulateDailyExpenses(
      transactions: transactions, recTotals: recTotals, maxDay: today, target: allDailyExpenses,
      earliestSoFar: trackingStartDate != null ? _localDay(trackingStartDate) : null,
      operationalWalletIds: operationalWalletIds,
    );
    final (streak, _) = CashflowStreakCalculator.calculateGlobalStreaks(
      allDailyExpenses: allDailyExpenses, effectiveTrackingStart: start, today: today,
      dailySafePace: safePace, dailyPaceSnapshots: dailyPaceSnapshots, includeToday: includeToday,
    );
    return streak;
  }

  static MonthCashflowReport calculate({
    required List<TransactionEntry> transactions,
    required int year,
    required int month,
    double dailySafePace = 0.0,
    List<ReceivableEntry> receivables = const [],
    Set<String>? operationalWalletIds,
    Map<DateTime, double>? dailyPaceSnapshots,
    bool includeToday = false,
    DateTime? referenceDate,
    DateTime? trackingStartDate,
  }) {
    final today = _localDay(referenceDate ?? DateTime.now());
    final safePace = (dailySafePace.isFinite && dailySafePace > 0) ? dailySafePace : 0.0;
    final daysInMonth = getDaysInMonth(year, month);
    final recTotals = SplitBillService.totalsByTransaction(receivables);
    var effectiveTrackingStart = trackingStartDate != null ? _localDay(trackingStartDate) : null;

    final txsByDay = <int, List<TransactionEntry>>{};
    final allDailyExpenses = <DateTime, double>{};

    for (final t in transactions) {
      if (!isOperationalTransaction(t)) continue;
      final local = t.transactionDate.toLocal();
      final txDay = DateTime(local.year, local.month, local.day);
      if (!txDay.isAfter(today)) {
        if (effectiveTrackingStart == null || txDay.isBefore(effectiveTrackingStart)) {
          effectiveTrackingStart = txDay;
        }
        if (t.type == 'expense' && _inOperationalWallets(t, operationalWalletIds)) {
          final eff = SplitBillService.effectiveExpenseAmount(t, recTotals);
          if (eff > 0) allDailyExpenses[txDay] = (allDailyExpenses[txDay] ?? 0.0) + eff;
        }
      }
      if (local.year == year && local.month == month) (txsByDay[local.day] ??= []).add(t);
    }

    final dailyMap = <int, DailyCashflowSummary>{};
    double monthIncome = 0.0, monthExpense = 0.0;
    int totalNoSpend = 0, totalHemat = 0;

    for (int day = 1; day <= daysInMonth; day++) {
      final date = DateTime(year, month, day);
      final isFuture = date.isAfter(today);
      final isBeforeTracking = effectiveTrackingStart == null || date.isBefore(effectiveTrackingStart);
      final dayTxs = txsByDay[day] ?? const <TransactionEntry>[];
      if (dayTxs.length > 1) dayTxs.sort((a, b) => b.transactionDate.compareTo(a.transactionDate));

      double income = 0.0, expense = 0.0, opExpense = 0.0;
      for (final tx in dayTxs) {
        if (tx.type == 'income') {
          income += tx.amount;
        } else if (tx.type == 'expense') {
          final eff = SplitBillService.effectiveExpenseAmount(tx, recTotals);
          expense += eff;
          if (_inOperationalWallets(tx, operationalWalletIds)) opExpense += eff;
        }
      }
      if (!isFuture) {
        monthIncome += income;
        monthExpense += expense;
      }

      final dayPace = CashflowStreakCalculator.limitForDay(date, safePace, dailyPaceSnapshots);
      final isNoSpend = !isFuture && !isBeforeTracking && opExpense == 0.0;
      final isHemat = !isFuture && !isBeforeTracking && CashflowStreakCalculator.isWithinLimit(opExpense, dayPace);
      if (isNoSpend) totalNoSpend++;
      if (isHemat) totalHemat++;

      final DayActivityStatus status;
      if (isFuture || isBeforeTracking) {
        status = DayActivityStatus.neutral;
      } else if (expense == 0.0 && income == 0.0) {
        status = DayActivityStatus.noSpend;
      } else if (income > expense) {
        status = DayActivityStatus.netPositive;
      } else if (opExpense > 0 && !CashflowStreakCalculator.isWithinLimit(opExpense, dayPace)) {
        status = DayActivityStatus.overPace;
      } else if (expense > 0) {
        status = DayActivityStatus.safePace;
      } else {
        status = DayActivityStatus.noSpend;
      }

      dailyMap[day] = DailyCashflowSummary(
        date: date, totalIncome: income, totalExpense: expense, netCashflow: income - expense,
        transactionCount: dayTxs.length, transactions: dayTxs, status: status,
        isNoSpendDay: isNoSpend, isHematDay: isHemat, dailySafePace: dayPace,
      );
    }

    final (currentStreak, longestStreak) = CashflowStreakCalculator.calculateGlobalStreaks(
      allDailyExpenses: allDailyExpenses, effectiveTrackingStart: effectiveTrackingStart, today: today,
      dailySafePace: safePace, dailyPaceSnapshots: dailyPaceSnapshots, includeToday: includeToday,
    );
    final currentWeekStreak = CashflowStreakCalculator.calculateCurrentWeekStreak(
      today: today, effectiveTrackingStart: effectiveTrackingStart, allDailyExpenses: allDailyExpenses,
      dailySafePace: safePace, currentStreak: currentStreak, dailyPaceSnapshots: dailyPaceSnapshots, includeToday: includeToday,
    );

    return MonthCashflowReport(
      year: year, month: month, dailySummaries: dailyMap, totalHematDays: totalHemat, totalNoSpendDays: totalNoSpend,
      currentStreak: currentStreak, longestStreak: longestStreak, monthTotalIncome: monthIncome,
      monthTotalExpense: monthExpense, monthNetCashflow: monthIncome - monthExpense, currentWeekStreak: currentWeekStreak,
    );
  }
}
