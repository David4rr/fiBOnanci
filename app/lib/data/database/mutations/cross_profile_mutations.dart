part of '../app_database.dart';

extension CrossProfileMutations on AppDatabase {
  static const List<String> _nonRestorableRefPrefixes = [
    'cross_profile_',
    SplitBillService.reimbursementRefPrefix,
    SplitBillService.barterRefPrefix,
    'pocket_',
    'sub_',
  ];

  Future<ProfileEntry> _requireActiveProfile(String? profileId, String missingMessage) async {
    if (profileId == null || profileId.isEmpty) throw StateError(missingMessage);
    final profile = await (select(profiles)
          ..where((p) => p.id.equals(profileId) & p.isDeleted.equals(false)))
        .getSingleOrNull();
    if (profile == null) throw StateError(missingMessage);
    return profile;
  }

  Future<void> logCrossProfileTransferMutation({
    required String sourceWalletId,
    required String destinationWalletId,
    required double amount,
    String? notes,
    DateTime? transactionDate,
    String source = 'manual',
  }) {
    return transaction(() async {
      _requireValidAmount(amount, 'Nominal transfer');
      if (sourceWalletId == destinationWalletId) {
        throw ArgumentError('Rekening asal dan tujuan harus berbeda.');
      }
      final sourceWallet = await _requireActiveWallet(sourceWalletId, 'Rekening asal tidak ditemukan.');
      final destWallet = await _requireActiveWallet(destinationWalletId, 'Rekening tujuan tidak ditemukan.');
      if (sourceWallet.profileId == destWallet.profileId) {
        throw ArgumentError('Transfer lintas profil memerlukan dua profil yang berbeda.');
      }
      final sourceProfile = await _requireActiveProfile(sourceWallet.profileId, 'Profil asal tidak ditemukan atau sudah dihapus.');
      final destProfile = await _requireActiveProfile(destWallet.profileId, 'Profil tujuan tidak ditemukan atau sudah dihapus.');
      await _requireActiveCategory(WalletBalanceHelper.canonicalTransferCategoryId);

      const uuid = Uuid();
      final now = DateTime.now().toUtc();
      final txDate = (transactionDate ?? now).toUtc();

      await (update(wallets)..where((t) => t.id.equals(sourceWallet.id))).write(
        WalletsCompanion(balance: Value(sourceWallet.balance - amount), updatedAt: Value(now), isSynced: const Value(false)),
      );
      await (update(wallets)..where((t) => t.id.equals(destWallet.id))).write(
        WalletsCompanion(balance: Value(destWallet.balance + amount), updatedAt: Value(now), isSynced: const Value(false)),
      );

      final transferRef = 'cross_profile_${uuid.v4()}';
      final cleanNote = (notes != null && notes.trim().isNotEmpty) ? ' • ${notes.trim()}' : '';
      await into(transactions).insert(
        TransactionsCompanion(
          id: Value(uuid.v4()),
          walletId: Value(sourceWallet.id),
          destinationWalletId: Value(destWallet.id),
          profileId: Value(sourceProfile.id),
          categoryId: const Value(WalletBalanceHelper.canonicalTransferCategoryId),
          amount: Value(amount),
          type: const Value('expense'),
          notes: Value('Transfer ke ${destProfile.username} (${destWallet.name})$cleanNote'),
          transactionDate: Value(txDate),
          source: Value(source),
          externalRef: Value(transferRef),
          createdAt: Value(now),
          updatedAt: Value(now),
          isSynced: const Value(false),
          isDeleted: const Value(false),
        ),
      );
      await into(transactions).insert(
        TransactionsCompanion(
          id: Value(uuid.v4()),
          walletId: Value(destWallet.id),
          destinationWalletId: Value(sourceWallet.id),
          profileId: Value(destProfile.id),
          categoryId: const Value(WalletBalanceHelper.canonicalTransferCategoryId),
          amount: Value(amount),
          type: const Value('income'),
          notes: Value('Transfer masuk dari ${sourceProfile.username} (${sourceWallet.name})$cleanNote'),
          transactionDate: Value(txDate),
          source: Value(source),
          externalRef: Value(transferRef),
          createdAt: Value(now),
          updatedAt: Value(now),
          isSynced: const Value(false),
          isDeleted: const Value(false),
        ),
      );
    });
  }

  Future<void> _reverseCrossProfileSibling(TransactionEntry tx, DateTime now) async {
    final ref = tx.externalRef;
    if (ref == null || !ref.startsWith('cross_profile_')) return;
    final siblings = await (select(transactions)
          ..where((t) => t.externalRef.equals(ref) & t.id.equals(tx.id).not() & t.isDeleted.equals(false)))
        .get();
    for (final pair in siblings) {
      if (pair.type != 'income' && pair.type != 'expense') {
        throw StateError('Tipe transaksi pasangan lintas profil tidak valid: ${pair.type}.');
      }
      await (update(transactions)..where((t) => t.id.equals(pair.id))).write(
        TransactionsCompanion(isDeleted: const Value(true), updatedAt: Value(now), isSynced: const Value(false)),
      );
      await _applyWalletBalanceEffect(
        walletId: pair.walletId,
        type: pair.type,
        amount: pair.amount,
        sign: -1,
        now: now,
        requireActiveWallets: false,
      );
    }
  }

  /// Restores a soft-deleted standalone transaction and re-applies its atomic balance mutation.
  Future<void> restoreTransactionWithBalanceMutation(String txId) {
    return transaction(() async {
      final tx = await (select(transactions)..where((t) => t.id.equals(txId))).getSingleOrNull();
      if (tx == null || !tx.isDeleted) return;
      final ref = tx.externalRef ?? '';
      if (_nonRestorableRefPrefixes.any(ref.startsWith)) {
        throw StateError('Transaksi terhubung tidak dapat dipulihkan secara terpisah.');
      }
      final linkedRecs = await (select(receivables)
            ..where((r) => r.transactionId.equals(tx.id))
            ..limit(1))
          .get();
      if (linkedRecs.isNotEmpty) {
        throw StateError('Transaksi split bill tidak dapat dipulihkan secara terpisah.');
      }
      final now = DateTime.now().toUtc();
      await _applyWalletBalanceEffect(
        walletId: tx.walletId,
        destinationWalletId: tx.destinationWalletId,
        type: tx.type,
        amount: tx.amount,
        sign: 1,
        now: now,
        requireActiveWallets: true,
      );
      await (update(transactions)..where((t) => t.id.equals(txId))).write(
        TransactionsCompanion(isDeleted: const Value(false), updatedAt: Value(now), isSynced: const Value(false)),
      );
    });
  }
}
