part of '../app_database.dart';

extension ReceivableMutations on AppDatabase {
  static const _recUuid = Uuid();

  SimpleSelectStatement<$ReceivablesTable, ReceivableEntry> _activeReceivablesQuery(String? profileId) =>
      select(receivables)
        ..where((r) => r.isDeleted.equals(false) & profileFilter(r.profileId, profileId))
        ..orderBy([(r) => OrderingTerm.asc(r.isSettled), (r) => OrderingTerm.desc(r.createdAt)]);

  Stream<List<ReceivableEntry>> watchActiveReceivables({String? profileId}) => _activeReceivablesQuery(profileId).watch();

  Future<List<ReceivableEntry>> getActiveReceivables({String? profileId}) => _activeReceivablesQuery(profileId).get();

  /// Inserts an expense transaction, debits the full amount from the source wallet,
  /// and creates child [Receivables] rows atomically inside a single SQLite transaction.
  Future<String> logSplitExpenseWithReceivables({
    required TransactionsCompanion tx,
    required List<SplitShareDraft> shares,
  }) {
    if (tx.type.value != 'expense') {
      throw ArgumentError('Split bill hanya berlaku untuk transaksi pengeluaran.');
    }
    final validated = SplitBillService.validateShares(totalAmount: tx.amount.value, shares: shares);
    return transaction(() async {
      final walletId = tx.walletId.value;
      final amount = tx.amount.value;
      final wallet = await _requireActiveWallet(walletId, 'Rekening tidak ditemukan atau sudah dihapus.');
      if (tx.profileId.present && tx.profileId.value != null && tx.profileId.value != wallet.profileId) {
        throw StateError('Profil transaksi split bill tidak cocok dengan rekening.');
      }
      await _requireActiveCategory(tx.categoryId.value);
      final effProfileId = wallet.profileId;
      final txId = tx.id.present ? tx.id.value : _recUuid.v4();
      final now = DateTime.now().toUtc();
      await _applyWalletBalanceEffect(
        walletId: walletId,
        type: 'expense',
        amount: amount,
        sign: 1,
        now: now,
        requireActiveWallets: true,
      );
      await into(transactions).insert(tx.copyWith(id: Value(txId), profileId: Value(effProfileId)));
      final note = tx.notes.present && (tx.notes.value?.trim().isNotEmpty ?? false)
          ? tx.notes.value!.trim()
          : null;
      for (final share in validated) {
        await into(receivables).insert(ReceivablesCompanion(
          id: Value(_recUuid.v4()), profileId: Value(effProfileId), transactionId: Value(txId),
          debtorName: Value(share.debtorName), amount: Value(share.amount), isSettled: const Value(false),
          note: Value(note), createdAt: Value(now), updatedAt: Value(now), isSynced: const Value(false), isDeleted: const Value(false),
        ));
      }
      return txId;
    });
  }

  /// Credits [targetWalletId] with the owed amount, marks the receivable settled,
  /// and inserts a linked reimbursement transaction isolated from income metrics.
  /// Idempotent when called concurrently or on an already-settled/deleted entry.
  Future<void> settleReceivableMutation({
    required String receivableId,
    required String targetWalletId,
  }) {
    return transaction(() async {
      final rec = await (select(receivables)..where((r) => r.id.equals(receivableId))).getSingleOrNull();
      if (rec == null || rec.isDeleted || rec.isSettled) return;
      if (!rec.amount.isFinite || rec.amount <= 0) {
        throw StateError('Nominal piutang tidak valid.');
      }
      final wallet = await _requireActiveWallet(targetWalletId, 'Rekening tujuan pelunasan tidak ditemukan.');
      if (rec.profileId != null && wallet.profileId != rec.profileId) {
        throw StateError('Rekening pelunasan harus berada di profil yang sama.');
      }
      final parentTx = await (select(transactions)..where((t) => t.id.equals(rec.transactionId))).getSingleOrNull();
      final parentCat = parentTx == null
          ? null
          : await (select(categories)..where((c) => c.id.equals(parentTx.categoryId) & c.isDeleted.equals(false))).getSingleOrNull();
      final categoryId = parentCat?.id ?? (await _requireActiveCategory(SplitBillService.defaultReimbursementCategoryId)).id;
      final settlementTxId = _recUuid.v4();
      final now = DateTime.now().toUtc();
      final updated = await (update(receivables)
            ..where((r) => r.id.equals(rec.id) & r.isSettled.equals(false) & r.isDeleted.equals(false)))
          .write(ReceivablesCompanion(
        isSettled: const Value(true),
        settledAt: Value(now),
        settlementTransactionId: Value(settlementTxId),
        updatedAt: Value(now),
        isSynced: const Value(false),
      ));
      if (updated != 1) return;

      final desc = (rec.note ?? '').trim();
      final label = desc.isNotEmpty ? 'Pelunasan • ${rec.debtorName} ($desc)' : 'Pelunasan • ${rec.debtorName}';
      await _applyWalletBalanceEffect(
        walletId: targetWalletId,
        type: 'income',
        amount: rec.amount,
        sign: 1,
        now: now,
        requireActiveWallets: true,
      );
      await into(transactions).insert(TransactionsCompanion(
        id: Value(settlementTxId), profileId: Value(rec.profileId ?? wallet.profileId), walletId: Value(targetWalletId),
        categoryId: Value(categoryId), amount: Value(rec.amount), type: const Value('income'), notes: Value(label),
        transactionDate: Value(now), source: const Value(SplitBillService.reimbursementSource),
        externalRef: Value('${SplitBillService.reimbursementRefPrefix}${rec.id}'),
        createdAt: Value(now), updatedAt: Value(now), isSynced: const Value(false), isDeleted: const Value(false),
      ));
    });
  }

  /// Soft-deletes a receivable (reversing its settlement transaction if already paid).
  Future<void> softDeleteReceivable(String receivableId) {
    return transaction(() async {
      final rec = await (select(receivables)..where((r) => r.id.equals(receivableId))).getSingleOrNull();
      if (rec == null || rec.isDeleted) return;
      final now = DateTime.now().toUtc();
      if (rec.isSettled && rec.settlementTransactionId != null) {
        await _softDeleteSettlementTx(rec.settlementTransactionId!, now);
      }
      await (update(receivables)..where((r) => r.id.equals(rec.id))).write(
        ReceivablesCompanion(isDeleted: const Value(true), updatedAt: Value(now), isSynced: const Value(false)),
      );
    });
  }

  Future<void> _softDeleteSettlementTx(String settlementTxId, DateTime now) async {
    final sTx = await (select(transactions)..where((t) => t.id.equals(settlementTxId))).getSingleOrNull();
    if (sTx == null || sTx.isDeleted) return;
    final isBarter = SplitBillService.isBarterSettlementTransaction(sTx);
    if (isBarter ? sTx.type != 'expense' : sTx.type != 'income') {
      throw StateError('Tipe transaksi pelunasan piutang tidak valid.');
    }
    await (update(transactions)..where((t) => t.id.equals(settlementTxId))).write(
      TransactionsCompanion(isDeleted: const Value(true), updatedAt: Value(now), isSynced: const Value(false)),
    );
    if (isBarter) return;
    await _applyWalletBalanceEffect(
      walletId: sTx.walletId,
      type: sTx.type,
      amount: sTx.amount,
      sign: -1,
      now: now,
      requireActiveWallets: false,
    );
  }

  Future<void> _reverseLinkedReceivablesForDeletedTx(TransactionEntry tx, DateTime now) async {
    final ref = tx.externalRef;
    final String? recId = ref == null
        ? null
        : ref.startsWith(SplitBillService.reimbursementRefPrefix)
            ? ref.substring(SplitBillService.reimbursementRefPrefix.length)
            : ref.startsWith(SplitBillService.barterRefPrefix)
                ? ref.substring(SplitBillService.barterRefPrefix.length)
                : null;
    if (recId != null) {
      await (update(receivables)
            ..where((r) => r.id.equals(recId) & r.settlementTransactionId.equals(tx.id) & r.isDeleted.equals(false)))
          .write(ReceivablesCompanion(
        isSettled: const Value(false), settledAt: const Value(null), settlementTransactionId: const Value(null),
        updatedAt: Value(now), isSynced: const Value(false),
      ));
      return;
    }
    final linked = await (select(receivables)
          ..where((r) => r.transactionId.equals(tx.id) & r.isDeleted.equals(false)))
        .get();
    for (final rec in linked) {
      if (rec.isSettled && rec.settlementTransactionId != null) {
        await _softDeleteSettlementTx(rec.settlementTransactionId!, now);
      }
      await (update(receivables)..where((r) => r.id.equals(rec.id))).write(
        ReceivablesCompanion(isDeleted: const Value(true), updatedAt: Value(now), isSynced: const Value(false)),
      );
    }
  }
}
