part of 'app_database.dart';

extension DatabaseQueries on AppDatabase {
  Expression<bool> profileFilter(GeneratedColumn<String> col, String? profileId) {
    if (profileId == null) return const Constant(true);
    return profileId == 'default_profile_1' ? (col.equals(profileId) | col.isNull()) : col.equals(profileId);
  }

  Stream<List<WalletEntry>> watchActiveWallets({String? profileId}) =>
      (select(wallets)..where((t) => t.isDeleted.equals(false) & profileFilter(t.profileId, profileId))).watch();

  Stream<List<CategoryEntry>> watchActiveCategories() =>
      (select(categories)..where((tbl) => tbl.isDeleted.equals(false))).watch();

  Stream<List<TransactionEntry>> watchRecentTransactions({String? profileId, int? limit = 30}) {
    final q = select(transactions)
      ..where((t) => t.isDeleted.equals(false) & profileFilter(t.profileId, profileId))
      ..orderBy([(t) => OrderingTerm.desc(t.transactionDate)]);
    if (limit != null) q.limit(limit);
    return q.watch();
  }

  Stream<List<SubscriptionEntry>> watchActiveSubscriptions({String? profileId}) {
    final q = select(subscriptions)
      ..where((t) => t.isDeleted.equals(false) & t.status.isNotValue('cancelled') & profileFilter(t.profileId, profileId));
    return (q..orderBy([(t) => OrderingTerm.asc(t.dueDay)])).watch();
  }

  Stream<List<PocketEntry>> watchActivePockets({String? profileId}) {
    final q = select(pockets)..where((t) => t.isDeleted.equals(false) & profileFilter(t.profileId, profileId));
    return (q..orderBy([(t) => OrderingTerm.asc(t.createdAt)])).watch();
  }

  Future<List<PocketEntry>> getActivePockets({String? profileId}) {
    final q = select(pockets)..where((t) => t.isDeleted.equals(false) & profileFilter(t.profileId, profileId));
    return (q..orderBy([(t) => OrderingTerm.asc(t.createdAt)])).get();
  }

  Future<void> createPocket(PocketsCompanion pocket) => into(pockets).insert(pocket);

  Future<void> updatePocket(PocketsCompanion pocket) {
    final now = DateTime.now().toUtc();
    final stamped = pocket.copyWith(
      updatedAt: pocket.updatedAt.present ? pocket.updatedAt : Value(now),
      isSynced: const Value(false),
    );
    return (update(pockets)..where((t) => t.id.equals(pocket.id.value) & t.isDeleted.equals(false))).write(stamped);
  }

  Stream<List<ProfileEntry>> watchProfiles() => (select(profiles)
        ..where((tbl) => tbl.isDeleted.equals(false))
        ..orderBy([(t) => OrderingTerm.asc(t.createdAt)]))
      .watch();

  Future<List<ProfileEntry>> getProfiles() => (select(profiles)
        ..where((tbl) => tbl.isDeleted.equals(false))
        ..orderBy([(t) => OrderingTerm.asc(t.createdAt)]))
      .get();

  Future<ProfileEntry?> getActiveProfile() => (select(profiles)
        ..where((tbl) => tbl.isDeleted.equals(false) & tbl.isActive.equals(true))
        ..limit(1))
      .getSingleOrNull();

  Future<void> createProfile(ProfilesCompanion profile) => into(profiles).insert(profile);

  Future<void> updateProfile(ProfilesCompanion profile) {
    final now = DateTime.now().toUtc();
    final stamped = profile.copyWith(
      updatedAt: profile.updatedAt.present ? profile.updatedAt : Value(now),
      isSynced: const Value(false),
    );
    return (update(profiles)..where((t) => t.id.equals(profile.id.value) & t.isDeleted.equals(false))).write(stamped);
  }

  Stream<List<NotificationRuleEntry>> watchNotificationRules({String? profileId}) {
    final q = select(notificationRules)..where((t) => t.isDeleted.equals(false) & profileFilter(t.profileId, profileId));
    return (q..orderBy([(t) => OrderingTerm.desc(t.createdAt)])).watch();
  }

  Future<NotificationRuleEntry?> getNotificationRuleForPackage(String packageName, {String? profileId}) async {
    final aliases = expandPackageAliases(packageName).map((e) => e.toLowerCase()).toSet();
    if (aliases.isEmpty) return null;
    final activeWallets = await (select(wallets)..where((w) => w.isDeleted.equals(false))).get();
    final walletProfiles = {for (final w in activeWallets) w.id: w.profileId};

    final rules = await (select(notificationRules)
          ..where((tbl) => tbl.isEnabled.equals(true) & tbl.isDeleted.equals(false))
          ..orderBy([(t) => OrderingTerm.desc(t.updatedAt)]))
        .get();

    final matching = rules
        .where((r) =>
            aliases.contains(r.packageName.toLowerCase()) &&
            walletProfiles.containsKey(r.walletId) &&
            r.profileId == walletProfiles[r.walletId])
        .toList();
    if (matching.isEmpty) return null;
    if (profileId != null) {
      return matching.where((r) => r.profileId == profileId).firstOrNull;
    }
    return matching.first;
  }

  Future<List<NotificationRuleEntry>> getNotificationRulesForWallet(String walletId) =>
      (select(notificationRules)..where((tbl) => tbl.walletId.equals(walletId) & tbl.isDeleted.equals(false))).get();

  /// Returns active notification packages from explicit enabled rules, plus preset aliases
  /// only for owned wallets that have never had an explicit rule configured or unbound.
  Future<List<String>> getActiveNotificationPackages() async {
    final activeWallets = await (select(wallets)..where((w) => w.isDeleted.equals(false))).get();
    final activeWalletIds = activeWallets.map((w) => w.id).toSet();
    final allRules = await select(notificationRules).get();

    final expanded = <String>{};
    final configuredWalletIds = <String>{};
    for (final r in allRules) {
      if (!activeWalletIds.contains(r.walletId)) continue;
      configuredWalletIds.add(r.walletId);
      if (r.isEnabled && !r.isDeleted) {
        expanded.addAll(expandPackageAliases(r.packageName));
      }
    }

    for (final w in activeWallets) {
      if (configuredWalletIds.contains(w.id)) continue;
      final lowName = w.name.toLowerCase();
      for (final p in kPopularBankAppPresets) {
        if (lowName.contains(p.shortName.toLowerCase()) || p.keywords.any((kw) => lowName.contains(kw.toLowerCase()))) {
          expanded.addAll(expandPackageAliases(p.packageName));
        }
      }
    }
    return expanded.toList();
  }

  Future<void> deleteNotificationRulesForWallet(String walletId) {
    final now = DateTime.now().toUtc();
    return (update(notificationRules)..where((t) => t.walletId.equals(walletId) & t.isDeleted.equals(false))).write(
      NotificationRulesCompanion(
        isDeleted: const Value(true),
        isEnabled: const Value(false),
        updatedAt: Value(now),
        isSynced: const Value(false),
      ),
    );
  }

  Future<void> unbindPackage(String packageName, {String? profileId}) async {
    final now = DateTime.now().toUtc();
    final aliases = expandPackageAliases(packageName).map((e) => e.toLowerCase()).toSet();
    if (aliases.isEmpty) return;
    final rows = await (select(notificationRules)
          ..where((t) => t.isDeleted.equals(false) & (profileId != null ? profileFilter(t.profileId, profileId) : const Constant(true))))
        .get();
    final ids = [for (final r in rows) if (aliases.contains(r.packageName.toLowerCase())) r.id];
    if (ids.isEmpty) return;
    await (update(notificationRules)..where((t) => t.id.isIn(ids))).write(
      NotificationRulesCompanion(
        isDeleted: const Value(true),
        isEnabled: const Value(false),
        updatedAt: Value(now),
        isSynced: const Value(false),
      ),
    );
  }
}
