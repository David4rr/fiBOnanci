part of 'app_database.dart';

extension DatabaseSeeder on AppDatabase {
  Future<void> _seedInitialData() async {
    final now = DateTime.now().toUtc();

    await _seedDefaultProfile();

    final categoriesSeed = getDefaultCategoriesSeed(now);
    for (final cat in categoriesSeed) {
      await into(categories).insertOnConflictUpdate(cat);
    }

    final isTest = RuntimeEnv.isFlutterTest;
    if (isTest) {
      final walletSeed = getDefaultWalletsSeed(now, profileId: 'default_profile_1');
      for (final wallet in walletSeed.wallets) {
        await into(wallets).insert(wallet);
      }
      for (final rule in walletSeed.rules) {
        await into(notificationRules).insert(rule);
      }
    }
  }

  /// Inserts any newly introduced default categories without overwriting user
  /// renames or resurrecting soft-deleted rows.
  Future<void> ensureDefaultCategories() async {
    final now = DateTime.now().toUtc();
    for (final cat in getDefaultCategoriesSeed(now)) {
      await into(categories).insert(cat, mode: InsertMode.insertOrIgnore);
    }
  }

  Future<void> _seedDefaultProfile() async {
    final now = DateTime.now().toUtc();
    final isTest = RuntimeEnv.isFlutterTest;
    await into(profiles).insertOnConflictUpdate(
      ProfilesCompanion(
        id: const Value('default_profile_1'),
        username: Value(isTest ? 'David' : 'Pengguna'),
        fullName: Value(isTest ? 'David Arrozaqi' : 'Pengguna fiBOnanci'),
        email: Value(isTest ? 'david@fibonanci.app' : null),
        phone: Value(isTest ? '+62 812-3456-7890' : null),
        avatarPath: const Value('preset:avatar_1'),
        occupation: Value(isTest ? 'Software Engineer' : null),
        bio: Value(isTest ? 'Living lean, building offline financial freedom.' : null),
        currency: const Value('IDR'),
        monthlyIncomeTarget: Value(isTest ? 15000000.0 : null),
        isActive: const Value(true),
        createdAt: Value(now),
        updatedAt: Value(now),
        isSynced: const Value(false),
        isDeleted: const Value(false),
      ),
    );
  }
}
