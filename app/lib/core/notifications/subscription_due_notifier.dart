import 'package:flutter/foundation.dart';

import '../../data/database/app_database.dart';
import '../l10n/locale_notifier.dart';
import '../storage/reminder_preferences_storage.dart';
import 'in_app_notification_storage.dart';
import 'subscription_notification_calculator.dart';

/// Triggers an immediate catch-up reminder when an unpaid bill/installment
/// missed its scheduled alarm (e.g. due today past 08:00, overdue, or H-1/H-3).
class SubscriptionDueNotifier {
  static const int maxSessionKeys = 200;
  static final Set<String> _sessionNotifiedKeys = {};

  @visibleForTesting
  static void resetForTest() => _sessionNotifiedKeys.clear();

  @visibleForTesting
  static int get sessionKeyCount => _sessionNotifiedKeys.length;

  static void _recordKey(String key) {
    if (_sessionNotifiedKeys.contains(key)) return;
    while (_sessionNotifiedKeys.length >= maxSessionKeys) {
      _sessionNotifiedKeys.remove(_sessionNotifiedKeys.first);
    }
    _sessionNotifiedKeys.add(key);
  }

  static int _calendarDayDiff(DateTime a, DateTime b) =>
      DateTime.utc(a.year, a.month, a.day).difference(DateTime.utc(b.year, b.month, b.day)).inDays;

  static bool _isAlreadyPaidForDue(SubscriptionEntry sub) {
    final paidRaw = sub.lastPaidDate;
    if (paidRaw == null) return false;
    final paid = paidRaw.toLocal();
    final due = sub.nextDueDate.toLocal();
    if (sub.billingCycle == 'yearly') return paid.year >= due.year;
    if (sub.billingCycle == 'weekly') return _calendarDayDiff(due, paid) <= 6;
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
    if (!sub.cost.isFinite || sub.cost <= 0) return false;
    if (sub.isInstallment && sub.totalCycles != null && sub.paidCycles >= sub.totalCycles!) return false;
    if (_isAlreadyPaidForDue(sub)) return false;

    final now = (referenceDate ?? DateTime.now()).toLocal();
    final due = sub.nextDueDate.toLocal();
    final enabled = (reminderDaysBefore ?? ReminderPreferencesStorage.enabledDays).toList()..sort();

    int? matchedDay;
    for (final d in enabled) {
      final hour = d == 0 ? 8 : 9;
      final scheduledTime = DateTime(due.year, due.month, due.day - d, hour, 0);
      if (!now.isBefore(scheduledTime)) {
        matchedDay = d;
        break;
      }
    }
    if (matchedDay == null) return false;

    final dueKey = '${sub.id}|${due.year}-${due.month}-${due.day}|$matchedDay';
    if (_sessionNotifiedKeys.contains(dueKey)) return false;

    final alreadyInBox = InAppNotificationStorage.notifications.any((n) {
      final ts = n.timestamp.toLocal();
      return n.payload == sub.id && _calendarDayDiff(ts, now) == 0;
    });
    if (alreadyInBox) {
      _recordKey(dueKey);
      return false;
    }

    _recordKey(dueKey);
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
                ? l10n.notifBillH3Body(formattedCost, due.day)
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
