import 'package:flutter/foundation.dart';
import '../../data/database/app_database.dart';
import '../../domain/services/cashflow_analytics_service.dart';
import '../../domain/services/financial_health_service.dart';
import '../../domain/services/safe_to_spend_service.dart';
import '../../domain/services/split_bill_service.dart';

enum FinanceStatus { initial, loading, success, failure }

class FinanceState {
  final FinanceStatus status;
  final List<WalletEntry> wallets;
  final List<CategoryEntry> categories;
  final List<TransactionEntry> transactions;
  final List<SubscriptionEntry> subscriptions;
  final List<PocketEntry> pockets;
  final List<ProfileEntry> profiles;
  final List<ReceivableEntry> receivables;
  final ProfileEntry? activeProfile;
  final SafeToSpendMetrics metrics;
  final MonthlyCashflow monthlyCashflow;
  final FinancialHealthReport healthReport;
  final Set<String>? safeToSpendWalletIds; // null = all wallets
  final int budgetCycleDay, exchangeRateVersion, totalTransactionCount;
  final int? resolvedCurrentStreak;
  final DateTime? transactionsWindowStart;
  final bool isBalanceHidden, isHighRefreshRate;
  final String? errorMessage;

  const FinanceState._({
    required this.status, required this.wallets, required this.categories, required this.transactions,
    required this.subscriptions, required this.pockets, required this.profiles, required this.receivables,
    required this.activeProfile, required this.safeToSpendWalletIds, required this.budgetCycleDay,
    required this.isBalanceHidden, required this.isHighRefreshRate, required this.exchangeRateVersion,
    required this.totalTransactionCount, required this.transactionsWindowStart, required this.metrics,
    this.resolvedCurrentStreak, required this.monthlyCashflow, required this.healthReport, required this.errorMessage,
  });

  factory FinanceState({
    FinanceStatus status = FinanceStatus.initial, List<WalletEntry> wallets = const [],
    List<CategoryEntry> categories = const [], List<TransactionEntry> transactions = const [],
    List<SubscriptionEntry> subscriptions = const [], List<PocketEntry> pockets = const [],
    List<ProfileEntry> profiles = const [], List<ReceivableEntry> receivables = const [],
    ProfileEntry? activeProfile, Set<String>? safeToSpendWalletIds, int budgetCycleDay = 1,
    bool isBalanceHidden = false, bool isHighRefreshRate = true, int exchangeRateVersion = 0,
    int? totalTransactionCount, int? resolvedCurrentStreak, DateTime? transactionsWindowStart, SafeToSpendMetrics? metrics,
    MonthlyCashflow? monthlyCashflow, FinancialHealthReport? healthReport, String? errorMessage,
  }) {
    final resolvedMetrics = metrics ??
        SafeToSpendService.calculate(wallets: wallets, subscriptions: subscriptions, selectedWalletIds: safeToSpendWalletIds, cycleDay: budgetCycleDay);
    final resolvedCashflow = monthlyCashflow ??
        CashflowAnalyticsService.calculateMonthlyCashflow(transactions, receivables: receivables);
    final resolvedHealth = healthReport ??
        FinancialHealthService.evaluate(
          wallets: wallets, pockets: pockets, subscriptions: subscriptions,
          monthlyCashflow: resolvedCashflow, safeToSpend: resolvedMetrics,
          monthlyIncomeTarget: (activeProfile ?? profiles.where((p) => p.isActive).firstOrNull)?.monthlyIncomeTarget,
        );
    final resolvedCount = (totalTransactionCount != null && totalTransactionCount >= transactions.length) ? totalTransactionCount : transactions.length;
    return FinanceState._(
      status: status, wallets: wallets, categories: categories, transactions: transactions,
      subscriptions: subscriptions, pockets: pockets, profiles: profiles, receivables: receivables,
      activeProfile: activeProfile, safeToSpendWalletIds: safeToSpendWalletIds,
      budgetCycleDay: budgetCycleDay, isBalanceHidden: isBalanceHidden,
      isHighRefreshRate: isHighRefreshRate, exchangeRateVersion: exchangeRateVersion,
      totalTransactionCount: resolvedCount, resolvedCurrentStreak: resolvedCurrentStreak, transactionsWindowStart: transactionsWindowStart,
      metrics: resolvedMetrics, monthlyCashflow: resolvedCashflow,
      healthReport: resolvedHealth, errorMessage: errorMessage,
    );
  }

  static final ProfileEntry _defaultFallback = ProfileEntry(
    id: 'default_profile_1', username: 'Pengguna', fullName: 'Pengguna fiBOnanci',
    email: null, phone: null, avatarPath: 'preset:avatar_1', occupation: null, bio: null,
    currency: 'IDR', monthlyIncomeTarget: null, isActive: true,
    createdAt: DateTime(2026, 1, 1), updatedAt: DateTime(2026, 1, 1), isSynced: false, isDeleted: false,
  );

  ProfileEntry get profile =>
      activeProfile ??
      (profiles.where((p) => p.isActive).firstOrNull ?? (profiles.isNotEmpty ? profiles.first : _defaultFallback));

  List<ReceivableEntry> get pendingReceivables =>
      receivables.where((r) => !r.isDeleted && !r.isSettled).toList();

  double get totalPendingReceivables => SplitBillService.totalPendingReceivables(receivables);
  bool get hasOlderTransactions => transactionsWindowStart != null && totalTransactionCount > transactions.length;

  FinanceState copyWith({
    FinanceStatus? status,
    List<WalletEntry>? wallets,
    List<CategoryEntry>? categories,
    List<TransactionEntry>? transactions,
    List<SubscriptionEntry>? subscriptions,
    List<PocketEntry>? pockets,
    List<ProfileEntry>? profiles,
    List<ReceivableEntry>? receivables,
    ProfileEntry? activeProfile,
    bool clearActiveProfile = false,
    Set<String>? safeToSpendWalletIds,
    bool clearSafeToSpendWallets = false,
    SafeToSpendMetrics? metrics,
    MonthlyCashflow? monthlyCashflow,
    FinancialHealthReport? healthReport,
    int? budgetCycleDay,
    bool? isBalanceHidden,
    bool? isHighRefreshRate,
    int? exchangeRateVersion,
    int? totalTransactionCount,
    int? resolvedCurrentStreak,
    bool clearResolvedCurrentStreak = false,
    DateTime? transactionsWindowStart,
    bool clearTransactionsWindowStart = false,
    String? errorMessage,
    bool clearErrorMessage = false,
  }) {
    final nextWallets = wallets ?? this.wallets;
    final nextSubs = subscriptions ?? this.subscriptions;
    final nextTx = transactions ?? this.transactions;
    final nextPockets = pockets ?? this.pockets;
    final nextProfiles = profiles ?? this.profiles;
    final nextRec = receivables ?? this.receivables;
    final nextActiveProfile = clearActiveProfile ? null : (activeProfile ?? this.activeProfile);
    final nextWalletIds = clearSafeToSpendWallets ? null : (safeToSpendWalletIds ?? this.safeToSpendWalletIds);
    final nextCycleDay = budgetCycleDay ?? this.budgetCycleDay;
    final prevTarget = (this.activeProfile ?? this.profiles.where((p) => p.isActive).firstOrNull)?.monthlyIncomeTarget;
    final resolvedProfile = nextActiveProfile ?? nextProfiles.where((p) => p.isActive).firstOrNull;

    final sameSts = identical(nextWallets, this.wallets) && identical(nextSubs, this.subscriptions) &&
        setEquals(nextWalletIds, this.safeToSpendWalletIds) && nextCycleDay == this.budgetCycleDay;
    final nextMetrics = metrics ??
        (sameSts ? this.metrics : SafeToSpendService.calculate(wallets: nextWallets, subscriptions: nextSubs, selectedWalletIds: nextWalletIds, cycleDay: nextCycleDay));
    final sameCf = identical(nextTx, this.transactions) && identical(nextRec, this.receivables);
    final nextCashflow = monthlyCashflow ??
        (sameCf ? this.monthlyCashflow : CashflowAnalyticsService.calculateMonthlyCashflow(nextTx, receivables: nextRec));
    final sameHealth = sameSts && sameCf && identical(nextPockets, this.pockets) && resolvedProfile?.monthlyIncomeTarget == prevTarget;
    final nextHealth = healthReport ??
        (sameHealth && metrics == null && monthlyCashflow == null
            ? this.healthReport
            : FinancialHealthService.evaluate(
                wallets: nextWallets, pockets: nextPockets, subscriptions: nextSubs,
                monthlyCashflow: nextCashflow, safeToSpend: nextMetrics,
                monthlyIncomeTarget: resolvedProfile?.monthlyIncomeTarget,
              ));

    final nextWindowStart = clearTransactionsWindowStart ? null : (transactionsWindowStart ?? this.transactionsWindowStart);
    final rawTotalCount = totalTransactionCount ?? (nextWindowStart == null ? nextTx.length : this.totalTransactionCount);
    final nextTotalCount = rawTotalCount < nextTx.length ? nextTx.length : rawTotalCount;
    final nextStreak = clearResolvedCurrentStreak ? null : (resolvedCurrentStreak ?? (sameCf && sameSts ? this.resolvedCurrentStreak : null));
    return FinanceState._(
      status: status ?? this.status, wallets: nextWallets, categories: categories ?? this.categories,
      transactions: nextTx, subscriptions: nextSubs, pockets: nextPockets, profiles: nextProfiles,
      receivables: nextRec, activeProfile: nextActiveProfile, safeToSpendWalletIds: nextWalletIds,
      budgetCycleDay: nextCycleDay, isBalanceHidden: isBalanceHidden ?? this.isBalanceHidden,
      isHighRefreshRate: isHighRefreshRate ?? this.isHighRefreshRate,
      exchangeRateVersion: exchangeRateVersion ?? this.exchangeRateVersion,
      totalTransactionCount: nextTotalCount, resolvedCurrentStreak: nextStreak, transactionsWindowStart: nextWindowStart,
      metrics: nextMetrics, monthlyCashflow: nextCashflow, healthReport: nextHealth,
      errorMessage: clearErrorMessage ? null : (errorMessage ?? this.errorMessage),
    );
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is FinanceState &&
          status == other.status && errorMessage == other.errorMessage &&
          metrics == other.metrics && monthlyCashflow == other.monthlyCashflow &&
          setEquals(safeToSpendWalletIds, other.safeToSpendWalletIds) &&
          budgetCycleDay == other.budgetCycleDay && isBalanceHidden == other.isBalanceHidden &&
          isHighRefreshRate == other.isHighRefreshRate && exchangeRateVersion == other.exchangeRateVersion &&
          totalTransactionCount == other.totalTransactionCount && resolvedCurrentStreak == other.resolvedCurrentStreak && transactionsWindowStart == other.transactionsWindowStart &&
          listEquals(wallets, other.wallets) && listEquals(categories, other.categories) &&
          listEquals(transactions, other.transactions) && listEquals(subscriptions, other.subscriptions) &&
          listEquals(pockets, other.pockets) && listEquals(profiles, other.profiles) &&
          listEquals(receivables, other.receivables) && activeProfile == other.activeProfile &&
          healthReport.overallScore == other.healthReport.overallScore &&
          healthReport.tier == other.healthReport.tier &&
          healthReport.emergencyRunway.score == other.healthReport.emergencyRunway.score &&
          healthReport.fixedCommitment.score == other.healthReport.fixedCommitment.score &&
          healthReport.savingsMargin.score == other.healthReport.savingsMargin.score &&
          healthReport.spendPacing.score == other.healthReport.spendPacing.score;

  @override
  int get hashCode => Object.hashAll([
        status, errorMessage, metrics, monthlyCashflow, safeToSpendWalletIds?.length,
        wallets.length, categories.length, transactions.length, subscriptions.length,
        pockets.length, profiles.length, receivables.length, activeProfile,
        budgetCycleDay, isBalanceHidden, isHighRefreshRate, exchangeRateVersion,
        totalTransactionCount, resolvedCurrentStreak, transactionsWindowStart, healthReport.overallScore, healthReport.tier,
      ]);
}
