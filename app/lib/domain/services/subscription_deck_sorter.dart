import '../../data/database/app_database.dart';
import 'subscription_schedule_service.dart';

/// Pure Dart sorter for [SubscriptionStackedDeck]:
/// - Top stack (`index < focusIndex`): paid-this-month & completed installments.
/// - Center (`focusIndex`): nearest due unpaid bill.
/// - Bottom stack (`index > focusIndex`): upcoming unpaid bills by nearest due date.
class SubscriptionDeckSorter {
  static bool isPaidOrCompleted(
    SubscriptionEntry sub, {
    DateTime? referenceDate,
  }) {
    final now = referenceDate ?? DateTime.now();
    if (sub.status == 'completed') return true;
    if (sub.isInstallment &&
        sub.totalCycles != null &&
        sub.paidCycles >= sub.totalCycles!) {
      return true;
    }
    return sub.lastPaidDate != null &&
        sub.lastPaidDate!.year == now.year &&
        sub.lastPaidDate!.month == now.month;
  }

  static ({List<SubscriptionEntry> items, int focusIndex}) sortForDeck(
    List<SubscriptionEntry> subscriptions, {
    DateTime? referenceDate,
  }) {
    if (subscriptions.isEmpty) {
      return (items: const [], focusIndex: 0);
    }
    final now = referenceDate ?? DateTime.now();
    final paid = <SubscriptionEntry>[];
    final unpaid = <SubscriptionEntry>[];

    for (final sub in subscriptions) {
      if (isPaidOrCompleted(sub, referenceDate: now)) {
        paid.add(sub);
      } else {
        unpaid.add(sub);
      }
    }

    int compareByDue(SubscriptionEntry a, SubscriptionEntry b) {
      final dateCmp = SubscriptionScheduleService.dateOnly(a.nextDueDate)
          .compareTo(SubscriptionScheduleService.dateOnly(b.nextDueDate));
      if (dateCmp != 0) return dateCmp;
      final dayCmp = a.dueDay.compareTo(b.dueDay);
      if (dayCmp != 0) return dayCmp;
      return a.title.toLowerCase().compareTo(b.title.toLowerCase());
    }

    paid.sort(compareByDue);
    unpaid.sort(compareByDue);

    final sorted = [...paid, ...unpaid];
    final focusIndex = unpaid.isNotEmpty ? paid.length : sorted.length - 1;
    return (items: sorted, focusIndex: focusIndex);
  }
}
