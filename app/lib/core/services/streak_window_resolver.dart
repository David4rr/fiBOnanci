import '../../data/database/app_database.dart';
import '../../data/repositories/finance_repository.dart';
import '../../domain/services/cashflow_analytics_service.dart';
import '../../domain/services/cashflow_calendar_service.dart';
import '../../domain/services/split_bill_service.dart';

/// Computes exact unbroken Hemat streaks beyond the active rolling RAM window
/// by walking backward in indexed SQLite chunks only when needed.
class StreakWindowResolver {
  StreakWindowResolver._();

  static const int chunkDays = 120;
  static const int maxBackChunks = 40;

  static Future<int> resolveCurrentStreak({
    required FinanceRepository repository,
    required String? profileId,
    required List<TransactionEntry> initialTransactions,
    required List<ReceivableEntry> receivables,
    required double dailySafePace,
    required DateTime? windowStart,
    required bool hasOlderTransactions,
    Set<String>? operationalWalletIds,
    Map<DateTime, double>? dailyPaceSnapshots,
    bool includeToday = false,
    DateTime? trackingStartDate,
    DateTime? referenceDate,
  }) async {
    final nowLocal = (referenceDate ?? DateTime.now()).toLocal();
    final today = DateTime(nowLocal.year, nowLocal.month, nowLocal.day);
    final safePace = (dailySafePace.isFinite && dailySafePace > 0) ? dailySafePace : 0.0;
    final baseStreak = CashflowCalendarService.calculateCurrentStreak(
      transactions: initialTransactions,
      receivables: receivables,
      dailySafePace: safePace,
      operationalWalletIds: operationalWalletIds,
      dailyPaceSnapshots: dailyPaceSnapshots,
      includeToday: includeToday,
      referenceDate: today,
      trackingStartDate: trackingStartDate,
    );

    if (!hasOlderTransactions || windowStart == null) return baseStreak;
    final wsLocal = windowStart.toLocal();
    final windowStartDay = DateTime(wsLocal.year, wsLocal.month, wsLocal.day);
    final windowDays = CashflowAnalyticsService.calendarDayDiff(windowStartDay, today) + (includeToday ? 1 : 0);
    final needsBackScan = baseStreak >= windowDays || (initialTransactions.isEmpty && trackingStartDate == null);
    if (!needsBackScan) return baseStreak;

    final recTotals = SplitBillService.totalsByTransaction(receivables);
    final dailyExpenses = <DateTime, double>{};
    DateTime? trackingStartDay;
    if (trackingStartDate != null) {
      final tsLocal = trackingStartDate.toLocal();
      trackingStartDay = DateTime(tsLocal.year, tsLocal.month, tsLocal.day);
    }
    var earliest = CashflowCalendarService.accumulateDailyExpenses(
      transactions: initialTransactions,
      recTotals: recTotals,
      maxDay: today,
      target: dailyExpenses,
      earliestSoFar: trackingStartDay,
      operationalWalletIds: operationalWalletIds,
    );

    var cursorEnd = windowStartDay;
    for (var i = 0; i < maxBackChunks; i++) {
      if (trackingStartDay != null && !cursorEnd.isAfter(trackingStartDay)) break;
      final chunkStart = DateTime(cursorEnd.year, cursorEnd.month, cursorEnd.day - chunkDays);
      final chunkRows = await repository.getTransactionsInRange(
        profileId: profileId,
        startInclusive: chunkStart,
        endExclusive: cursorEnd,
      );
      earliest = CashflowCalendarService.accumulateDailyExpenses(
        transactions: chunkRows,
        recTotals: recTotals,
        maxDay: today,
        target: dailyExpenses,
        earliestSoFar: earliest,
        operationalWalletIds: operationalWalletIds,
      );

      var foundBreak = false;
      var day = DateTime(cursorEnd.year, cursorEnd.month, cursorEnd.day - 1);
      while (!day.isBefore(chunkStart)) {
        if (trackingStartDay != null && day.isBefore(trackingStartDay)) break;
        final exp = dailyExpenses[day] ?? 0.0;
        final dayLimit = CashflowStreakCalculator.limitForDay(day, safePace, dailyPaceSnapshots);
        if (!CashflowStreakCalculator.isWithinLimit(exp, dayLimit)) {
          foundBreak = true;
          break;
        }
        day = DateTime(day.year, day.month, day.day - 1);
      }
      if (foundBreak) break;

      cursorEnd = chunkStart;
      if (trackingStartDay != null && !cursorEnd.isAfter(trackingStartDay)) break;
      final hasMore = (await repository.getTransactionsPage(
        profileId: profileId,
        beforeDate: cursorEnd,
        limit: 1,
      )).isNotEmpty;
      if (!hasMore) break;
    }

    final (current, _) = CashflowStreakCalculator.calculateGlobalStreaks(
      allDailyExpenses: dailyExpenses,
      effectiveTrackingStart: earliest,
      today: today,
      dailySafePace: safePace,
      dailyPaceSnapshots: dailyPaceSnapshots,
      includeToday: includeToday,
    );
    return current;
  }
}
