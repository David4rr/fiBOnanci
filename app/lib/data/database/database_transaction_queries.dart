part of 'app_database.dart';

/// Indexed date-range, pocket, wallet, cursor-page, and count queries for transactions.
extension DatabaseTransactionQueries on AppDatabase {
  Stream<List<TransactionEntry>> watchTransactionsSince({
    String? profileId,
    required DateTime startInclusive,
  }) {
    final startUtc = startInclusive.toUtc();
    final q = select(transactions)
      ..where((t) =>
          t.isDeleted.equals(false) &
          profileFilter(t.profileId, profileId) &
          t.transactionDate.isBiggerOrEqualValue(startUtc))
      ..orderBy([(t) => OrderingTerm.desc(t.transactionDate)]);
    return q.watch();
  }

  Future<List<TransactionEntry>> getTransactionsSince({
    String? profileId,
    required DateTime startInclusive,
  }) {
    final startUtc = startInclusive.toUtc();
    final q = select(transactions)
      ..where((t) =>
          t.isDeleted.equals(false) &
          profileFilter(t.profileId, profileId) &
          t.transactionDate.isBiggerOrEqualValue(startUtc))
      ..orderBy([(t) => OrderingTerm.desc(t.transactionDate)]);
    return q.get();
  }

  Future<List<TransactionEntry>> getTransactionsInRange({
    String? profileId,
    required DateTime startInclusive,
    required DateTime endExclusive,
    String? walletId,
  }) async {
    final startUtc = startInclusive.toUtc();
    final endUtc = endExclusive.toUtc();
    if (!endUtc.isAfter(startUtc)) return const [];
    final q = select(transactions)
      ..where((t) {
        var expr = t.isDeleted.equals(false) &
            profileFilter(t.profileId, profileId) &
            t.transactionDate.isBiggerOrEqualValue(startUtc) &
            t.transactionDate.isSmallerThanValue(endUtc);
        if (walletId != null && walletId.isNotEmpty) {
          expr = expr & (t.walletId.equals(walletId) | t.destinationWalletId.equals(walletId));
        }
        return expr;
      })
      ..orderBy([(t) => OrderingTerm.desc(t.transactionDate)]);
    return q.get();
  }

  Future<List<TransactionEntry>> getTransactionsForPocket({
    String? profileId,
    required String pocketId,
  }) async {
    final id = pocketId.trim();
    if (id.isEmpty) return const [];
    final refs = <String>[
      '${PocketLedgerMatcher.depositPrefix}$id',
      '${PocketLedgerMatcher.withdrawPrefix}$id',
      '${PocketLedgerMatcher.closePrefix}$id',
      '${PocketLedgerMatcher.legacyDepositPrefix}$id',
      '${PocketLedgerMatcher.legacyPrefix}$id',
    ];
    final q = select(transactions)
      ..where((t) =>
          t.isDeleted.equals(false) &
          profileFilter(t.profileId, profileId) &
          t.externalRef.isIn(refs))
      ..orderBy([(t) => OrderingTerm.desc(t.transactionDate)]);
    return q.get();
  }

  Future<List<TransactionEntry>> getTransactionsForWallet({
    String? profileId,
    required String walletId,
    int? limit,
  }) async {
    if (walletId.trim().isEmpty) return const [];
    if (limit != null && limit <= 0) {
      throw ArgumentError.value(limit, 'limit', 'Limit must be positive.');
    }
    final q = select(transactions)
      ..where((t) =>
          t.isDeleted.equals(false) &
          profileFilter(t.profileId, profileId) &
          (t.walletId.equals(walletId) | t.destinationWalletId.equals(walletId)))
      ..orderBy([(t) => OrderingTerm.desc(t.transactionDate)]);
    if (limit != null) q.limit(limit);
    return q.get();
  }

  Future<List<TransactionEntry>> getTransactionsPage({
    String? profileId,
    DateTime? beforeDate,
    String? walletId,
    int limit = 100,
  }) async {
    if (limit <= 0) {
      throw ArgumentError.value(limit, 'limit', 'Limit must be positive.');
    }
    final q = select(transactions)
      ..where((t) {
        var expr = t.isDeleted.equals(false) & profileFilter(t.profileId, profileId);
        if (beforeDate != null) {
          expr = expr & t.transactionDate.isSmallerThanValue(beforeDate.toUtc());
        }
        if (walletId != null && walletId.isNotEmpty) {
          expr = expr & (t.walletId.equals(walletId) | t.destinationWalletId.equals(walletId));
        }
        return expr;
      })
      ..orderBy([(t) => OrderingTerm.desc(t.transactionDate)])
      ..limit(limit);
    return q.get();
  }

  Future<List<TransactionEntry>> getTransactionsByIds(Iterable<String> ids, {String? profileId}) async {
    final unique = ids.map((id) => id.trim()).where((id) => id.isNotEmpty).toSet().toList();
    if (unique.isEmpty) return const [];
    final results = <TransactionEntry>[];
    for (var i = 0; i < unique.length; i += 400) {
      final chunk = unique.sublist(i, i + 400 > unique.length ? unique.length : i + 400);
      final rows = await (select(transactions)
            ..where((t) => t.id.isIn(chunk) & t.isDeleted.equals(false) & profileFilter(t.profileId, profileId)))
          .get();
      results.addAll(rows);
    }
    return results;
  }

  Future<int> countActiveTransactions({String? profileId}) async {
    final countExp = transactions.id.count();
    final q = selectOnly(transactions)
      ..addColumns([countExp])
      ..where(transactions.isDeleted.equals(false) & profileFilter(transactions.profileId, profileId));
    final row = await q.getSingle();
    return row.read(countExp) ?? 0;
  }
}
