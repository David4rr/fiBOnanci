part of '../finance_repository.dart';

mixin DriftTransactionRepository on DriftRepoBase {
  Stream<List<TransactionEntry>> watchRecentTransactions({String? profileId, int? limit = 50}) =>
      db.watchRecentTransactions(profileId: profileId, limit: limit);

  Stream<List<TransactionEntry>> watchTransactionsSince({String? profileId, required DateTime startInclusive}) =>
      db.watchTransactionsSince(profileId: profileId, startInclusive: startInclusive);

  Future<List<TransactionEntry>> getTransactionsSince({String? profileId, required DateTime startInclusive}) =>
      db.getTransactionsSince(profileId: profileId, startInclusive: startInclusive);

  Future<List<TransactionEntry>> getTransactionsInRange({
    String? profileId,
    required DateTime startInclusive,
    required DateTime endExclusive,
    String? walletId,
  }) =>
      db.getTransactionsInRange(
        profileId: profileId,
        startInclusive: startInclusive,
        endExclusive: endExclusive,
        walletId: walletId,
      );

  Future<List<TransactionEntry>> getTransactionsForPocket({String? profileId, required String pocketId}) =>
      db.getTransactionsForPocket(profileId: profileId, pocketId: pocketId);

  Future<List<TransactionEntry>> getTransactionsForWallet({String? profileId, required String walletId, int? limit}) =>
      db.getTransactionsForWallet(profileId: profileId, walletId: walletId, limit: limit);

  Future<List<TransactionEntry>> getTransactionsPage({
    String? profileId,
    DateTime? beforeDate,
    String? walletId,
    int limit = 100,
  }) =>
      db.getTransactionsPage(profileId: profileId, beforeDate: beforeDate, walletId: walletId, limit: limit);

  Future<int> countActiveTransactions({String? profileId}) =>
      db.countActiveTransactions(profileId: profileId);

  Future<List<TransactionEntry>> getTransactions({String? profileId, int? limit = 50}) {
    final q = db.select(db.transactions)
      ..where((t) => t.isDeleted.equals(false) & db.profileFilter(t.profileId, profileId))
      ..orderBy([(t) => drift.OrderingTerm.desc(t.transactionDate)]);
    if (limit != null) q.limit(limit);
    return q.get();
  }

  Future<void> addTransaction({
    required String walletId,
    required String categoryId,
    required double amount,
    required String type,
    String? destinationWalletId,
    String? notes,
    DateTime? transactionDate,
    String source = 'manual',
    String? externalRef,
    String? profileId,
  }) async {
    final now = DateTime.now().toUtc();
    final wallet = await (db.select(db.wallets)..where((t) => t.id.equals(walletId))).getSingleOrNull();
    final effProfileId = profileId ?? wallet?.profileId ?? (await db.getActiveProfile())?.id ?? 'default_profile_1';
    return db.logTransactionWithBalanceMutation(
      tx: TransactionsCompanion(
        id: drift.Value(uuid.v4()),
        walletId: drift.Value(walletId),
        profileId: drift.Value(effProfileId),
        categoryId: drift.Value(categoryId),
        amount: drift.Value(amount),
        type: drift.Value(type),
        destinationWalletId: destinationWalletId != null ? drift.Value(destinationWalletId) : const drift.Value(null),
        notes: notes != null && notes.isNotEmpty ? drift.Value(notes) : const drift.Value(null),
        transactionDate: drift.Value((transactionDate ?? now).toUtc()),
        source: drift.Value(source),
        externalRef: externalRef != null ? drift.Value(externalRef) : const drift.Value(null),
        createdAt: drift.Value(now),
        updatedAt: drift.Value(now),
      ),
    );
  }
  Future<void> transferCrossProfileFunds({
    required String sourceWalletId,
    required String destinationWalletId,
    required double amount,
    String? notes,
    DateTime? transactionDate,
    String source = 'manual',
  }) => db.logCrossProfileTransferMutation(
    sourceWalletId: sourceWalletId,
    destinationWalletId: destinationWalletId,
    amount: amount,
    notes: notes,
    transactionDate: transactionDate,
    source: source,
  );


  Future<void> updateTransaction({
    required String transactionId,
    required String newWalletId,
    required double newAmount,
    required String newType,
    required String newCategoryId,
    String? newDestinationWalletId,
    String? newNotes,
  }) {
    return db.updateTransactionWithWalletReassignment(
      txId: transactionId,
      newWalletId: newWalletId,
      newAmount: newAmount,
      newType: newType,
      newCategoryId: newCategoryId,
      newDestinationWalletId: newDestinationWalletId,
      newNotes: newNotes,
    );
  }

  Future<void> deleteTransaction(String transactionId) {
    return db.deleteTransactionWithBalanceReversal(transactionId);
  }
}
