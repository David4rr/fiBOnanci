import '../cashflow_analytics_service.dart';
import 'cashflow_calendar_models.dart';

class CashflowStreakCalculator {
  static DateTime _dayOnly(DateTime d) {
    final l = d.toLocal();
    return DateTime(l.year, l.month, l.day);
  }

  static double limitForDay(DateTime day, double fallbackPace, Map<DateTime, double>? snapshots) {
    final snap = snapshots?[DateTime(day.year, day.month, day.day)];
    final raw = snap ?? fallbackPace;
    return (raw.isFinite && raw > 0) ? raw : 0.0;
  }

  static bool isWithinLimit(double expense, double limit) {
    final exp = (expense.isFinite && expense > 0) ? expense : 0.0;
    return limit > 0 ? exp <= limit : exp == 0.0;
  }

  /// Calculates unbroken Hemat streaks.
  /// When [includeToday] is false (best-practice default), only completed days ending
  /// yesterday count toward [current] and [longest], preventing phantom +1 streaks at
  /// 00:01 or on first signup while still resetting [current] to 0 immediately if today
  /// already exceeded today's quota.
  static (int current, int longest) calculateGlobalStreaks({
    required Map<DateTime, double> allDailyExpenses,
    required DateTime? effectiveTrackingStart,
    required DateTime today,
    required double dailySafePace,
    Map<DateTime, double>? dailyPaceSnapshots,
    bool includeToday = false,
  }) {
    if (effectiveTrackingStart == null) return (0, 0);
    final start = _dayOnly(effectiveTrackingStart);
    final end = _dayOnly(today);
    if (start.isAfter(end)) return (0, 0);
    final fallback = (dailySafePace.isFinite && dailySafePace > 0) ? dailySafePace : 0.0;

    bool isDayHemat(DateTime d) {
      final key = DateTime(d.year, d.month, d.day);
      final exp = allDailyExpenses[key] ?? 0.0;
      return isWithinLimit(exp, limitForDay(key, fallback, dailyPaceSnapshots));
    }

    final lastEvaluatedDay = includeToday ? end : DateTime(end.year, end.month, end.day - 1);
    final todayBroken = !includeToday && !isDayHemat(end);

    int currentStreak = 0;
    if (!todayBroken) {
      var cursor = lastEvaluatedDay;
      while (!cursor.isBefore(start)) {
        if (isDayHemat(cursor)) {
          currentStreak++;
          cursor = DateTime(cursor.year, cursor.month, cursor.day - 1);
        } else {
          break;
        }
      }
    }

    int longestStreak = 0;
    int running = 0;
    var scan = start;
    while (!scan.isAfter(lastEvaluatedDay)) {
      if (isDayHemat(scan)) {
        running++;
        if (running > longestStreak) longestStreak = running;
      } else {
        running = 0;
      }
      scan = DateTime(scan.year, scan.month, scan.day + 1);
    }
    return (currentStreak, longestStreak);
  }

  static List<WeekStreakDay> calculateCurrentWeekStreak({
    required DateTime today,
    required DateTime? effectiveTrackingStart,
    required Map<DateTime, double> allDailyExpenses,
    required double dailySafePace,
    required int currentStreak,
    Map<DateTime, double>? dailyPaceSnapshots,
    bool includeToday = false,
  }) {
    final end = _dayOnly(today);
    final start = effectiveTrackingStart != null ? _dayOnly(effectiveTrackingStart) : null;
    final fallback = (dailySafePace.isFinite && dailySafePace > 0) ? dailySafePace : 0.0;
    final monday = DateTime(end.year, end.month, end.day - (end.weekday - 1));
    const labels = ['S', 'S', 'R', 'K', 'J', 'S', 'M'];

    return List.generate(7, (i) {
      final d = DateTime(monday.year, monday.month, monday.day + i);
      final isToday = d.year == end.year && d.month == end.month && d.day == end.day;
      final isFuture = d.isAfter(end);
      final isBefore = start != null && d.isBefore(start);

      var isStreakDay = false;
      if (!isFuture && !isBefore && (includeToday || !isToday)) {
        final exp = allDailyExpenses[d] ?? 0.0;
        final isHemat = isWithinLimit(exp, limitForDay(d, fallback, dailyPaceSnapshots));
        final diffDays = CashflowAnalyticsService.calendarDayDiff(d, end);
        final inRange = includeToday
            ? (diffDays >= 0 && diffDays < currentStreak)
            : (diffDays >= 1 && diffDays <= currentStreak);
        isStreakDay = isHemat && inRange;
      }

      return WeekStreakDay(date: d, dayLabel: labels[i], isStreakDay: isStreakDay, isToday: isToday, isFuture: isFuture);
    });
  }
}
