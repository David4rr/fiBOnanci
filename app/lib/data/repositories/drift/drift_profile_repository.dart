part of '../finance_repository.dart';

mixin DriftProfileRepository on DriftRepoBase {
  Stream<List<ProfileEntry>> watchProfiles() => db.watchProfiles();

  Future<List<ProfileEntry>> getProfiles() => db.getProfiles();

  Future<ProfileEntry?> getActiveProfile() => db.getActiveProfile();

  String _validateProfileInput({
    required String username,
    required String fullName,
    required String currency,
    double? monthlyIncomeTarget,
  }) {
    final cleanUsername = username.trim().replaceAll('@', '');
    if (cleanUsername.isEmpty) {
      throw ArgumentError('Username tidak boleh kosong.');
    }
    if (fullName.trim().isEmpty) {
      throw ArgumentError('Nama lengkap tidak boleh kosong.');
    }
    if (currency.trim().isEmpty) {
      throw ArgumentError('Mata uang profil tidak boleh kosong.');
    }
    if (monthlyIncomeTarget != null && (!monthlyIncomeTarget.isFinite || monthlyIncomeTarget < 0)) {
      throw ArgumentError('Target pendapatan bulanan harus berupa angka valid >= 0.');
    }
    return cleanUsername;
  }

  Future<String> addProfile({
    required String username,
    required String fullName,
    String? email,
    String? phone,
    String? avatarPath,
    String? occupation,
    String? bio,
    String currency = 'IDR',
    double? monthlyIncomeTarget,
    bool setActive = false,
  }) async {
    final cleanUsername = _validateProfileInput(
      username: username,
      fullName: fullName,
      currency: currency,
      monthlyIncomeTarget: monthlyIncomeTarget,
    );
    return db.transaction(() async {
      final allProfiles = await db.getProfiles();
      final isDuplicate = allProfiles.any(
        (p) => !p.isDeleted && p.username.toLowerCase() == cleanUsername.toLowerCase(),
      );
      if (isDuplicate) {
        throw ArgumentError('Username @$cleanUsername sudah digunakan');
      }
      final now = DateTime.now().toUtc();
      final profileId = uuid.v4();
      if (setActive) {
        for (final p in allProfiles) {
          if (p.isActive) {
            await db.updateProfile(ProfilesCompanion(
              id: drift.Value(p.id),
              isActive: const drift.Value(false),
              updatedAt: drift.Value(now),
              isSynced: const drift.Value(false),
            ));
          }
        }
      }
      await db.createProfile(
        ProfilesCompanion(
          id: drift.Value(profileId),
          username: drift.Value(cleanUsername),
          fullName: drift.Value(fullName.trim()),
          email: drift.Value(email),
          phone: drift.Value(phone),
          avatarPath: drift.Value(avatarPath ?? 'preset:avatar_1'),
          occupation: drift.Value(occupation),
          bio: drift.Value(bio),
          currency: drift.Value(currency.trim()),
          monthlyIncomeTarget: drift.Value(monthlyIncomeTarget),
          isActive: drift.Value(setActive),
          createdAt: drift.Value(now),
          updatedAt: drift.Value(now),
          isSynced: const drift.Value(false),
          isDeleted: const drift.Value(false),
        ),
      );
      return profileId;
    });
  }

  Future<void> updateProfile({
    required String profileId,
    required String username,
    required String fullName,
    String? email,
    String? phone,
    String? avatarPath,
    String? occupation,
    String? bio,
    String currency = 'IDR',
    double? monthlyIncomeTarget,
  }) async {
    final cleanUsername = _validateProfileInput(
      username: username,
      fullName: fullName,
      currency: currency,
      monthlyIncomeTarget: monthlyIncomeTarget,
    );
    return db.transaction(() async {
      final allProfiles = await db.getProfiles();
      final isDuplicate = allProfiles.any(
        (p) => !p.isDeleted && p.id != profileId && p.username.toLowerCase() == cleanUsername.toLowerCase(),
      );
      if (isDuplicate) {
        throw ArgumentError('Username @$cleanUsername sudah digunakan');
      }
      final now = DateTime.now().toUtc();
      await db.updateProfile(
        ProfilesCompanion(
          id: drift.Value(profileId),
          username: drift.Value(cleanUsername),
          fullName: drift.Value(fullName.trim()),
          email: drift.Value(email),
          phone: drift.Value(phone),
          avatarPath: avatarPath != null ? drift.Value(avatarPath) : const drift.Value.absent(),
          occupation: drift.Value(occupation),
          bio: drift.Value(bio),
          currency: drift.Value(currency.trim()),
          monthlyIncomeTarget: drift.Value(monthlyIncomeTarget),
          updatedAt: drift.Value(now),
          isSynced: const drift.Value(false),
        ),
      );
    });
  }

  Future<void> deleteProfile(String profileId) => db.deleteProfile(profileId);

  Future<void> setActiveProfile(String profileId) => db.setActiveProfile(profileId);

  Future<void> addCategory({
    required String name,
    required String type,
    String iconName = 'category',
    String colorHex = '#D4F442',
  }) =>
      db.createCategory(name: name, type: type, iconName: iconName, colorHex: colorHex);

  Future<void> updateCategory({
    required String categoryId,
    required String name,
    required String iconName,
    required String colorHex,
  }) =>
      db.updateCategory(categoryId: categoryId, name: name, iconName: iconName, colorHex: colorHex);

  Future<void> deleteCategory(String categoryId) => db.softDeleteCategory(categoryId);

  Future<void> clearProfileTransactions(String profileId) => db.clearProfileTransactions(profileId);

  Future<Map<String, dynamic>> exportFullJsonBackup({ProfileEntry? activeProfile}) =>
      db.exportFullJsonBackup(activeProfile: activeProfile);

  Future<void> restoreJsonBackup(Map<String, dynamic> data) => db.restoreJsonBackup(data);
}
