part of '../app_database.dart';

extension ProfileAndRuleMutations on AppDatabase {
  Expression<bool> _scopedActive(GeneratedColumn<String> profileCol, GeneratedColumn<bool> deletedCol, String profileId, bool wipeAll) =>
      wipeAll ? deletedCol.equals(false) : (profileFilter(profileCol, profileId) & deletedCol.equals(false));

  Future<void> _reverseProfileCrossTransfers(String profileId, DateTime now) async {
    final xferTxs = await (select(transactions)
          ..where((t) =>
              profileFilter(t.profileId, profileId) &
              t.isDeleted.equals(false) &
              t.externalRef.like('cross_profile_%')))
        .get();
    final handled = <String>{};
    for (final tx in xferTxs) {
      final ref = tx.externalRef;
      if (ref == null || !handled.add(ref)) continue;
      await _reverseCrossProfileSibling(tx, now);
    }
  }

  Future<void> _softDeleteRule(String ruleId, DateTime now) {
    return (update(notificationRules)..where((t) => t.id.equals(ruleId))).write(
      NotificationRulesCompanion(
        isEnabled: const Value(false),
        isDeleted: const Value(true),
        updatedAt: Value(now),
        isSynced: const Value(false),
      ),
    );
  }

  Future<void> deleteProfile(String profileId) {
    return transaction(() async {
      final now = DateTime.now().toUtc();
      await (update(profiles)..where((t) => t.id.equals(profileId) & t.isDeleted.equals(false))).write(
        ProfilesCompanion(
          isDeleted: const Value(true),
          isActive: const Value(false),
          updatedAt: Value(now),
          isSynced: const Value(false),
        ),
      );
      final remaining = await (select(profiles)
            ..where((t) => t.isDeleted.equals(false))
            ..orderBy([(t) => OrderingTerm.asc(t.createdAt)]))
          .get();
      final wipeAll = remaining.isEmpty;
      if (!wipeAll) await _reverseProfileCrossTransfers(profileId, now);
      await (update(wallets)..where((t) => _scopedActive(t.profileId, t.isDeleted, profileId, wipeAll))).write(
        WalletsCompanion(balance: const Value(0.0), isDeleted: const Value(true), updatedAt: Value(now), isSynced: const Value(false)),
      );
      await (update(transactions)..where((t) => _scopedActive(t.profileId, t.isDeleted, profileId, wipeAll))).write(
        TransactionsCompanion(isDeleted: const Value(true), updatedAt: Value(now), isSynced: const Value(false)),
      );
      await (update(receivables)..where((t) => _scopedActive(t.profileId, t.isDeleted, profileId, wipeAll))).write(
        ReceivablesCompanion(isDeleted: const Value(true), updatedAt: Value(now), isSynced: const Value(false)),
      );
      await (update(subscriptions)..where((t) => _scopedActive(t.profileId, t.isDeleted, profileId, wipeAll))).write(
        SubscriptionsCompanion(isDeleted: const Value(true), updatedAt: Value(now), isSynced: const Value(false)),
      );
      await (update(pockets)..where((t) => _scopedActive(t.profileId, t.isDeleted, profileId, wipeAll))).write(
        PocketsCompanion(currentAmount: const Value(0.0), isDeleted: const Value(true), updatedAt: Value(now), isSynced: const Value(false)),
      );
      await (update(notificationRules)..where((t) => _scopedActive(t.profileId, t.isDeleted, profileId, wipeAll))).write(
        NotificationRulesCompanion(isEnabled: const Value(false), isDeleted: const Value(true), updatedAt: Value(now), isSynced: const Value(false)),
      );
      if (remaining.isNotEmpty) {
        if (!remaining.any((p) => p.isActive)) {
          await (update(profiles)..where((t) => t.id.equals(remaining.first.id))).write(
            ProfilesCompanion(isActive: const Value(true), updatedAt: Value(now), isSynced: const Value(false)),
          );
        }
      } else {
        await _seedDefaultProfile();
      }
    });
  }

  Future<void> setActiveProfile(String profileId) {
    return transaction(() async {
      await _requireActiveProfile(profileId, 'Profil tidak ditemukan atau sudah dihapus.');
      final now = DateTime.now().toUtc();
      await (update(profiles)..where((t) => t.isDeleted.equals(false))).write(
        ProfilesCompanion(isActive: const Value(false), updatedAt: Value(now), isSynced: const Value(false)),
      );
      await (update(profiles)..where((t) => t.id.equals(profileId) & t.isDeleted.equals(false))).write(
        ProfilesCompanion(isActive: const Value(true), updatedAt: Value(now), isSynced: const Value(false)),
      );
    });
  }

  Future<void> upsertNotificationRule({
    required String walletId,
    required String packageName,
    bool isEnabled = true,
    String? profileId,
  }) {
    return transaction(() async {
      final normalizedPkg = packageName.trim().toLowerCase();
      if (normalizedPkg.isEmpty) throw ArgumentError('Nama paket tidak boleh kosong.');
      final wallet = await _requireActiveWallet(walletId, 'Rekening tidak ditemukan atau sudah dihapus.');
      if (profileId != null && wallet.profileId != profileId) {
        throw StateError('Rekening tidak cocok dengan profil aturan notifikasi.');
      }
      final now = DateTime.now().toUtc();
      final effProfileId = profileId ?? wallet.profileId;
      final aliases = expandPackageAliases(normalizedPkg).map((a) => a.toLowerCase()).toSet();

      final walletRules = await (select(notificationRules)
            ..where((t) => t.walletId.equals(walletId) & t.isDeleted.equals(false)))
          .get();
      for (final r in walletRules) {
        if (!aliases.contains(r.packageName.toLowerCase())) await _softDeleteRule(r.id, now);
      }

      final profileRules = await (select(notificationRules)
            ..where((t) => profileFilter(t.profileId, effProfileId) & t.isDeleted.equals(false)))
          .get();
      final matches = profileRules.where((r) => aliases.contains(r.packageName.toLowerCase())).toList();
      if (matches.isNotEmpty) {
        await (update(notificationRules)..where((t) => t.id.equals(matches.first.id))).write(
          NotificationRulesCompanion(
            packageName: Value(normalizedPkg), walletId: Value(walletId), profileId: Value(effProfileId),
            isEnabled: Value(isEnabled), updatedAt: Value(now), isSynced: const Value(false),
          ),
        );
        for (final extra in matches.skip(1)) {
          await _softDeleteRule(extra.id, now);
        }
      } else {
        await into(notificationRules).insert(NotificationRulesCompanion(
          id: Value(const Uuid().v4()), packageName: Value(normalizedPkg), walletId: Value(walletId),
          profileId: Value(effProfileId), isEnabled: Value(isEnabled),
          createdAt: Value(now), updatedAt: Value(now), isSynced: const Value(false), isDeleted: const Value(false),
        ));
      }
    });
  }

  Future<void> createCategory({required String name, required String type, required String iconName, required String colorHex}) {
    final trimmed = name.trim();
    if (trimmed.isEmpty) throw ArgumentError('Nama kategori tidak boleh kosong.');
    _requireValidTxType(type);
    final now = DateTime.now().toUtc();
    return into(categories).insert(CategoriesCompanion(
      id: Value(const Uuid().v4()), name: Value(trimmed), type: Value(type),
      iconName: Value(iconName), colorHex: Value(colorHex),
      createdAt: Value(now), updatedAt: Value(now), isSynced: const Value(false), isDeleted: const Value(false),
    ));
  }

  Future<void> updateCategory({required String categoryId, required String name, required String iconName, required String colorHex}) {
    final trimmed = name.trim();
    if (trimmed.isEmpty) throw ArgumentError('Nama kategori tidak boleh kosong.');
    return (update(categories)..where((t) => t.id.equals(categoryId) & t.isDeleted.equals(false))).write(
      CategoriesCompanion(
        name: Value(trimmed), iconName: Value(iconName), colorHex: Value(colorHex),
        updatedAt: Value(DateTime.now().toUtc()), isSynced: const Value(false),
      ),
    );
  }

  Future<void> softDeleteCategory(String categoryId) {
    return (update(categories)..where((t) => t.id.equals(categoryId) & t.isDeleted.equals(false))).write(
      CategoriesCompanion(isDeleted: const Value(true), updatedAt: Value(DateTime.now().toUtc()), isSynced: const Value(false)),
    );
  }

  Future<void> clearProfileTransactions(String profileId) {
    return transaction(() async {
      final now = DateTime.now().toUtc();
      await _reverseProfileCrossTransfers(profileId, now);
      await (update(transactions)..where((t) => profileFilter(t.profileId, profileId) & t.isDeleted.equals(false))).write(
        TransactionsCompanion(isDeleted: const Value(true), updatedAt: Value(now), isSynced: const Value(false)),
      );
      await (update(receivables)..where((r) => profileFilter(r.profileId, profileId) & r.isDeleted.equals(false))).write(
        ReceivablesCompanion(isDeleted: const Value(true), updatedAt: Value(now), isSynced: const Value(false)),
      );
      await (update(wallets)..where((t) => profileFilter(t.profileId, profileId) & t.isDeleted.equals(false))).write(
        WalletsCompanion(balance: const Value(0.0), updatedAt: Value(now), isSynced: const Value(false)),
      );
      await (update(pockets)..where((t) => profileFilter(t.profileId, profileId) & t.isDeleted.equals(false))).write(
        PocketsCompanion(currentAmount: const Value(0.0), updatedAt: Value(now), isSynced: const Value(false)),
      );
    });
  }
}
