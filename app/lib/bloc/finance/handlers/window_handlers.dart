part of '../finance_bloc.dart';

extension WindowBlocHandlers on FinanceBloc {
  void scheduleWindowMetadataRefresh(List<TransactionEntry> windowTxs, int gen) {
    final pId = _activeProfileId;
    if (pId == null) return;
    final windowStart = _activeWindowStart;
    final receivables = state.receivables;
    final safePace = state.metrics.safeToSpendDaily;
    final trackingStart = state.activeProfile?.createdAt;
    unawaited(() async {
      try {
        final count = await repository.countActiveTransactions(profileId: pId);
        if (isClosed || gen != _streamGen) return;
        add(_TransactionCountUpdated(count, gen));
        final hasOlder = windowStart != null && count > windowTxs.length;
        final streak = await StreakWindowResolver.resolveCurrentStreak(
          repository: repository,
          profileId: pId,
          initialTransactions: windowTxs,
          receivables: receivables,
          dailySafePace: safePace,
          windowStart: windowStart,
          hasOlderTransactions: hasOlder,
          trackingStartDate: trackingStart,
        );
        if (!isClosed && gen == _streamGen) add(_StreakResolved(streak, gen));
        await SpendingStreakNotifier.checkAndNotify(
          transactions: windowTxs,
          receivables: receivables,
          dailySafePace: safePace,
          currentStreak: streak,
        );
      } on Object catch (e, st) {
        _reportStreamError('streak & jumlah transaksi', e, st);
      }
    }());
  }
}
