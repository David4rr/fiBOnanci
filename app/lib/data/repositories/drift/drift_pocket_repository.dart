part of '../finance_repository.dart';

mixin DriftPocketRepository on DriftRepoBase {
  Stream<List<PocketEntry>> watchPockets({String? profileId}) =>
      db.watchActivePockets(profileId: profileId);

  Future<List<PocketEntry>> getPockets({String? profileId}) =>
      db.getActivePockets(profileId: profileId);

  Future<void> addPocket({
    required String name,
    required String type,
    double? targetAmount,
    double initialAmount = 0.0,
    required String colorHex,
    required String iconName,
    DateTime? targetDate,
    String? linkedWalletId,
    String? notes,
    String? profileId,
    String? imagePath,
    bool autoSweepSurplus = false,
    bool reminderEnabled = true,
  }) async {
    return db.transaction(() async {
      final now = DateTime.now().toUtc();
      final pocketId = uuid.v4();
      final effProfileId = profileId ?? (await db.getActiveProfile())?.id ?? 'default_profile_1';
      String? effectiveWalletId = linkedWalletId;
      if (initialAmount > 0 && effectiveWalletId == null) {
        final existingWallets = await (db.select(db.wallets)
              ..where((t) => t.isDeleted.equals(false) & db.profileFilter(t.profileId, effProfileId)))
            .get();
        if (existingWallets.isNotEmpty) {
          effectiveWalletId = existingWallets.first.id;
        }
      }

      await db.createPocket(
        PocketsCompanion(
          id: drift.Value(pocketId),
          profileId: drift.Value(effProfileId),
          name: drift.Value(name),
          type: drift.Value(type),
          targetAmount: drift.Value(targetAmount),
          currentAmount: drift.Value(initialAmount),
          colorHex: drift.Value(colorHex),
          iconName: drift.Value(iconName),
          targetDate: drift.Value(targetDate),
          linkedWalletId: drift.Value(effectiveWalletId),
          notes: drift.Value(notes),
          imagePath: drift.Value(imagePath),
          autoSweepSurplus: drift.Value(autoSweepSurplus),
          reminderEnabled: drift.Value(reminderEnabled),
          createdAt: drift.Value(now),
          updatedAt: drift.Value(now),
        ),
      );

      if (initialAmount > 0 && effectiveWalletId != null) {
        final sourceWallet = await (db.select(db.wallets)..where((t) => t.id.equals(effectiveWalletId!))).getSingleOrNull();
        if (sourceWallet != null) {
          await (db.update(db.wallets)..where((t) => t.id.equals(sourceWallet.id))).write(
            WalletsCompanion(
              balance: drift.Value(sourceWallet.balance - initialAmount),
              updatedAt: drift.Value(now),
              isSynced: const drift.Value(false),
            ),
          );
        }
        await db.into(db.transactions).insert(
          TransactionsCompanion(
            id: drift.Value(uuid.v4()),
            profileId: drift.Value(effProfileId),
            walletId: drift.Value(effectiveWalletId),
            categoryId: const drift.Value('11111111-1111-4111-8111-111111111111'),
            amount: drift.Value(initialAmount),
            type: const drift.Value('transfer'),
            notes: drift.Value('Setoran ke Kantong $name (Awal)'),
            externalRef: drift.Value('pocket_$pocketId'),
            transactionDate: drift.Value(now),
            createdAt: drift.Value(now),
            updatedAt: drift.Value(now),
            isSynced: const drift.Value(false),
          ),
        );
      }
    });
  }

  Future<void> updatePocket({
    required String pocketId,
    required String name,
    required String type,
    double? targetAmount,
    required String colorHex,
    required String iconName,
    DateTime? targetDate,
    String? linkedWalletId,
    String? notes,
    String? imagePath,
    bool autoSweepSurplus = false,
    bool reminderEnabled = true,
  }) {
    final now = DateTime.now().toUtc();
    return db.updatePocket(
      PocketsCompanion(
        id: drift.Value(pocketId),
        name: drift.Value(name),
        type: drift.Value(type),
        targetAmount: drift.Value(targetAmount),
        colorHex: drift.Value(colorHex),
        iconName: drift.Value(iconName),
        targetDate: drift.Value(targetDate),
        linkedWalletId: drift.Value(linkedWalletId),
        notes: drift.Value(notes),
        imagePath: drift.Value(imagePath),
        autoSweepSurplus: drift.Value(autoSweepSurplus),
        reminderEnabled: drift.Value(reminderEnabled),
        updatedAt: drift.Value(now),
        isSynced: const drift.Value(false),
      ),
    );
  }

  Future<void> deletePocket(String pocketId) => db.deletePocket(pocketId);

  Future<void> transferPocketFunds({
    required String pocketId,
    required String walletId,
    required double amount,
    required bool isDepositToPocket,
    String? notes,
  }) => db.transferPocketFunds(
    pocketId: pocketId,
    walletId: walletId,
    amount: amount,
    isDepositToPocket: isDepositToPocket,
    notes: notes,
  );
}
