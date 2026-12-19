part of '../finance_repository.dart';

mixin DriftReceivableRepository on DriftRepoBase {
  Stream<List<ReceivableEntry>> watchReceivables({String? profileId}) =>
      db.watchActiveReceivables(profileId: profileId);

  Future<List<ReceivableEntry>> getReceivables({String? profileId}) =>
      db.getActiveReceivables(profileId: profileId);

  Future<List<TransactionEntry>> getTransactionsByIds(Iterable<String> ids, {String? profileId}) =>
      db.getTransactionsByIds(ids, profileId: profileId);

  Future<String> addSplitTransaction({
    required String walletId,
    required String categoryId,
    required double amount,
    required List<SplitShareDraft> shares,
    String? notes,
    DateTime? transactionDate,
    String? profileId,
  }) async {
    final now = DateTime.now().toUtc();
    final wallet = await (db.select(db.wallets)..where((w) => w.id.equals(walletId))).getSingleOrNull();
    final effProfileId = profileId ?? wallet?.profileId ?? (await db.getActiveProfile())?.id ?? 'default_profile_1';
    return db.logSplitExpenseWithReceivables(
      tx: TransactionsCompanion(
        id: drift.Value(uuid.v4()),
        walletId: drift.Value(walletId),
        profileId: drift.Value(effProfileId),
        categoryId: drift.Value(categoryId),
        amount: drift.Value(amount),
        type: const drift.Value('expense'),
        notes: notes != null && notes.trim().isNotEmpty ? drift.Value(notes.trim()) : const drift.Value(null),
        transactionDate: drift.Value((transactionDate ?? now).toUtc()),
        source: const drift.Value('manual'),
        createdAt: drift.Value(now),
        updatedAt: drift.Value(now),
      ),
      shares: shares,
    );
  }

  Future<void> settleReceivable({
    required String receivableId,
    required String targetWalletId,
  }) =>
      db.settleReceivableMutation(receivableId: receivableId, targetWalletId: targetWalletId);

  Future<void> settleReceivableBarter({
    required String receivableId,
    String? categoryId,
    String? note,
  }) =>
      db.settleReceivableBarterMutation(
        receivableId: receivableId,
        categoryId: categoryId,
        note: note,
      );

  Future<void> deleteReceivable(String receivableId) => db.softDeleteReceivable(receivableId);

  Future<void> syncTransactionReceivables({
    required String transactionId,
    required double totalAmount,
    required List<SplitShareDraft> shares,
    String? note,
  }) =>
      db.syncTransactionReceivables(
        transactionId: transactionId,
        totalAmount: totalAmount,
        shares: shares,
        note: note,
      );
}
