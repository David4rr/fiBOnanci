part of '../finance_repository.dart';

mixin DriftSubscriptionRepository on DriftRepoBase {
  Stream<List<SubscriptionEntry>> watchActiveSubscriptions({String? profileId}) =>
      db.watchActiveSubscriptions(profileId: profileId);

  Future<List<SubscriptionEntry>> getSubscriptions({String? profileId}) {
    final q = db.select(db.subscriptions)
      ..where((t) => t.isDeleted.equals(false) & t.status.equals('active') & db.profileFilter(t.profileId, profileId));
    return q.get();
  }

  Future<void> addSubscription({
    required String title,
    required double cost,
    required int dueDay,
    required DateTime nextDueDate,
    required String walletId,
    required String categoryId,
    bool autoDeduct = false,
    String billingCycle = 'monthly',
    bool isInstallment = false,
    int? totalCycles,
    DateTime? deadlineDate,
    String? profileId,
  }) async {
    final now = DateTime.now().toUtc();
    final normalizedDue = DateTime(nextDueDate.year, nextDueDate.month, nextDueDate.day);
    final wallet = await (db.select(db.wallets)..where((t) => t.id.equals(walletId))).getSingleOrNull();
    final effProfileId = profileId ?? wallet?.profileId ?? (await db.getActiveProfile())?.id ?? 'default_profile_1';
    await db.transaction(() async {
      final themeIndex = await db.nextSubscriptionCardThemeIndex(profileId: effProfileId);
      await db.into(db.subscriptions).insert(
        SubscriptionsCompanion(
          id: drift.Value(uuid.v4()),
          walletId: drift.Value(walletId),
          profileId: drift.Value(effProfileId),
          categoryId: drift.Value(categoryId),
          title: drift.Value(title),
          cost: drift.Value(cost),
          billingCycle: drift.Value(billingCycle),
          dueDay: drift.Value(dueDay),
          nextDueDate: drift.Value(normalizedDue),
          autoDeduct: drift.Value(autoDeduct),
          status: const drift.Value('active'),
          isInstallment: drift.Value(isInstallment),
          totalCycles: drift.Value(totalCycles),
          paidCycles: const drift.Value(0),
          deadlineDate: drift.Value(deadlineDate),
          cardThemeIndex: drift.Value(themeIndex),
          createdAt: drift.Value(now),
          updatedAt: drift.Value(now),
        ),
      );
    });
  }

  Future<void> updateSubscription({
    required String subscriptionId,
    required String title,
    required double cost,
    required int dueDay,
    required DateTime nextDueDate,
    required String walletId,
    required String categoryId,
    bool autoDeduct = false,
    String billingCycle = 'monthly',
    String status = 'active',
    bool isInstallment = false,
    int? totalCycles,
    int paidCycles = 0,
    DateTime? deadlineDate,
  }) async {
    final now = DateTime.now().toUtc();
    final normalizedDue = DateTime(nextDueDate.year, nextDueDate.month, nextDueDate.day);
    await (db.update(db.subscriptions)..where((t) => t.id.equals(subscriptionId))).write(
      SubscriptionsCompanion(
        title: drift.Value(title),
        cost: drift.Value(cost),
        dueDay: drift.Value(dueDay),
        nextDueDate: drift.Value(normalizedDue),
        walletId: drift.Value(walletId),
        categoryId: drift.Value(categoryId),
        autoDeduct: drift.Value(autoDeduct),
        billingCycle: drift.Value(billingCycle),
        status: drift.Value(status),
        isInstallment: drift.Value(isInstallment),
        totalCycles: drift.Value(totalCycles),
        paidCycles: drift.Value(paidCycles),
        deadlineDate: drift.Value(deadlineDate),
        updatedAt: drift.Value(now),
      ),
    );
  }

  Future<void> deleteSubscription(String subscriptionId) {
    return db.deleteSubscription(subscriptionId);
  }

  Future<void> markSubscriptionAsPaid(String subscriptionId, {double? actualAmount, DateTime? paymentDate, String? existingTransactionId}) {
    return db.markSubscriptionAsPaid(subscriptionId, actualAmount: actualAmount, paymentDate: paymentDate, existingTransactionId: existingTransactionId);
  }
}
