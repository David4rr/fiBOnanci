part of 'app_database.dart';

extension DatabaseBackupExport on AppDatabase {
  /// Reads a consistent cross-profile snapshot of all active records with zero row truncation.
  Future<Map<String, dynamic>> exportFullJsonBackup({ProfileEntry? activeProfile}) {
    return transaction(() async {
      final allProfiles = await (select(profiles)..where((t) => t.isDeleted.equals(false))).get();
      final activeIds = {for (final p in allProfiles) p.id};
      bool belongsToActive(String? pid) => activeIds.isEmpty || pid == null || activeIds.contains(pid);

      final allCategories = await (select(categories)..where((t) => t.isDeleted.equals(false))).get();
      final allWallets = (await (select(wallets)..where((t) => t.isDeleted.equals(false))).get())
          .where((w) => belongsToActive(w.profileId))
          .toList();
      final allPockets = (await (select(pockets)..where((t) => t.isDeleted.equals(false))).get())
          .where((p) => belongsToActive(p.profileId))
          .toList();
      final allSubscriptions = (await (select(subscriptions)..where((t) => t.isDeleted.equals(false))).get())
          .where((s) => belongsToActive(s.profileId))
          .toList();
      final allTransactions = (await (select(transactions)..where((t) => t.isDeleted.equals(false))).get())
          .where((tx) => belongsToActive(tx.profileId))
          .toList();
      final allReceivables = (await (select(receivables)..where((t) => t.isDeleted.equals(false))).get())
          .where((r) => belongsToActive(r.profileId))
          .toList();

      final header = activeProfile ??
          allProfiles.where((p) => p.isActive).firstOrNull ??
          allProfiles.firstOrNull;

      return <String, dynamic>{
        'exportedAt': DateTime.now().toUtc().toIso8601String(),
        if (header != null)
          'profile': {'id': header.id, 'username': header.username, 'currency': header.currency},
        'profilesCount': allProfiles.length,
        'walletsCount': allWallets.length,
        'pocketsCount': allPockets.length,
        'subscriptionsCount': allSubscriptions.length,
        'transactionsCount': allTransactions.length,
        'receivablesCount': allReceivables.length,
        'profiles': allProfiles.map((e) => e.toJson()).toList(),
        'categories': allCategories.map((e) => e.toJson()).toList(),
        'wallets': allWallets.map((e) => e.toJson()).toList(),
        'pockets': allPockets.map((e) => e.toJson()).toList(),
        'subscriptions': allSubscriptions.map((e) => e.toJson()).toList(),
        'transactions': allTransactions.map((e) => e.toJson()).toList(),
        'receivables': allReceivables.map((e) => e.toJson()).toList(),
      };
    });
  }
}
