import '../cashflow_analytics_service.dart';
import 'cashflow_calendar_models.dart';

class CashflowStreakCalculator {
  static DateTime _dayOnly(DateTime d) {
    final l = d.toLocal();
    return DateTime(l.year, l.month, l.day);
  }

  static (int current, int longest) calculateGlobalStreaks({
    required Map<DateTime, double> allDailyExpenses,
    required DateTime? effectiveTrackingStart,
    required DateTime today,
    required double dailySafePace,
  }) {
    if (effectiveTrackingStart == null) return (0, 0);
    final start = _dayOnly(effectiveTrackingStart);
    final end = _dayOnly(today);
    if (start.isAfter(end)) return (0, 0);
    final safePace = (dailySafePace.isFinite && dailySafePace > 0) ? dailySafePace : 0.0;

    bool isDayHemat(DateTime d) {
      final exp = allDailyExpenses[DateTime(d.year, d.month, d.day)] ?? 0.0;
      return safePace > 0 ? (exp <= safePace) : (exp == 0.0);
    }

    int currentStreak = 0;
    var cursor = end;
    while (!cursor.isBefore(start)) {
      if (isDayHemat(cursor)) {
        currentStreak++;
        cursor = DateTime(cursor.year, cursor.month, cursor.day - 1);
      } else {
        break;
      }
    }

    int longestStreak = 0;
    int running = 0;
    cursor = start;
    while (!cursor.isAfter(end)) {
      if (isDayHemat(cursor)) {
        running++;
        if (running > longestStreak) longestStreak = running;
      } else {
        running = 0;
      }
      cursor = DateTime(cursor.year, cursor.month, cursor.day + 1);
    }
    return (currentStreak, longestStreak);
  }

  static List<WeekStreakDay> calculateCurrentWeekStreak({
    required DateTime today,
    required DateTime? effectiveTrackingStart,
    required Map<DateTime, double> allDailyExpenses,
    required double dailySafePace,
    required int currentStreak,
  }) {
    final end = _dayOnly(today);
    final start = effectiveTrackingStart != null ? _dayOnly(effectiveTrackingStart) : null;
    final safePace = (dailySafePace.isFinite && dailySafePace > 0) ? dailySafePace : 0.0;
    final monday = DateTime(end.year, end.month, end.day - (end.weekday - 1));
    const labels = ['S', 'S', 'R', 'K', 'J', 'S', 'M'];

    return List.generate(7, (i) {
      final d = DateTime(monday.year, monday.month, monday.day + i);
      final isToday = d.year == end.year && d.month == end.month && d.day == end.day;
      final isFuture = d.isAfter(end);
      final isBefore = start != null && d.isBefore(start);

      var isStreakDay = false;
      if (!isFuture && !isBefore) {
        final exp = allDailyExpenses[d] ?? 0.0;
        final isHemat = safePace > 0 ? (exp <= safePace) : (exp == 0.0);
        final diffDays = CashflowAnalyticsService.calendarDayDiff(d, end);
        isStreakDay = isHemat && diffDays >= 0 && diffDays < currentStreak;
      }

      return WeekStreakDay(date: d, dayLabel: labels[i], isStreakDay: isStreakDay, isToday: isToday, isFuture: isFuture);
    });
  }
}
