part of '../finance_repository.dart';

mixin DriftPocketRepository on DriftRepoBase {
  Stream<List<PocketEntry>> watchPockets({String? profileId}) => db.watchActivePockets(profileId: profileId);

  Future<List<PocketEntry>> getPockets({String? profileId}) => db.getActivePockets(profileId: profileId);

  void _validatePocketFields({required String name, required String type, double? targetAmount}) {
    if (name.trim().isEmpty) throw ArgumentError('Nama kantong tidak boleh kosong.');
    PocketLedgerMatcher.validateType(type);
    if (targetAmount != null && (!targetAmount.isFinite || targetAmount <= 0)) {
      throw ArgumentError('Target tabungan harus berupa angka valid lebih dari 0.');
    }
  }

  Future<void> _verifyLinkedWallet(String walletId, String profileId) async {
    final wallet = await (db.select(db.wallets)
          ..where((w) => w.id.equals(walletId) & w.isDeleted.equals(false)))
        .getSingleOrNull();
    if (wallet == null) throw StateError('Rekening tertaut tidak ditemukan atau sudah dihapus.');
    if (wallet.profileId != profileId) {
      throw StateError('Rekening tertaut harus berada di profil yang sama dengan kantong.');
    }
  }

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
    _validatePocketFields(name: name, type: type, targetAmount: targetAmount);
    if (!initialAmount.isFinite || initialAmount < 0) {
      throw ArgumentError('Setoran awal kantong harus berupa angka valid >= 0.');
    }
    if (initialAmount > 0 && (linkedWalletId == null || linkedWalletId.trim().isEmpty)) {
      throw ArgumentError('Rekening sumber wajib dipilih jika terdapat setoran awal.');
    }
    return db.transaction(() async {
      final String effProfileId;
      if (profileId != null) {
        final profile = await (db.select(db.profiles)
              ..where((p) => p.id.equals(profileId) & p.isDeleted.equals(false)))
            .getSingleOrNull();
        if (profile == null) throw StateError('Profil kantong tidak ditemukan atau sudah dihapus.');
        effProfileId = profile.id;
      } else {
        final active = await db.getActiveProfile();
        if (active == null) throw StateError('Profil aktif tidak ditemukan.');
        effProfileId = active.id;
      }
      if (linkedWalletId != null) await _verifyLinkedWallet(linkedWalletId, effProfileId);

      final now = DateTime.now().toUtc();
      final pocketId = uuid.v4();
      final cleanName = name.trim();
      await db.createPocket(
        PocketsCompanion(
          id: drift.Value(pocketId),
          profileId: drift.Value(effProfileId),
          name: drift.Value(cleanName),
          type: drift.Value(type),
          targetAmount: drift.Value(targetAmount),
          currentAmount: const drift.Value(0.0),
          colorHex: drift.Value(colorHex),
          iconName: drift.Value(iconName),
          targetDate: drift.Value(targetDate),
          linkedWalletId: drift.Value(linkedWalletId),
          notes: drift.Value(notes),
          imagePath: drift.Value(imagePath),
          autoSweepSurplus: drift.Value(autoSweepSurplus),
          reminderEnabled: drift.Value(reminderEnabled),
          createdAt: drift.Value(now),
          updatedAt: drift.Value(now),
          isSynced: const drift.Value(false),
        ),
      );

      if (initialAmount > 0) {
        await db.transferPocketFunds(
          pocketId: pocketId,
          walletId: linkedWalletId!,
          amount: initialAmount,
          isDepositToPocket: true,
          notes: 'Setoran ke Kantong $cleanName (Awal)',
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
    bool? autoSweepSurplus,
    bool? reminderEnabled,
  }) async {
    _validatePocketFields(name: name, type: type, targetAmount: targetAmount);
    return db.transaction(() async {
      final existing = await (db.select(db.pockets)
            ..where((p) => p.id.equals(pocketId) & p.isDeleted.equals(false)))
          .getSingleOrNull();
      if (existing == null) throw StateError('Kantong tidak ditemukan atau sudah dihapus.');
      if (linkedWalletId != null && existing.profileId != null) {
        await _verifyLinkedWallet(linkedWalletId, existing.profileId!);
      }
      await db.updatePocket(
        PocketsCompanion(
          id: drift.Value(pocketId),
          name: drift.Value(name.trim()),
          type: drift.Value(type),
          targetAmount: drift.Value(targetAmount),
          colorHex: drift.Value(colorHex),
          iconName: drift.Value(iconName),
          targetDate: drift.Value(targetDate),
          linkedWalletId: drift.Value(linkedWalletId),
          notes: drift.Value(notes),
          imagePath: drift.Value(imagePath),
          autoSweepSurplus: autoSweepSurplus != null ? drift.Value(autoSweepSurplus) : const drift.Value.absent(),
          reminderEnabled: reminderEnabled != null ? drift.Value(reminderEnabled) : const drift.Value.absent(),
          updatedAt: drift.Value(DateTime.now().toUtc()),
          isSynced: const drift.Value(false),
        ),
      );
    });
  }

  Future<void> deletePocket(String pocketId) => db.deletePocket(pocketId);

  Future<void> transferPocketFunds({
    required String pocketId,
    required String walletId,
    required double amount,
    required bool isDepositToPocket,
    String? notes,
  }) =>
      db.transferPocketFunds(
        pocketId: pocketId,
        walletId: walletId,
        amount: amount,
        isDepositToPocket: isDepositToPocket,
        notes: notes,
      );

  Future<PocketSweepExecutionResult> executeDailySurplusSweep({
    required String profileId,
    required DateTime referenceDate,
    required int cycleDay,
    Set<String>? allowedWalletIds,
  }) =>
      db.executeDailySurplusSweepMutation(
        profileId: profileId,
        referenceDate: referenceDate,
        cycleDay: cycleDay,
        allowedWalletIds: allowedWalletIds,
      );
}
