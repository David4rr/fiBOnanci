part of '../app_database.dart';

extension TransactionMutations on AppDatabase {
  Future<void> logTransactionWithBalanceMutation({
    required TransactionsCompanion tx,
  }) {
    return transaction(() async {
      final walletId = tx.walletId.value;
      final amount = tx.amount.value;
      final type = tx.type.value;
      _requireValidAmount(amount);
      _requireValidTxType(type);

      final wallet = await _requireActiveWallet(walletId, 'Rekening tidak ditemukan atau sudah dihapus.');
      if (tx.profileId.present && tx.profileId.value != null && tx.profileId.value != wallet.profileId) {
        throw StateError('Profil transaksi tidak cocok dengan rekening.');
      }
      await _requireActiveCategory(tx.categoryId.value);

      final now = DateTime.now().toUtc();
      final destId = type == 'transfer' && tx.destinationWalletId.present ? tx.destinationWalletId.value : null;
      await _applyWalletBalanceEffect(
        walletId: walletId,
        destinationWalletId: destId,
        type: type,
        amount: amount,
        sign: 1,
        now: now,
        requireActiveWallets: true,
      );
      final toInsert = tx.copyWith(
        profileId: Value(wallet.profileId),
        destinationWalletId: Value(destId),
      );
      await into(transactions).insert(toInsert);
    });
  }

  Future<void> _revertSubscriptionForDeletedTx(TransactionEntry tx, String subId, DateTime now) async {
    final sub = await (select(subscriptions)
          ..where((s) => s.id.equals(subId) & s.isDeleted.equals(false)))
        .getSingleOrNull();
    if (sub == null) return;
    final remaining = await (select(transactions)
          ..where((t) =>
              t.externalRef.equals('sub_$subId') &
              t.isDeleted.equals(false) &
              profileFilter(t.profileId, sub.profileId))
          ..orderBy([(t) => OrderingTerm.desc(t.transactionDate)]))
        .get();
    final newPaid = sub.paidCycles > 0 ? sub.paidCycles - 1 : 0;
    final latestRemaining = remaining.firstOrNull;
    final deletedWasLatest = latestRemaining == null || !latestRemaining.transactionDate.isAfter(tx.transactionDate);
    final nextDue = deletedWasLatest
        ? SubscriptionScheduleService.rewindNextDueDate(
            currentNextDueDate: sub.nextDueDate,
            dueDay: sub.dueDay,
            billingCycle: sub.billingCycle,
          )
        : sub.nextDueDate;
    await (update(subscriptions)..where((s) => s.id.equals(sub.id))).write(
      SubscriptionsCompanion(
        paidCycles: Value(newPaid),
        lastPaidDate: Value(latestRemaining?.transactionDate),
        nextDueDate: Value(nextDue),
        status: Value(sub.status == 'completed' ? 'active' : sub.status),
        updatedAt: Value(now),
        isSynced: const Value(false),
      ),
    );
  }

  Future<void> deleteTransactionWithBalanceReversal(String txId) {
    return transaction(() async {
      final tx = await (select(transactions)..where((t) => t.id.equals(txId))).getSingleOrNull();
      if (tx == null || tx.isDeleted) return;
      final now = DateTime.now().toUtc();
      await (update(transactions)..where((t) => t.id.equals(txId))).write(
        TransactionsCompanion(isDeleted: const Value(true), updatedAt: Value(now), isSynced: const Value(false)),
      );
      final isPocketRef = PocketLedgerMatcher.isPocketRef(tx.externalRef);
      if (!SplitBillService.isBarterSettlementTransaction(tx)) {
        await _applyWalletBalanceEffect(
          walletId: tx.walletId, destinationWalletId: tx.destinationWalletId,
          type: tx.type, amount: tx.amount, sign: -1, now: now,
          requireActiveWallets: false,
          allowUnlinkedTransfer: isPocketRef,
          isPocketWithdrawal: isPocketRef && PocketLedgerMatcher.isWithdrawal(tx),
        );
      }
      await _reverseCrossProfileSibling(tx, now);
      await _reverseLinkedReceivablesForDeletedTx(tx, now);
      await _adjustLinkedPocket(tx, now, isRevert: true);
      if (tx.externalRef != null && tx.externalRef!.startsWith('sub_')) {
        await _revertSubscriptionForDeletedTx(tx, tx.externalRef!.substring(4), now);
      }
    });
  }

  Future<void> updateTransactionWithWalletReassignment({
    required String txId,
    required String newWalletId,
    required double newAmount,
    required String newType,
    required String newCategoryId,
    String? newDestinationWalletId,
    String? newNotes,
    bool allowCrossProfileReassignment = false,
  }) {
    return transaction(() async {
      final oldTx = await (select(transactions)..where((t) => t.id.equals(txId))).getSingleOrNull();
      if (oldTx == null || oldTx.isDeleted) {
        throw StateError('Transaksi tidak ditemukan atau sudah dihapus.');
      }
      _requireValidAmount(newAmount);
      _requireValidTxType(newType);

      final normalizedDest = newType == 'transfer' ? newDestinationWalletId : null;
      final ref = oldTx.externalRef ?? '';
      final isBarter = SplitBillService.isBarterSettlementTransaction(oldTx);
      final isLockedLink = ref.startsWith('cross_profile_') ||
          ref.startsWith(SplitBillService.reimbursementRefPrefix) ||
          isBarter ||
          PocketLedgerMatcher.isCloseRefund(ref);
      final financialsChanged = newWalletId != oldTx.walletId ||
          newType != oldTx.type ||
          (newAmount - oldTx.amount).abs() >= 1e-9 ||
          normalizedDest != oldTx.destinationWalletId;
      if (isLockedLink && financialsChanged) {
        throw StateError('Nominal, tipe, atau rekening transaksi terhubung tidak dapat diubah.');
      }

      await _requireActiveCategory(newCategoryId);
      final targetWallet = await _requireActiveWallet(newWalletId, 'Rekening tidak ditemukan atau sudah dihapus.');
      if (!allowCrossProfileReassignment && oldTx.profileId != null && targetWallet.profileId != oldTx.profileId) {
        throw StateError('Transaksi tidak dapat dipindahkan ke profil berbeda.');
      }

      final childRecs = await (select(receivables)
            ..where((r) => r.transactionId.equals(txId) & r.isDeleted.equals(false)))
          .get();
      if (childRecs.isNotEmpty) {
        if (oldTx.profileId != null && targetWallet.profileId != oldTx.profileId) {
          throw StateError('Transaksi split bill tidak dapat dipindahkan ke profil berbeda.');
        }
        if (newType != 'expense') {
          throw StateError('Tipe transaksi split bill harus tetap pengeluaran.');
        }
        final recMinor = childRecs.fold<int>(0, (acc, r) => acc + (r.amount * 100).round());
        if ((newAmount * 100).round() < recMinor) {
          throw ArgumentError('Nominal transaksi lebih kecil dari total piutang split bill.');
        }
      }

      final now = DateTime.now().toUtc();
      final isPocketRef = PocketLedgerMatcher.isPocketRef(ref);
      final isPocketOut = isPocketRef && PocketLedgerMatcher.isWithdrawal(oldTx);
      if (!isBarter) {
        await _applyWalletBalanceEffect(
          walletId: oldTx.walletId, destinationWalletId: oldTx.destinationWalletId,
          type: oldTx.type, amount: oldTx.amount, sign: -1, now: now,
          requireActiveWallets: false, allowUnlinkedTransfer: isPocketRef, isPocketWithdrawal: isPocketOut,
        );
        await _adjustLinkedPocket(oldTx, now, isRevert: true);
      }
      final updatedTx = oldTx.copyWith(
        walletId: newWalletId, amount: newAmount, type: newType,
        destinationWalletId: Value(normalizedDest), notes: Value(newNotes),
      );
      if (!isBarter) {
        await _applyWalletBalanceEffect(
          walletId: newWalletId, destinationWalletId: normalizedDest,
          type: newType, amount: newAmount, sign: 1, now: now,
          requireActiveWallets: true,
          allowUnlinkedTransfer: isPocketRef && newType == 'transfer' && normalizedDest == null,
          isPocketWithdrawal: isPocketRef && PocketLedgerMatcher.isWithdrawal(updatedTx),
        );
        await _adjustLinkedPocket(updatedTx, now, isRevert: false, overrideAmount: newAmount);
      }
      await (update(transactions)..where((t) => t.id.equals(txId))).write(
        TransactionsCompanion(
          profileId: Value(targetWallet.profileId),
          walletId: Value(newWalletId),
          categoryId: Value(newCategoryId),
          amount: Value(newAmount),
          type: Value(newType),
          destinationWalletId: Value(normalizedDest),
          notes: Value(newNotes),
          updatedAt: Value(now),
          isSynced: const Value(false),
        ),
      );
    });
  }
}
