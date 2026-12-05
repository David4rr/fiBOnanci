import '../../data/database/app_database.dart';
import '../l10n/locale_notifier.dart';
import '../storage/reminder_preferences_storage.dart';
import 'in_app_notification_storage.dart';
import 'subscription_notification_calculator.dart';

/// Triggers an immediate catch-up reminder when an unpaid bill/installment
/// missed its scheduled alarm (e.g. due today past 08:00, overdue, or H-1/H-3).
class SubscriptionDueNotifier {
  static final Set<String> _sessionNotifiedKeys = {};

  static bool _isAlreadyPaidForDue(SubscriptionEntry sub) {
    final paid = sub.lastPaidDate;
    if (paid == null) return false;
    final due = sub.nextDueDate;
    if (sub.billingCycle == 'yearly') return paid.year >= due.year;
    if (sub.billingCycle == 'weekly') return due.difference(paid).inDays.abs() < 7 && !paid.isBefore(due.subtract(const Duration(days: 6)));
    return paid.year > due.year || (paid.year == due.year && paid.month >= due.month);
  }

  static Future<bool> notifyDueIfMissed(
    SubscriptionEntry sub, {
    required Future<void> Function({
      required int id,
      required String title,
      required String body,
      String? payload,
      String category,
    }) showReceipt,
    DateTime? referenceDate,
    Set<int>? reminderDaysBefore,
  }) async {
    if (sub.isDeleted || sub.status != 'active' || sub.autoDeduct) return false;
    if (sub.isInstallment && sub.totalCycles != null && sub.paidCycles >= sub.totalCycles!) return false;
    if (_isAlreadyPaidForDue(sub)) return false;

    final now = referenceDate ?? DateTime.now();
    final enabled = (reminderDaysBefore ?? ReminderPreferencesStorage.enabledDays).toList()..sort();

    int? matchedDay;
    for (final d in enabled) {
      final hour = d == 0 ? 8 : 9;
      final scheduledTime = DateTime(sub.nextDueDate.year, sub.nextDueDate.month, sub.nextDueDate.day - d, hour, 0);
      if (!now.isBefore(scheduledTime)) {
        matchedDay = d;
        break;
      }
    }
    if (matchedDay == null) return false;

    final dueKey = '${sub.id}|${sub.nextDueDate.year}-${sub.nextDueDate.month}-${sub.nextDueDate.day}|$matchedDay';
    if (_sessionNotifiedKeys.contains(dueKey)) return false;

    final alreadyInBox = InAppNotificationStorage.notifications.any(
      (n) => n.payload == sub.id && n.timestamp.year == now.year && n.timestamp.month == now.month && n.timestamp.day == now.day,
    );
    if (alreadyInBox) {
      _sessionNotifiedKeys.add(dueKey);
      return false;
    }

    _sessionNotifiedKeys.add(dueKey);
    final l10n = AppL10n.current;
    final formattedCost = SubscriptionNotificationCalculator.formatRupiah(sub.cost);
    final title = matchedDay == 0
        ? l10n.notifBillH0Title(sub.title)
        : (matchedDay == 1 ? l10n.notifBillH1Title(sub.title) : l10n.notifBillH3Title(sub.title));
    final body = matchedDay == 0
        ? l10n.notifBillH0Body(formattedCost)
        : (matchedDay == 1
            ? l10n.notifBillH1Body(formattedCost)
            : (matchedDay == 3
                ? l10n.notifBillH3Body(formattedCost, sub.nextDueDate.day)
                : l10n.notifBillDaysBeforeBody(formattedCost, matchedDay)));

    await showReceipt(
      id: SubscriptionNotificationCalculator.getBaseId(sub.id) * 10 + matchedDay,
      title: title,
      body: body,
      payload: sub.id,
      category: 'bill',
    );
    return true;
  }
}
