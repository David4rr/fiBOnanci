import '../../data/database/app_database.dart';
import 'cashflow_analytics_service.dart';
import 'subscription_schedule_service.dart';

bool _setEquals<T>(Set<T> a, Set<T> b) => a.length == b.length && a.every(b.contains);

enum FinancialHealthStatus {
  comfortable, // >= 30% buffer (NeoChartreuse)
  caution,     // 0% - 30% buffer (Amber)
  deficit,     // <= 0% buffer (Rose/Red)
}

class SafeToSpendMetrics {
  final double totalRealBalance; // Grand total assets across all active wallets
  final double operationalBalance; // Total balance across selected operational wallets
  final double pendingBills;
  final int pendingBillsCount;
  final double safeToSpendMonthly;
  final double safeToSpendDaily;
  final int daysRemainingInMonth;
  final FinancialHealthStatus healthStatus;
  final Set<String> selectedWalletIds; // empty = all wallets
  final bool isAllWallets;
  final int selectedWalletsCount;

  const SafeToSpendMetrics({
    required this.totalRealBalance,
    double? operationalBalance,
    required this.pendingBills,
    this.pendingBillsCount = 0,
    required this.safeToSpendMonthly,
    required this.safeToSpendDaily,
    required this.daysRemainingInMonth,
    required this.healthStatus,
    this.selectedWalletIds = const {},
    this.isAllWallets = true,
    this.selectedWalletsCount = 0,
  }) : operationalBalance = operationalBalance ?? totalRealBalance;

  String get statusLabel => switch (healthStatus) {
    FinancialHealthStatus.comfortable => 'Sangat Aman',
    FinancialHealthStatus.caution => 'Waspada',
    FinancialHealthStatus.deficit => 'Defisit Tagihan',
  };

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is SafeToSpendMetrics &&
          runtimeType == other.runtimeType &&
          totalRealBalance == other.totalRealBalance &&
          operationalBalance == other.operationalBalance &&
          pendingBills == other.pendingBills &&
          pendingBillsCount == other.pendingBillsCount &&
          safeToSpendMonthly == other.safeToSpendMonthly &&
          safeToSpendDaily == other.safeToSpendDaily &&
          daysRemainingInMonth == other.daysRemainingInMonth &&
          healthStatus == other.healthStatus &&
          isAllWallets == other.isAllWallets &&
          selectedWalletsCount == other.selectedWalletsCount &&
          _setEquals(selectedWalletIds, other.selectedWalletIds);

  @override
  int get hashCode => Object.hash(
        totalRealBalance,
        operationalBalance,
        pendingBills,
        pendingBillsCount,
        safeToSpendMonthly,
        safeToSpendDaily,
        daysRemainingInMonth,
        healthStatus,
        isAllWallets,
        selectedWalletsCount,
        selectedWalletIds.length,
      );
}

class SafeToSpendService {
  /// Pure deterministic calculation of Safe-to-Spend metrics
  static SafeToSpendMetrics calculate({
    required List<WalletEntry> wallets,
    required List<SubscriptionEntry> subscriptions,
    Set<String>? selectedWalletIds,
    DateTime? referenceDate,
    int cycleDay = 1,
  }) {
    final now = (referenceDate ?? DateTime.now()).toLocal();
    final activeWallets = wallets.where((w) => !w.isDeleted && w.balance.isFinite).toList();
    final activeIds = {for (final w in activeWallets) w.id};
    final intersected = selectedWalletIds?.intersection(activeIds);
    final bool isAll = intersected == null || intersected.isEmpty || intersected.length == activeIds.length;
    final targetWalletIds = isAll ? <String>{} : intersected;

    // 1. Calculate Grand Total Assets (all active wallets) and Operational Balance (selected wallets)
    double grandTotalBalance = 0.0;
    double operationalBalance = 0.0;
    int count = 0;
    for (final wallet in activeWallets) {
      grandTotalBalance += wallet.balance;
      if (isAll || targetWalletIds.contains(wallet.id)) {
        operationalBalance += wallet.balance;
        count++;
      }
    }

    // 2. Calculate Pending Bills for active wallets inside the active budget cycle
    double pendingBills = 0.0;
    int pendingBillsCount = 0;
    for (final sub in subscriptions) {
      if (!sub.cost.isFinite || sub.cost <= 0 || !activeIds.contains(sub.walletId)) continue;
      if (!SubscriptionScheduleService.isPendingInCycle(sub, referenceDate: now, cycleDay: cycleDay)) {
        continue;
      }
      if (isAll || targetWalletIds.contains(sub.walletId)) {
        pendingBills += sub.cost;
        pendingBillsCount++;
      }
    }
    final safeToSpendMonthly = operationalBalance - pendingBills;

    // 4. DST-safe calendar days remaining in current budget cycle
    final nextCutoff = SubscriptionScheduleService.nextCutoffDate(referenceDate: now, cycleDay: cycleDay);
    final daysRemaining = CashflowAnalyticsService.calendarDayDiff(now, nextCutoff);
    final divisor = daysRemaining > 0 ? daysRemaining : 1;

    // 5. Compute Daily Safe-to-Spend Allowance
    final safeToSpendDaily = safeToSpendMonthly > 0 ? (safeToSpendMonthly / divisor) : 0.0;

    // 6. Evaluate Financial Health Status based on operational balance
    final FinancialHealthStatus status;
    if (operationalBalance <= 0 || safeToSpendMonthly <= 0) {
      status = FinancialHealthStatus.deficit;
    } else {
      final ratio = safeToSpendMonthly / operationalBalance;
      if (ratio >= 0.30) {
        status = FinancialHealthStatus.comfortable;
      } else {
        status = FinancialHealthStatus.caution;
      }
    }

    return SafeToSpendMetrics(
      totalRealBalance: grandTotalBalance,
      operationalBalance: operationalBalance,
      pendingBills: pendingBills,
      pendingBillsCount: pendingBillsCount,
      safeToSpendMonthly: safeToSpendMonthly,
      safeToSpendDaily: safeToSpendDaily,
      daysRemainingInMonth: daysRemaining,
      healthStatus: status,
      selectedWalletIds: targetWalletIds,
      isAllWallets: isAll,
      selectedWalletsCount: isAll ? activeWallets.length : count,
    );
  }
}
