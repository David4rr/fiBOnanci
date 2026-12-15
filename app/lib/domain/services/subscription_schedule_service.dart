import 'dart:math';

import '../../data/database/app_database.dart';

/// Pure deterministic calendar and budget-cycle math for subscriptions and installments.
/// Single source of truth used by UI selectors, Safe-to-Spend, Auto-Deduct, notifications, and DB v7 migration.
class SubscriptionScheduleService {
  static const Set<String> validBillingCycles = {'weekly', 'monthly', 'yearly'};

  static void validateBillingCycle(String cycle) {
    if (!validBillingCycles.contains(cycle)) {
      throw ArgumentError.value(cycle, 'billingCycle', 'Siklus tagihan tidak valid.');
    }
  }

  /// Strips time components to local calendar date (00:00:00), normalizing UTC instants first.
  static DateTime dateOnly(DateTime d) {
    final local = d.toLocal();
    return DateTime(local.year, local.month, local.day);
  }

  /// Resolves a valid calendar date for [year] and [month] (handles month > 12 or < 1)
  /// clamping [dueDay] to the month's maximum day (e.g., 31 -> 28 in Feb).
  static DateTime clampedMonthDate(int year, int month, int dueDay) {
    final normalized = DateTime(year, month, 1);
    final maxDays = DateTime(normalized.year, normalized.month + 1, 0).day;
    return DateTime(normalized.year, normalized.month, dueDay.clamp(1, maxDays));
  }

  /// Default month offset when adding a new subscription:
  /// If [dueDay] has already passed in [referenceDate]'s local month, defaults to next month (1);
  /// otherwise defaults to current month (0).
  static int defaultMonthOffset({
    required int dueDay,
    required DateTime referenceDate,
  }) =>
      referenceDate.toLocal().day > dueDay ? 1 : 0;

  /// Computes the explicit first due date given [dueDay], [monthOffset], and [referenceDate].
  static DateTime resolveFirstDueDate({
    required int dueDay,
    required int monthOffset,
    required DateTime referenceDate,
    String billingCycle = 'monthly',
  }) {
    validateBillingCycle(billingCycle);
    final today = dateOnly(referenceDate);
    if (billingCycle == 'weekly') {
      final targetWeekday = dueDay.clamp(1, 7);
      final daysAhead = (targetWeekday - today.weekday) % 7;
      return DateTime(today.year, today.month, today.day + daysAhead + (monthOffset * 7));
    }
    if (billingCycle == 'yearly') {
      return clampedMonthDate(today.year + monthOffset, today.month, dueDay);
    }
    return clampedMonthDate(today.year, today.month + monthOffset, dueDay);
  }

  /// Updates [currentNextDueDate] when the due-day slider moves to [newDueDay].
  static DateTime applyDayChange({
    required DateTime currentNextDueDate,
    required int newDueDay,
    required bool preserveMonth,
    required DateTime referenceDate,
    String billingCycle = 'monthly',
  }) {
    validateBillingCycle(billingCycle);
    final base = dateOnly(currentNextDueDate);
    if (preserveMonth) {
      if (billingCycle == 'weekly') {
        final targetWeekday = newDueDay.clamp(1, 7);
        return DateTime(base.year, base.month, base.day + (targetWeekday - base.weekday));
      }
      return clampedMonthDate(base.year, base.month, newDueDay);
    }
    final offset = billingCycle == 'weekly'
        ? 0
        : defaultMonthOffset(dueDay: newDueDay, referenceDate: referenceDate);
    return resolveFirstDueDate(
      dueDay: newDueDay,
      monthOffset: offset,
      referenceDate: referenceDate,
      billingCycle: billingCycle,
    );
  }

  /// Advances [currentNextDueDate] by exactly one [billingCycle] while preserving [dueDay]
  /// using calendar arithmetic so DST shifts never lose or duplicate a day.
  static DateTime advanceNextDueDate({
    required DateTime currentNextDueDate,
    required int dueDay,
    required String billingCycle,
  }) {
    validateBillingCycle(billingCycle);
    final base = dateOnly(currentNextDueDate);
    if (billingCycle == 'weekly') return DateTime(base.year, base.month, base.day + 7);
    if (billingCycle == 'yearly') return clampedMonthDate(base.year + 1, base.month, dueDay);
    return clampedMonthDate(base.year, base.month + 1, dueDay);
  }

  /// Rewinds [currentNextDueDate] by one [billingCycle] when reversing a paid subscription transaction.
  static DateTime rewindNextDueDate({
    required DateTime currentNextDueDate,
    required int dueDay,
    required String billingCycle,
  }) {
    validateBillingCycle(billingCycle);
    final base = dateOnly(currentNextDueDate);
    if (billingCycle == 'weekly') return DateTime(base.year, base.month, base.day - 7);
    if (billingCycle == 'yearly') return clampedMonthDate(base.year - 1, base.month, dueDay);
    return clampedMonthDate(base.year, base.month - 1, dueDay);
  }

  /// Exclusive upper bound of the active budget cycle for [referenceDate] and [cycleDay].
  static DateTime nextCutoffDate({required DateTime referenceDate, int cycleDay = 1}) {
    final now = dateOnly(referenceDate);
    if (cycleDay <= 1) return DateTime(now.year, now.month + 1, 1);
    final curCut = min(cycleDay, DateTime(now.year, now.month + 1, 0).day);
    if (now.day < curCut) return DateTime(now.year, now.month, curCut);
    final nxtCut = min(cycleDay, DateTime(now.year, now.month + 2, 0).day);
    return DateTime(now.year, now.month + 1, nxtCut);
  }

  /// Returns true if [sub] is an active, uncompleted bill whose [SubscriptionEntry.nextDueDate]
  /// falls before the end of the active budget cycle.
  static bool isPendingInCycle(
    SubscriptionEntry sub, {
    required DateTime referenceDate,
    int cycleDay = 1,
  }) {
    if (sub.isDeleted || sub.status != 'active') return false;
    if (sub.isInstallment && sub.totalCycles != null && sub.paidCycles >= sub.totalCycles!) return false;
    if (sub.isInstallment && sub.deadlineDate != null && dateOnly(referenceDate).isAfter(dateOnly(sub.deadlineDate!))) {
      return false;
    }
    return dateOnly(sub.nextDueDate).isBefore(nextCutoffDate(referenceDate: referenceDate, cycleDay: cycleDay));
  }

  /// Computes the explicit [deadlineDate] (end of final installment cycle) starting from [firstDueDate].
  static DateTime calculateInstallmentDeadline({
    required DateTime firstDueDate,
    required int dueDay,
    required int totalCycles,
    int paidCycles = 0,
    String billingCycle = 'monthly',
  }) {
    validateBillingCycle(billingCycle);
    if (totalCycles <= 0 || paidCycles < 0) {
      throw ArgumentError('Jumlah siklus cicilan tidak valid.');
    }
    final first = dateOnly(firstDueDate);
    final remaining = (totalCycles - paidCycles).clamp(1, 120);
    final DateTime end;
    if (billingCycle == 'weekly') {
      end = DateTime(first.year, first.month, first.day + (remaining - 1) * 7);
    } else if (billingCycle == 'yearly') {
      end = clampedMonthDate(first.year + remaining - 1, first.month, dueDay);
    } else {
      end = clampedMonthDate(first.year, first.month + remaining - 1, dueDay);
    }
    return DateTime(end.year, end.month, end.day, 23, 59, 59);
  }

  /// Converts a legacy Drift v6 row (which lacked nextDueDate) into an explicit v7 nextDueDate.
  static DateTime migrateLegacyNextDueDate({
    required int dueDay,
    required String billingCycle,
    required DateTime createdAt,
    DateTime? lastPaidDate,
  }) {
    validateBillingCycle(billingCycle);
    if (lastPaidDate != null) {
      if (billingCycle == 'weekly') {
        final paid = dateOnly(lastPaidDate);
        final diff = (dueDay.clamp(1, 7) - paid.weekday) % 7;
        return DateTime(paid.year, paid.month, paid.day + (diff == 0 ? 7 : diff));
      }
      return advanceNextDueDate(currentNextDueDate: lastPaidDate, dueDay: dueDay, billingCycle: billingCycle);
    }
    final created = dateOnly(createdAt);
    final offset = billingCycle == 'weekly'
        ? 0
        : (created.isAfter(clampedMonthDate(created.year, created.month, dueDay)) ? 1 : 0);
    return resolveFirstDueDate(dueDay: dueDay, monthOffset: offset, referenceDate: created, billingCycle: billingCycle);
  }
}
