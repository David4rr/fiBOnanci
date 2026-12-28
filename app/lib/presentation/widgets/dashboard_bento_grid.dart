import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../core/storage/daily_budget_snapshot_store.dart';
import '../../data/database/app_database.dart';
import '../../domain/services/cashflow_calendar_service.dart';
import '../../domain/services/daily_pace_calculator.dart';
import '../../domain/services/safe_to_spend_service.dart';
import '../modals/dashboard_modals.dart';
import '../modals/safe_to_spend_modal.dart';
import 'dashboard/dashboard_hero_folder_card.dart';
import 'dashboard/dashboard_wealth_bills_band.dart';

/// V2 Dashboard top summary uniting the Neo-Chartreuse Hero Folder
/// (Safe-to-Spend + Daily Quota) and open 50/50 Total Kekayaan / Tagihan band.
class DashboardBentoGrid extends StatelessWidget {
  final SafeToSpendMetrics metrics;
  final List<WalletEntry> wallets;
  final List<SubscriptionEntry> subscriptions;
  final NumberFormat currencyFormatter;
  final VoidCallback onNavigateToWallets;
  final VoidCallback onNavigateToSubscriptions;
  final bool isBalanceHidden;
  final double todayExpense;
  final double? todayOperationalDebit;
  final int? streak;
  final String? profileId;
  final int cycleDay;
  final DateTime? referenceDate;
  final DateTime? trackingStartDate;
  final List<TransactionEntry>? transactions;
  final List<ReceivableEntry> receivables;

  const DashboardBentoGrid({
    super.key,
    required this.metrics,
    required this.wallets,
    required this.subscriptions,
    required this.currencyFormatter,
    required this.onNavigateToWallets,
    required this.onNavigateToSubscriptions,
    this.isBalanceHidden = false,
    this.todayExpense = 0.0,
    this.todayOperationalDebit,
    this.streak,
    this.profileId,
    this.cycleDay = 1,
    this.referenceDate,
    this.trackingStartDate,
    this.transactions,
    this.receivables = const [],
  });

  int _resolveStreak(DailyPaceSnapshot pace) {
    if (streak != null) return streak!;
    if (transactions == null || transactions!.isEmpty) return 0;
    return CashflowCalendarService.calculateCurrentStreak(
      transactions: transactions!,
      receivables: receivables,
      dailySafePace: pace.dailyLimit,
      operationalWalletIds: metrics.isAllWallets ? null : metrics.selectedWalletIds,
      dailyPaceSnapshots: DailyBudgetSnapshotStore.getSnapshots(profileId),
      includeToday: false,
      referenceDate: referenceDate,
      trackingStartDate: trackingStartDate,
    );
  }

  @override
  Widget build(BuildContext context) {
    final pace = DailyPaceCalculator.calculate(
      metrics: metrics,
      todayExpense: todayExpense,
      todayOperationalDebit: todayOperationalDebit,
    );
    final resolvedStreak = _resolveStreak(pace);
    final refDate = referenceDate ?? DateTime.now();

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 6, 20, 0),
      child: Column(
        children: [
          DashboardHeroFolderCard(
            metrics: metrics,
            pace: pace,
            currencyFormatter: currencyFormatter,
            isBalanceHidden: isBalanceHidden,
            streak: resolvedStreak,
            onTapMonthly: () => SafeToSpendModal.show(context, wallets),
            onTapDaily: () => DailyPaceModal.show(
              context,
              metrics,
              todayExpense: pace.todayExpense,
              todayOperationalDebit: todayOperationalDebit,
              referenceDate: referenceDate,
              streak: resolvedStreak,
            ),
          ),
          const SizedBox(height: 14),
          DashboardWealthBillsBand(
            metrics: metrics,
            wallets: wallets,
            subscriptions: subscriptions,
            currencyFormatter: currencyFormatter,
            isBalanceHidden: isBalanceHidden,
            referenceDate: refDate,
            cycleDay: cycleDay,
            onTapWealth: onNavigateToWallets,
            onTapBills: onNavigateToSubscriptions,
          ),
          const SizedBox(height: 14),
        ],
      ),
    );
  }
}
