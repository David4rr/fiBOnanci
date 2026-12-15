part of '../app_database.dart';

extension WalletAndPocketMutations on AppDatabase {
  Future<void> transferPocketFunds({
    required String pocketId,
    required String walletId,
    required double amount,
    required bool isDepositToPocket,
    String? notes,
    String source = 'manual',
    DateTime? transactionDate,
  }) {
    return transaction(() async {
      _requireValidAmount(amount, 'Nominal transfer');
      final now = DateTime.now().toUtc();
      final txDate = (transactionDate ?? now).toUtc();
      final pocket = await (select(pockets)..where((t) => t.id.equals(pocketId) & t.isDeleted.equals(false))).getSingleOrNull();
      if (pocket == null) throw StateError('Kantong tidak ditemukan atau telah dihapus.');
      if (!pocket.currentAmount.isFinite || pocket.currentAmount < 0) {
        throw StateError('Saldo kantong tidak valid.');
      }
      final wallet = await _requireActiveWallet(walletId, 'Rekening tidak ditemukan atau telah dihapus.');
      if (!wallet.balance.isFinite) throw StateError('Saldo rekening tidak valid.');
      if (pocket.profileId == null || wallet.profileId == null || pocket.profileId != wallet.profileId) {
        throw StateError('Kantong dan rekening harus berada di profil yang sama.');
      }
      await _requireActiveCategory(WalletBalanceHelper.canonicalTransferCategoryId);

      final nextWalletBal = isDepositToPocket ? wallet.balance - amount : wallet.balance + amount;
      final nextPocketBal = isDepositToPocket ? pocket.currentAmount + amount : pocket.currentAmount - amount;
      if (isDepositToPocket && wallet.balance < amount) {
        throw StateError('Saldo rekening tidak mencukupi untuk setoran.');
      }
      if (!isDepositToPocket && pocket.currentAmount < amount) {
        throw StateError('Saldo kantong tidak mencukupi untuk penarikan.');
      }
      await (update(wallets)..where((t) => t.id.equals(walletId))).write(
        WalletsCompanion(balance: Value(nextWalletBal), updatedAt: Value(now), isSynced: const Value(false)),
      );
      await (update(pockets)..where((t) => t.id.equals(pocketId))).write(
        PocketsCompanion(
          currentAmount: Value(nextPocketBal),
          linkedWalletId: pocket.linkedWalletId == null ? Value(walletId) : const Value.absent(),
          updatedAt: Value(now),
          isSynced: const Value(false),
        ),
      );
      await into(transactions).insert(TransactionsCompanion(
        id: Value(const Uuid().v4()),
        profileId: Value(pocket.profileId),
        walletId: Value(walletId),
        categoryId: const Value(WalletBalanceHelper.canonicalTransferCategoryId),
        amount: Value(amount),
        type: const Value('transfer'),
        notes: Value(notes ?? (isDepositToPocket ? 'Setoran ke Kantong ${pocket.name}' : 'Penarikan dari Kantong ${pocket.name}')),
        externalRef: Value(isDepositToPocket ? PocketLedgerMatcher.depositRef(pocket.id) : PocketLedgerMatcher.withdrawRef(pocket.id)),
        source: Value(source),
        transactionDate: Value(txDate),
        createdAt: Value(now),
        updatedAt: Value(now),
        isSynced: const Value(false),
      ));
    });
  }

  Future<void> markSubscriptionAsPaid(String subscriptionId, {double? actualAmount, DateTime? paymentDate, String? existingTransactionId}) {
    return transaction(() async {
      final sub = await (select(subscriptions)..where((t) => t.id.equals(subscriptionId))).getSingleOrNull();
      if (sub == null || sub.isDeleted || sub.status == 'completed') return;
      if (actualAmount != null) _requireValidAmount(actualAmount, 'Nominal pembayaran langganan');
      if (!sub.cost.isFinite || sub.cost <= 0) throw StateError('Nominal tagihan langganan tidak valid.');
      final effectiveCost = actualAmount ?? sub.cost;
      final now = (paymentDate ?? DateTime.now()).toUtc();
      final allTxs = await (select(transactions)..where((t) => t.walletId.equals(sub.walletId) & t.isDeleted.equals(false))).get();
      final matchedTx = existingTransactionId != null
          ? allTxs.where((t) =>
              t.id == existingTransactionId && t.type == 'expense' && t.profileId == sub.profileId &&
              (t.externalRef == null || !t.externalRef!.startsWith('sub_'))).firstOrNull
          : SubscriptionPaymentMatcher.findMatchingAutoTx(sub: sub, effectiveCost: effectiveCost, transactions: allTxs, now: now);
      if (existingTransactionId != null && matchedTx == null) {
        throw StateError('Transaksi pembanding tidak ditemukan atau sudah terhubung ke tagihan lain.');
      }
      final newPaidCycles = sub.paidCycles + 1;
      final isComplete = sub.isInstallment && sub.totalCycles != null && newPaidCycles >= sub.totalCycles!;
      final advancedDueDate = SubscriptionScheduleService.advanceNextDueDate(currentNextDueDate: sub.nextDueDate, dueDay: sub.dueDay, billingCycle: sub.billingCycle);
      await (update(subscriptions)..where((t) => t.id.equals(subscriptionId))).write(SubscriptionsCompanion(
        lastPaidDate: Value(now), nextDueDate: Value(advancedDueDate), paidCycles: Value(newPaidCycles),
        status: Value(isComplete ? 'completed' : sub.status), updatedAt: Value(now), isSynced: const Value(false),
      ));
      if (matchedTx != null) {
        await (update(transactions)..where((t) => t.id.equals(matchedTx.id))).write(
          TransactionsCompanion(externalRef: Value('sub_${sub.id}'), updatedAt: Value(now), isSynced: const Value(false)),
        );
        return;
      }
      final baseNote = sub.isInstallment && sub.totalCycles != null ? 'Pembayaran Cicilan ($newPaidCycles/${sub.totalCycles}): ${sub.title}' : 'Pembayaran Tagihan: ${sub.title}';
      final txNotes = (effectiveCost - sub.cost).abs() > 0.01 ? '$baseNote (Diskon/Penyesuaian dari ${sub.cost.toInt()})' : baseNote;
      await logTransactionWithBalanceMutation(tx: TransactionsCompanion(
        id: Value(const Uuid().v4()), profileId: Value(sub.profileId), walletId: Value(sub.walletId), categoryId: Value(sub.categoryId),
        amount: Value(effectiveCost), type: const Value('expense'), notes: Value(txNotes), externalRef: Value('sub_${sub.id}'),
        transactionDate: Value(now), source: const Value('subscription_recurring'), createdAt: Value(now), updatedAt: Value(now),
      ));
    });
  }

  Future<void> deleteSubscription(String subscriptionId) {
    return transaction(() async {
      final sub = await (select(subscriptions)..where((t) => t.id.equals(subscriptionId))).getSingleOrNull();
      if (sub == null || sub.isDeleted) return;
      final now = DateTime.now().toUtc();
      await (update(subscriptions)..where((t) => t.id.equals(subscriptionId))).write(
        SubscriptionsCompanion(isDeleted: const Value(true), status: const Value('cancelled'), updatedAt: Value(now), isSynced: const Value(false)),
      );
      final linkedTxs = await (select(transactions)
            ..where((t) => t.externalRef.equals('sub_${sub.id}') & t.isDeleted.equals(false) & profileFilter(t.profileId, sub.profileId)))
          .get();
      for (final tx in linkedTxs) {
        await deleteTransactionWithBalanceReversal(tx.id);
      }
    });
  }

  Future<void> updateWalletBalance(String walletId, double newBalance, {Value<String?> accountNumber = const Value.absent()}) async {
    if (!newBalance.isFinite) throw ArgumentError('Saldo rekening harus berupa angka valid.');
    final updated = await (update(wallets)..where((t) => t.id.equals(walletId) & t.isDeleted.equals(false))).write(
      WalletsCompanion(balance: Value(newBalance), accountNumber: accountNumber, updatedAt: Value(DateTime.now().toUtc()), isSynced: const Value(false)),
    );
    if (updated != 1) throw StateError('Rekening tidak ditemukan atau sudah dihapus.');
  }

  Future<void> deleteWallet(String walletId) {
    return transaction(() async {
      final now = DateTime.now().toUtc();
      await (update(wallets)..where((t) => t.id.equals(walletId))).write(
        WalletsCompanion(isDeleted: const Value(true), updatedAt: Value(now), isSynced: const Value(false)),
      );
      await (update(notificationRules)..where((t) => t.walletId.equals(walletId))).write(
        NotificationRulesCompanion(isEnabled: const Value(false), isDeleted: const Value(true), updatedAt: Value(now), isSynced: const Value(false)),
      );
    });
  }

  Future<void> deletePocket(String pocketId) {
    return transaction(() async {
      final now = DateTime.now().toUtc();
      final pocket = await (select(pockets)..where((t) => t.id.equals(pocketId) & t.isDeleted.equals(false))).getSingleOrNull();
      if (pocket == null) return;
      if (!pocket.currentAmount.isFinite || pocket.currentAmount < 0) {
        throw StateError('Saldo kantong tidak valid.');
      }

      if (pocket.currentAmount > 0) {
        final pid = pocket.profileId;
        if (pid == null || pid.isEmpty) {
          throw StateError('Kantong tidak memiliki profil pemilik yang valid untuk pengembalian saldo.');
        }
        final profileWallets = await (select(wallets)
              ..where((w) => w.isDeleted.equals(false) & w.profileId.equals(pid))
              ..orderBy([(w) => OrderingTerm.asc(w.createdAt)]))
            .get();
        final targetWallet = profileWallets.where((w) => w.id == pocket.linkedWalletId).firstOrNull ?? profileWallets.firstOrNull;
        if (targetWallet == null) {
          throw StateError('Tidak ada rekening aktif di profil ini untuk mengembalikan saldo kantong.');
        }
        if (!targetWallet.balance.isFinite) throw StateError('Saldo rekening tujuan tidak valid.');
        await _requireActiveCategory(WalletBalanceHelper.canonicalTransferCategoryId);
        await (update(wallets)..where((w) => w.id.equals(targetWallet.id))).write(
          WalletsCompanion(balance: Value(targetWallet.balance + pocket.currentAmount), updatedAt: Value(now), isSynced: const Value(false)),
        );
        await into(transactions).insert(TransactionsCompanion(
          id: Value(const Uuid().v4()),
          profileId: Value(pid),
          walletId: Value(targetWallet.id),
          categoryId: const Value(WalletBalanceHelper.canonicalTransferCategoryId),
          amount: Value(pocket.currentAmount),
          type: const Value('transfer'),
          notes: Value('Penarikan dari Kantong ${pocket.name} (Penutupan)'),
          externalRef: Value(PocketLedgerMatcher.closeRef(pocket.id)),
          transactionDate: Value(now),
          createdAt: Value(now),
          updatedAt: Value(now),
          isSynced: const Value(false),
        ));
      }

      await (update(pockets)..where((t) => t.id.equals(pocketId) & t.isDeleted.equals(false))).write(
        PocketsCompanion(currentAmount: const Value(0.0), isDeleted: const Value(true), updatedAt: Value(now), isSynced: const Value(false)),
      );
    });
  }
}
