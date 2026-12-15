import 'dart:developer' as developer;
import 'package:drift/drift.dart';
import 'package:flutter/foundation.dart';

import '../../data/database/app_database.dart';
import '../../domain/services/subscription_schedule_service.dart';
import '../l10n/locale_notifier.dart';
import '../notifications/local_notification_service.dart';
import '../notifications/subscription_notification_calculator.dart';

class SubscriptionAutoDeductRunner {
  static final Set<int> _runningDbIds = <int>{};

  @visibleForTesting
  static bool get isRunning => _runningDbIds.isNotEmpty;

  @visibleForTesting
  static void resetLockForTest() => _runningDbIds.clear();

  static bool isDueForAutoDeduct(SubscriptionEntry sub, {DateTime? referenceDate}) {
    if (sub.isDeleted || sub.status != 'active' || !sub.autoDeduct) return false;
    if (!SubscriptionScheduleService.validBillingCycles.contains(sub.billingCycle)) return false;

    final today = SubscriptionScheduleService.dateOnly(referenceDate ?? DateTime.now());
    if (sub.isInstallment) {
      if (sub.totalCycles != null && sub.paidCycles >= sub.totalCycles!) return false;
      if (sub.deadlineDate != null && today.isAfter(SubscriptionScheduleService.dateOnly(sub.deadlineDate!))) {
        return false;
      }
    }

    final due = SubscriptionScheduleService.dateOnly(sub.nextDueDate);
    if (today.isBefore(due)) return false;
    if (sub.lastPaidDate != null && !SubscriptionScheduleService.dateOnly(sub.lastPaidDate!).isBefore(due)) {
      return false;
    }
    return true;
  }

  static Future<List<SubscriptionEntry>> runAutoDeduct({
    required AppDatabase db,
    DateTime? referenceDate,
    void Function(SubscriptionEntry sub)? onDeducted,
  }) async {
    final dbKey = identityHashCode(db);
    if (!_runningDbIds.add(dbKey)) return const [];

    try {
      final now = referenceDate ?? DateTime.now();
      final activeSubs = await (db.select(db.subscriptions)
            ..where((t) =>
                t.isDeleted.equals(false) &
                t.status.equals('active') &
                t.autoDeduct.equals(true)))
          .get();

      final deducted = <SubscriptionEntry>[];
      for (final sub in activeSubs) {
        if (!isDueForAutoDeduct(sub, referenceDate: now)) continue;
        final fresh = await (db.select(db.subscriptions)..where((t) => t.id.equals(sub.id))).getSingleOrNull();
        if (fresh == null || !isDueForAutoDeduct(fresh, referenceDate: now)) continue;

        try {
          await db.markSubscriptionAsPaid(fresh.id, paymentDate: now);
        } on Object catch (e, st) {
          developer.log('Auto-deduct failed for subscription ${fresh.id}', name: 'SubscriptionAutoDeductRunner', error: e, stackTrace: st);
          continue;
        }
        deducted.add(fresh);
        onDeducted?.call(fresh);

        try {
          final l10n = AppL10n.current;
          await LocalNotificationService.instance.showInstantReceipt(
            id: SubscriptionNotificationCalculator.getAutoDeductId(fresh.id),
            title: l10n.notifAutoDeductTitle(fresh.title),
            body: l10n.notifAutoDeductBody(SubscriptionNotificationCalculator.formatRupiah(fresh.cost)),
            payload: fresh.id,
          );
        } on Object catch (e, st) {
          developer.log('Auto-deduct receipt failed for subscription ${fresh.id}', name: 'SubscriptionAutoDeductRunner', error: e, stackTrace: st);
        }
      }
      return deducted;
    } finally {
      _runningDbIds.remove(dbKey);
    }
  }
}
