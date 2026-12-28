part of '../finance_bloc.dart';

extension WindowBlocHandlers on FinanceBloc {
  void scheduleWindowMetadataRefresh(List<TransactionEntry> windowTxs, int gen, {bool checkNotifications = true}) {
    final pId = _activeProfileId;
    if (pId == null) return;
    final windowStart = _activeWindowStart;
    final receivables = state.receivables;
    final metrics = state.metrics;
    final trackingStart = state.activeProfile?.createdAt;
    final operationalWalletIds = metrics.isAllWallets ? null : metrics.selectedWalletIds;
    final nowLocal = DateTime.now().toLocal();
    final dailyLimit = DailyPaceCalculator.resolveTodayDailyLimit(
      transactions: windowTxs,
      receivables: receivables,
      metrics: metrics,
      referenceDate: nowLocal,
    );

    unawaited(() async {
      try {
        await DailyBudgetSnapshotStore.recordTodaySnapshot(pId, nowLocal, dailyLimit);
        final snapshots = DailyBudgetSnapshotStore.getSnapshots(pId);
        final count = await repository.countActiveTransactions(profileId: pId);
        if (isClosed || gen != _streamGen) return;
        add(_TransactionCountUpdated(count, gen));
        final hasOlder = windowStart != null && count > windowTxs.length;
        final streak = await StreakWindowResolver.resolveCurrentStreak(
          repository: repository,
          profileId: pId,
          initialTransactions: windowTxs,
          receivables: receivables,
          dailySafePace: dailyLimit,
          operationalWalletIds: operationalWalletIds,
          dailyPaceSnapshots: snapshots,
          includeToday: false,
          windowStart: windowStart,
          hasOlderTransactions: hasOlder,
          trackingStartDate: trackingStart,
        );
        if (!isClosed && gen == _streamGen) add(_StreakResolved(streak, gen));
        if (checkNotifications) {
          await SpendingStreakNotifier.checkAndNotify(
            transactions: windowTxs,
            receivables: receivables,
            dailySafePace: dailyLimit,
            operationalWalletIds: operationalWalletIds,
            dailyPaceSnapshots: snapshots,
            currentStreak: streak,
          );
        }
      } on Object catch (e, st) {
        _reportStreamError('streak & jumlah transaksi', e, st);
      }
    }());
  }
}
