part of '../app_database.dart';

enum PocketSweepStatus { executed, alreadySweptToday, skippedNoPace, skippedNoAllocation, skippedInsufficientFunds }

class PocketSweepRecord {
  final String pocketName;
  final double amount;
  final bool reminderEnabled;
  const PocketSweepRecord({required this.pocketName, required this.amount, required this.reminderEnabled});
}

class PocketSweepExecutionResult {
  final PocketSweepStatus status;
  final List<PocketSweepRecord> records;
  const PocketSweepExecutionResult(this.status, [this.records = const []]);
}

extension PocketSweepMutation on AppDatabase {
  static const String pocketAutoSweepSource = 'pocket_auto_sweep';

  /// Atomically computes daily Safe-to-Spend surplus from fresh SQLite state and
  /// transfers eligible allocations to `autoSweepSurplus` pockets in one transaction.
  /// Guards same-day idempotency directly in SQLite so crashes after commit cannot double-debit.
  Future<PocketSweepExecutionResult> executeDailySurplusSweepMutation({
    required String profileId,
    required DateTime referenceDate,
    required int cycleDay,
    Set<String>? allowedWalletIds,
  }) {
    final localNow = referenceDate.toLocal();
    final nowUtc = referenceDate.toUtc();
    final startOfToday = DateTime(localNow.year, localNow.month, localNow.day);
    final startOfTomorrow = DateTime(localNow.year, localNow.month, localNow.day + 1);
    final startOfYesterday = DateTime(localNow.year, localNow.month, localNow.day - 1);

    return transaction(() async {
      await _requireActiveProfile(profileId, 'Profil tidak ditemukan atau sudah dihapus.');
      final existingSweeps = await (select(transactions)
            ..where((t) =>
                t.isDeleted.equals(false) &
                profileFilter(t.profileId, profileId) &
                t.source.equals(pocketAutoSweepSource) &
                t.transactionDate.isBiggerOrEqualValue(startOfToday.toUtc()) &
                t.transactionDate.isSmallerThanValue(startOfTomorrow.toUtc()))
            ..limit(1))
          .get();
      if (existingSweeps.isNotEmpty) {
        return const PocketSweepExecutionResult(PocketSweepStatus.alreadySweptToday);
      }

      final profileWallets = await (select(wallets)
            ..where((w) => w.isDeleted.equals(false) & profileFilter(w.profileId, profileId)))
          .get();
      final profileSubs = await (select(subscriptions)
            ..where((s) => s.isDeleted.equals(false) & s.status.isNotValue('cancelled') & profileFilter(s.profileId, profileId)))
          .get();
      final profilePockets = await (select(pockets)
            ..where((p) => p.isDeleted.equals(false) & profileFilter(p.profileId, profileId))
            ..orderBy([(p) => OrderingTerm.asc(p.createdAt)]))
          .get();

      final dailyPace = SafeToSpendService.calculate(
        wallets: profileWallets,
        subscriptions: profileSubs,
        selectedWalletIds: allowedWalletIds,
        cycleDay: cycleDay,
        referenceDate: localNow,
      ).safeToSpendDaily;
      if (!dailyPace.isFinite || dailyPace <= 0) {
        return const PocketSweepExecutionResult(PocketSweepStatus.skippedNoPace);
      }

      final yTxs = await (select(transactions)
            ..where((t) =>
                t.isDeleted.equals(false) &
                profileFilter(t.profileId, profileId) &
                t.type.equals('expense') &
                t.transactionDate.isBiggerOrEqualValue(startOfYesterday.toUtc()) &
                t.transactionDate.isSmallerThanValue(startOfToday.toUtc())))
          .get();
      final activeRecs = await getActiveReceivables(profileId: profileId);
      final recTotals = SplitBillService.totalsByTransaction(activeRecs);
      final yesterdayExpense = yTxs.fold<double>(
        0.0,
        (sum, tx) => PocketLedgerMatcher.isPocketRef(tx.externalRef)
            ? sum
            : sum + SplitBillService.effectiveExpenseAmount(tx, recTotals),
      );
      final leftover = (dailyPace - yesterdayExpense).floorToDouble();
      final allocations = PocketSurplusSweepService.calculateSweep(
        leftoverSurplus: leftover,
        pockets: profilePockets,
      );
      if (allocations.isEmpty) {
        return const PocketSweepExecutionResult(PocketSweepStatus.skippedNoAllocation);
      }

      final eligibleWallets = profileWallets
          .where((w) =>
              w.balance.isFinite &&
              w.balance > 0 &&
              (allowedWalletIds == null || allowedWalletIds.contains(w.id)))
          .toList()
        ..sort((a, b) => b.balance.compareTo(a.balance));
      final balances = <String, double>{for (final w in eligibleWallets) w.id: w.balance};
      final records = <PocketSweepRecord>[];

      for (final alloc in allocations) {
        final linkedId = alloc.pocket.linkedWalletId;
        final WalletEntry? src;
        if (linkedId != null) {
          final linkedBal = balances[linkedId] ?? 0.0;
          src = linkedBal >= alloc.amount ? eligibleWallets.where((w) => w.id == linkedId).firstOrNull : null;
        } else {
          src = eligibleWallets.where((w) => (balances[w.id] ?? 0.0) >= alloc.amount).firstOrNull;
        }
        if (src == null) continue;
        balances[src.id] = (balances[src.id] ?? 0.0) - alloc.amount;
        await transferPocketFunds(
          pocketId: alloc.pocket.id,
          walletId: src.id,
          amount: alloc.amount,
          isDepositToPocket: true,
          notes: 'Sweep Sisa Kuota Harian',
          source: pocketAutoSweepSource,
          transactionDate: nowUtc,
        );
        records.add(PocketSweepRecord(
          pocketName: alloc.pocket.name,
          amount: alloc.amount,
          reminderEnabled: alloc.pocket.reminderEnabled,
        ));
      }
      if (records.isEmpty) {
        return const PocketSweepExecutionResult(PocketSweepStatus.skippedInsufficientFunds);
      }
      return PocketSweepExecutionResult(PocketSweepStatus.executed, records);
    });
  }
}
