import 'package:flutter/foundation.dart';

import '../../data/database/app_database.dart';
import '../../domain/services/cashflow_calendar_service.dart';
import '../../domain/services/pocket_ledger_matcher.dart';
import '../../domain/services/split_bill_service.dart';
import '../l10n/locale_notifier.dart';
import 'local_notification_service.dart';

class SpendingStreakAlert {
  final String title;
  final String body;
  final int alertLevel;

  const SpendingStreakAlert({
    required this.title,
    required this.body,
    required this.alertLevel,
  });
}

class SpendingStreakNotifier {
  static String? _lastAlertDateKey;
  static int _lastAlertLevel = 0;

  @visibleForTesting
  static void resetStateForTest() {
    _lastAlertDateKey = null;
    _lastAlertLevel = 0;
  }

  static bool _isSameLocalDay(DateTime a, DateTime b) =>
      DateTime.utc(a.year, a.month, a.day).difference(DateTime.utc(b.year, b.month, b.day)).inDays == 0;

  static SpendingStreakAlert? evaluateAlert({
    required double todayExpense,
    required double dailySafePace,
    required int streak,
  }) {
    if (!dailySafePace.isFinite || dailySafePace <= 0 || !todayExpense.isFinite || todayExpense < 0) {
      return null;
    }
    final l10n = AppL10n.current;

    // Strictly '>' matches CashflowStreakCalculator.isWithinLimit ('<=' is still Hemat).
    if (todayExpense > dailySafePace) {
      final body = streak > 1
          ? l10n.notifStreakExceededWithStreak(streak)
          : l10n.notifStreakExceededBody;
      return SpendingStreakAlert(
        title: l10n.notifStreakExceededTitle,
        body: body,
        alertLevel: 2,
      );
    }

    if (todayExpense >= dailySafePace * 0.8) {
      final percent = (todayExpense / dailySafePace * 100).round();
      final body = streak > 1
          ? l10n.notifStreakNearWithStreak(percent, streak)
          : l10n.notifStreakNearBody(percent);
      return SpendingStreakAlert(
        title: l10n.notifStreakNearTitle,
        body: body,
        alertLevel: 1,
      );
    }

    return null;
  }

  static Future<bool> checkAndNotify({
    required List<TransactionEntry> transactions,
    required double dailySafePace,
    List<ReceivableEntry> receivables = const [],
    Set<String>? operationalWalletIds,
    Map<DateTime, double>? dailyPaceSnapshots,
    int? currentStreak,
    DateTime? referenceDate,
  }) async {
    final now = (referenceDate ?? DateTime.now()).toLocal();
    final todayKey = '${now.year}-${now.month}-${now.day}';
    final recTotals = SplitBillService.totalsByTransaction(receivables);

    double todayExpense = 0.0;
    for (final t in transactions) {
      if (t.isDeleted || t.type != 'expense' || !t.amount.isFinite || t.amount <= 0) continue;
      if (PocketLedgerMatcher.isPocketRef(t.externalRef)) continue;
      if (SplitBillService.isReimbursementTransaction(t)) continue;
      if (operationalWalletIds != null && operationalWalletIds.isNotEmpty && !operationalWalletIds.contains(t.walletId)) {
        continue;
      }
      final txLocal = t.transactionDate.toLocal();
      if (_isSameLocalDay(txLocal, now)) {
        final effective = SplitBillService.effectiveExpenseAmount(t, recTotals);
        if (effective.isFinite && effective > 0) todayExpense += effective;
      }
    }

    final streak = currentStreak ??
        CashflowCalendarService.calculateCurrentStreak(
          transactions: transactions,
          receivables: receivables,
          dailySafePace: dailySafePace,
          operationalWalletIds: operationalWalletIds,
          dailyPaceSnapshots: dailyPaceSnapshots,
          referenceDate: now,
        );

    final alert = evaluateAlert(
      todayExpense: todayExpense,
      dailySafePace: dailySafePace,
      streak: streak,
    );

    if (alert == null) return false;
    if (_lastAlertDateKey == todayKey && _lastAlertLevel >= alert.alertLevel) {
      return false;
    }

    _lastAlertDateKey = todayKey;
    _lastAlertLevel = alert.alertLevel;

    await LocalNotificationService.instance.showInstantReceipt(
      id: 998000 + alert.alertLevel,
      title: alert.title,
      body: alert.body,
    );

    return true;
  }
}
