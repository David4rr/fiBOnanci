part of '../app_database.dart';

extension ReceivableSyncMutations on AppDatabase {
  static const _syncRecUuid = Uuid();

  /// Replaces unsettled split-bill receivables for an existing expense transaction
  /// (e.g. converting a notification-logged expense into a split bill).
  /// Already-settled receivables are preserved intact so wallet balances never drift.
  Future<void> syncTransactionReceivables({
    required String transactionId,
    required double totalAmount,
    required List<SplitShareDraft> shares,
    String? note,
  }) {
    if (!totalAmount.isFinite || totalAmount <= 0) {
      throw ArgumentError('Nominal transaksi tidak valid.');
    }
    return transaction(() async {
      final parentTx = await (select(transactions)..where((t) => t.id.equals(transactionId))).getSingleOrNull();
      if (parentTx == null || parentTx.isDeleted) {
        throw StateError('Transaksi tidak ditemukan atau sudah dihapus.');
      }
      if (parentTx.type != 'expense' || SplitBillService.isReimbursementTransaction(parentTx) || SplitBillService.isBarterSettlementTransaction(parentTx) || PocketLedgerMatcher.isPocketRef(parentTx.externalRef)) {
        throw ArgumentError('Split bill hanya berlaku untuk transaksi pengeluaran biasa.');
      }
      final existing = await (select(receivables)
            ..where((r) => r.transactionId.equals(transactionId) & r.isDeleted.equals(false)))
          .get();
      final settled = existing.where((r) => r.isSettled).toList();
      final unsettled = existing.where((r) => !r.isSettled).toList();
      final settledSum = settled.fold<double>(0.0, (s, r) => s + (r.amount.isFinite ? r.amount : 0.0));
      if (settledSum > totalAmount + 0.01) {
        throw ArgumentError('Nominal lebih kecil dari porsi yang sudah dilunasi.');
      }
      final remaining = totalAmount - settledSum;
      final validated = shares.isEmpty
          ? const <SplitShareDraft>[]
          : SplitBillService.validateShares(totalAmount: remaining, shares: shares);
      final now = DateTime.now().toUtc();
      for (final old in unsettled) {
        await (update(receivables)..where((r) => r.id.equals(old.id))).write(
          ReceivablesCompanion(isDeleted: const Value(true), updatedAt: Value(now), isSynced: const Value(false)),
        );
      }
      final cleanNote = (note != null && note.trim().isNotEmpty) ? note.trim() : null;
      for (final share in validated) {
        await into(receivables).insert(ReceivablesCompanion(
          id: Value(_syncRecUuid.v4()),
          profileId: Value(parentTx.profileId),
          transactionId: Value(transactionId),
          debtorName: Value(share.debtorName),
          amount: Value(share.amount),
          isSettled: const Value(false),
          note: Value(cleanNote),
          createdAt: Value(now),
          updatedAt: Value(now),
          isSynced: const Value(false),
          isDeleted: const Value(false),
        ));
      }
    });
  }

  /// Settles a receivable by barter/offset (e.g. friend paid for your meal instead
  /// of transferring money back). Wallet balance is untouched; an expense record is
  /// inserted so personal spending remains accurate without inflating income.
  Future<void> settleReceivableBarterMutation({
    required String receivableId,
    String? categoryId,
    String? note,
  }) {
    return transaction(() async {
      final rec = await (select(receivables)..where((r) => r.id.equals(receivableId))).getSingleOrNull();
      if (rec == null || rec.isDeleted || rec.isSettled) return;
      if (!rec.amount.isFinite || rec.amount <= 0) {
        throw StateError('Nominal piutang tidak valid.');
      }
      final parentTx = await (select(transactions)..where((t) => t.id.equals(rec.transactionId))).getSingleOrNull();
      if (parentTx == null) {
        throw StateError('Transaksi asal split bill tidak ditemukan.');
      }
      final String resolvedCatId;
      if (categoryId != null && categoryId.trim().isNotEmpty) {
        resolvedCatId = (await _requireActiveCategory(categoryId.trim())).id;
      } else {
        final parentCat = await (select(categories)..where((c) => c.id.equals(parentTx.categoryId) & c.isDeleted.equals(false))).getSingleOrNull();
        resolvedCatId = parentCat?.id ?? (await _requireActiveCategory(SplitBillService.defaultReimbursementCategoryId)).id;
      }
      final offsetTxId = _syncRecUuid.v4();
      final now = DateTime.now().toUtc();
      final updated = await (update(receivables)
            ..where((r) => r.id.equals(rec.id) & r.isSettled.equals(false) & r.isDeleted.equals(false)))
          .write(ReceivablesCompanion(
        isSettled: const Value(true),
        settledAt: Value(now),
        settlementTransactionId: Value(offsetTxId),
        updatedAt: Value(now),
        isSynced: const Value(false),
      ));
      if (updated != 1) return;

      final desc = (note != null && note.trim().isNotEmpty) ? note.trim() : (rec.note ?? '').trim();
      final label = desc.isNotEmpty ? 'Impas • ${rec.debtorName} ($desc)' : 'Impas • ${rec.debtorName}';
      await into(transactions).insert(TransactionsCompanion(
        id: Value(offsetTxId),
        profileId: Value(rec.profileId ?? parentTx.profileId),
        walletId: Value(parentTx.walletId),
        categoryId: Value(resolvedCatId),
        amount: Value(rec.amount),
        type: const Value('expense'),
        notes: Value(label),
        transactionDate: Value(now),
        source: const Value(SplitBillService.barterSource),
        externalRef: Value('${SplitBillService.barterRefPrefix}${rec.id}'),
        createdAt: Value(now),
        updatedAt: Value(now),
        isSynced: const Value(false),
        isDeleted: const Value(false),
      ));
    });
  }
}
