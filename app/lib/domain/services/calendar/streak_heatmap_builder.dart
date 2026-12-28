import '../../../data/database/app_database.dart';
import '../cashflow_calendar_service.dart';
import '../split_bill_service.dart';

enum HeatmapTier { future, preTracking, overQuota, tight, moderate, light, noSpend }

class StreakHeatmapDay {
  final DateTime date;
  final double expense, income, quota;
  final List<TransactionEntry> transactions;
  final HeatmapTier tier;
  final bool isToday, isFuture, isTracked, isNoSpend, isHemat;

  const StreakHeatmapDay({
    required this.date, required this.expense, required this.income, required this.quota,
    required this.transactions, required this.tier, required this.isToday,
    required this.isFuture, required this.isTracked, required this.isNoSpend, required this.isHemat,
  });

  double get ratio => quota > 0 ? expense / quota : (expense > 0 ? 2.0 : 0.0);
  double get remaining => quota - expense;
}

class StreakHeatmapMonthMark {
  final int col, month, year;
  const StreakHeatmapMonthMark({required this.col, required this.month, required this.year});
}

class StreakHeatmapReport {
  static const int totalWeeks = 14;
  static const int totalDays = totalWeeks * 7;

  final DateTime startDate, endDate, today;
  final List<StreakHeatmapDay> days, currentWeek;
  final Map<DateTime, StreakHeatmapDay> byDate;
  final List<StreakHeatmapMonthMark> monthMarks;
  final int currentStreak, longestStreak, monthHematDays, monthNoSpendDays;
  final double todayExpense, todayQuota;
  final bool hasTracking, isTodayBroken, isFirstDayEmpty;

  const StreakHeatmapReport({
    required this.startDate, required this.endDate, required this.today, required this.days,
    required this.byDate, required this.monthMarks, required this.currentWeek,
    required this.currentStreak, required this.longestStreak,
    required this.monthHematDays, required this.monthNoSpendDays,
    required this.todayExpense, required this.todayQuota,
    required this.hasTracking, required this.isTodayBroken, required this.isFirstDayEmpty,
  });

  double get todayRatio => todayQuota > 0 ? (todayExpense / todayQuota) : (todayExpense > 0 ? 1.0 : 0.0);
  StreakHeatmapDay? dayAt(DateTime d) => byDate[DateTime(d.year, d.month, d.day)];
}

class StreakHeatmapBuilder {
  static DateTime _dayOnly(DateTime d) {
    final l = d.toLocal();
    return DateTime(l.year, l.month, l.day);
  }

  /// Earliest day included in the 14-week grid aligned to [referenceDate]'s Sunday.
  static DateTime windowStartFor(DateTime referenceDate) {
    final today = _dayOnly(referenceDate);
    final weekEnd = DateTime(today.year, today.month, today.day + (7 - today.weekday));
    return DateTime(weekEnd.year, weekEnd.month, weekEnd.day - (StreakHeatmapReport.totalDays - 1));
  }

  static StreakHeatmapReport build({
    required List<TransactionEntry> transactions,
    required double dailySafePace,
    List<ReceivableEntry> receivables = const [],
    Set<String>? operationalWalletIds,
    Map<DateTime, double>? dailyPaceSnapshots,
    DateTime? trackingStartDate,
    DateTime? referenceDate,
  }) {
    final today = _dayOnly(referenceDate ?? DateTime.now());
    final weekEnd = DateTime(today.year, today.month, today.day + (7 - today.weekday));
    final gridStart = DateTime(weekEnd.year, weekEnd.month, weekEnd.day - (StreakHeatmapReport.totalDays - 1));
    final safePace = (dailySafePace.isFinite && dailySafePace > 0) ? dailySafePace : 0.0;
    final recTotals = SplitBillService.totalsByTransaction(receivables);

    var earliest = trackingStartDate != null ? _dayOnly(trackingStartDate) : null;
    final allOpExpenses = <DateTime, double>{};
    final dayIncome = <DateTime, double>{};
    final dayExpenseDisplay = <DateTime, double>{};
    final txsByDate = <DateTime, List<TransactionEntry>>{};

    for (final t in transactions) {
      if (!CashflowCalendarService.isOperationalTransaction(t)) continue;
      final d = _dayOnly(t.transactionDate);
      if (!d.isAfter(today)) {
        if (earliest == null || d.isBefore(earliest)) earliest = d;
        if (t.type == 'expense') {
          final eff = SplitBillService.effectiveExpenseAmount(t, recTotals);
          if (eff.isFinite && eff > 0) {
            dayExpenseDisplay[d] = (dayExpenseDisplay[d] ?? 0.0) + eff;
            if (operationalWalletIds == null || operationalWalletIds.isEmpty || operationalWalletIds.contains(t.walletId)) {
              allOpExpenses[d] = (allOpExpenses[d] ?? 0.0) + eff;
            }
          }
        } else if (t.type == 'income') {
          dayIncome[d] = (dayIncome[d] ?? 0.0) + t.amount;
        }
      }
      if (!d.isBefore(gridStart) && !d.isAfter(weekEnd)) (txsByDate[d] ??= []).add(t);
    }

    final hasTracking = earliest != null && !earliest.isAfter(today);
    final (currentStreak, longestStreak) = CashflowStreakCalculator.calculateGlobalStreaks(
      allDailyExpenses: allOpExpenses, effectiveTrackingStart: earliest, today: today,
      dailySafePace: safePace, dailyPaceSnapshots: dailyPaceSnapshots, includeToday: false,
    );

    final days = <StreakHeatmapDay>[];
    final byDate = <DateTime, StreakHeatmapDay>{};
    final monthMarks = <StreakHeatmapMonthMark>[];
    int monthHemat = 0, monthNoSpend = 0;

    for (int i = 0; i < StreakHeatmapReport.totalDays; i++) {
      final d = DateTime(gridStart.year, gridStart.month, gridStart.day + i);
      final col = i ~/ 7;
      if (d.day == 1 && monthMarks.every((m) => m.col != col)) {
        monthMarks.add(StreakHeatmapMonthMark(col: col, month: d.month, year: d.year));
      }
      final isToday = d == today, isFuture = d.isAfter(today);
      final isTracked = !isFuture && earliest != null && !d.isBefore(earliest);
      final opExp = allOpExpenses[d] ?? 0.0;
      final quota = CashflowStreakCalculator.limitForDay(d, safePace, dailyPaceSnapshots);
      final isNoSpend = isTracked && opExp == 0.0;
      final isHemat = isTracked && CashflowStreakCalculator.isWithinLimit(opExp, quota);
      if (d.year == today.year && d.month == today.month && isTracked) {
        if (isHemat) monthHemat++;
        if (isNoSpend) monthNoSpend++;
      }
      final list = txsByDate[d] ?? const <TransactionEntry>[];
      if (list.length > 1) list.sort((a, b) => b.transactionDate.compareTo(a.transactionDate));
      final item = StreakHeatmapDay(
        date: d, expense: dayExpenseDisplay[d] ?? 0.0, income: dayIncome[d] ?? 0.0, quota: quota,
        transactions: list, tier: _tierFor(isFuture: isFuture, isTracked: isTracked, expense: opExp, quota: quota),
        isToday: isToday, isFuture: isFuture, isTracked: isTracked, isNoSpend: isNoSpend, isHemat: isHemat,
      );
      days.add(item);
      byDate[d] = item;
    }

    final todayOpExp = allOpExpenses[today] ?? 0.0;
    final todayQuota = CashflowStreakCalculator.limitForDay(today, safePace, dailyPaceSnapshots);
    final isTodayBroken = hasTracking && !CashflowStreakCalculator.isWithinLimit(todayOpExp, todayQuota);
    final isFirstDayEmpty = !hasTracking || (earliest == today && todayOpExp == 0.0 && currentStreak == 0 && longestStreak == 0);

    return StreakHeatmapReport(
      startDate: gridStart, endDate: weekEnd, today: today, days: days, byDate: byDate,
      monthMarks: monthMarks, currentWeek: days.sublist(StreakHeatmapReport.totalDays - 7),
      currentStreak: currentStreak, longestStreak: longestStreak,
      monthHematDays: monthHemat, monthNoSpendDays: monthNoSpend,
      todayExpense: todayOpExp, todayQuota: todayQuota,
      hasTracking: hasTracking, isTodayBroken: isTodayBroken, isFirstDayEmpty: isFirstDayEmpty,
    );
  }

  static HeatmapTier _tierFor({required bool isFuture, required bool isTracked, required double expense, required double quota}) {
    if (isFuture) return HeatmapTier.future;
    if (!isTracked) return HeatmapTier.preTracking;
    if (!CashflowStreakCalculator.isWithinLimit(expense, quota)) return HeatmapTier.overQuota;
    if (expense <= 0.0) return HeatmapTier.noSpend;
    final ratio = quota > 0 ? expense / quota : 0.0;
    if (ratio <= 0.40) return HeatmapTier.light;
    if (ratio <= 0.75) return HeatmapTier.moderate;
    return HeatmapTier.tight;
  }
}
