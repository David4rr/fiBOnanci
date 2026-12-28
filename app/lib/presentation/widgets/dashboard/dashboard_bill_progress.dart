import 'dart:math' as math;

import '../../../data/database/app_database.dart';
import '../../../domain/services/safe_to_spend_service.dart';
import '../../../domain/services/subscription_schedule_service.dart';

/// Active-cycle paid vs pending subscription tally derived strictly from persisted rows.
class CycleBillProgress {
  final int paid;
  final int pending;
  const CycleBillProgress({required this.paid, required this.pending});

  int get total => paid + pending;
  double get ratio => total > 0 ? (paid / total).clamp(0.0, 1.0) : 0.0;

  static CycleBillProgress compute({
    required List<WalletEntry> wallets,
    required List<SubscriptionEntry> subscriptions,
    required SafeToSpendMetrics metrics,
    required DateTime referenceDate,
    required int cycleDay,
  }) {
    final now = SubscriptionScheduleService.dateOnly(referenceDate);
    final activeIds = {for (final w in wallets) if (!w.isDeleted) w.id};
    final DateTime cycleStart;
    if (cycleDay <= 1) {
      cycleStart = DateTime(now.year, now.month, 1);
    } else {
      final curCut = math.min(cycleDay, DateTime(now.year, now.month + 1, 0).day);
      if (now.day >= curCut) {
        cycleStart = DateTime(now.year, now.month, curCut);
      } else {
        final prevCut = math.min(cycleDay, DateTime(now.year, now.month, 0).day);
        cycleStart = DateTime(now.year, now.month - 1, prevCut);
      }
    }

    var paid = 0;
    var pending = 0;
    for (final sub in subscriptions) {
      if (sub.isDeleted || sub.status != 'active' || !activeIds.contains(sub.walletId)) continue;
      if (!metrics.isAllWallets && !metrics.selectedWalletIds.contains(sub.walletId)) continue;
      if (SubscriptionScheduleService.isPendingInCycle(sub, referenceDate: now, cycleDay: cycleDay)) {
        pending++;
      } else if (sub.lastPaidDate != null && !SubscriptionScheduleService.dateOnly(sub.lastPaidDate!).isBefore(cycleStart)) {
        paid++;
      }
    }
    return CycleBillProgress(paid: paid, pending: pending);
  }
}
