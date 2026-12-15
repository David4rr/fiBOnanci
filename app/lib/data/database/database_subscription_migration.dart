part of 'app_database.dart';

extension DatabaseSubscriptionMigration on AppDatabase {
  /// Returns the smallest unused non-negative theme slot index.
  static int pickNextCardThemeIndex(Iterable<int?> usedIndices) {
    final used = <int>{};
    for (final idx in usedIndices) {
      if (idx != null && idx >= 0) used.add(idx);
    }
    var candidate = 0;
    while (used.contains(candidate)) {
      candidate++;
    }
    return candidate;
  }

  Future<int> nextSubscriptionCardThemeIndex({String? profileId}) async {
    final q = select(subscriptions)
      ..where((t) =>
          t.isDeleted.equals(false) &
          t.status.isNotValue('cancelled') &
          profileFilter(t.profileId, profileId));
    final rows = await q.get();
    return pickNextCardThemeIndex(rows.map((r) => r.cardThemeIndex));
  }

  Future<void> backfillSubscriptionCardThemeIndexes() {
    return transaction(() async {
      final rows = await customSelect(
        'SELECT id, profile_id, card_theme_index FROM subscriptions '
        "WHERE is_deleted = 0 AND status != 'cancelled' "
        'ORDER BY created_at ASC, id ASC',
      ).get();
      if (rows.isEmpty) return;

      final usedByProfile = <String, Set<int>>{};
      final unassigned = <({String id, String profileKey})>[];
      for (final row in rows) {
        final id = row.data['id'] as String;
        final profileKey = (row.data['profile_id'] as String?) ?? 'default_profile_1';
        final rawIdx = row.data['card_theme_index'];
        final existingIdx = rawIdx is int ? rawIdx : null;
        if (existingIdx != null && existingIdx >= 0) {
          usedByProfile.putIfAbsent(profileKey, () => <int>{}).add(existingIdx);
        } else {
          unassigned.add((id: id, profileKey: profileKey));
        }
      }
      if (unassigned.isEmpty) return;

      final nowVar = Variable.withDateTime(DateTime.now().toUtc());
      for (final item in unassigned) {
        final used = usedByProfile.putIfAbsent(item.profileKey, () => <int>{});
        final assigned = pickNextCardThemeIndex(used);
        used.add(assigned);
        await customUpdate(
          'UPDATE subscriptions SET card_theme_index = ?, updated_at = ?, is_synced = 0 WHERE id = ?',
          variables: [Variable.withInt(assigned), nowVar, Variable.withString(item.id)],
          updates: {subscriptions},
        );
      }
    });
  }

  Future<void> migrateSubscriptionsToV7(Migrator m) {
    return transaction(() async {
      final subCols = await _columnNames('subscriptions');
      if (!subCols.contains('next_due_date')) {
        await customStatement('ALTER TABLE subscriptions ADD COLUMN next_due_date INTEGER');
      }
      if (!subCols.contains('card_theme_index')) {
        await customStatement('ALTER TABLE subscriptions ADD COLUMN card_theme_index INTEGER');
      }
      final nowVar = Variable.withDateTime(DateTime.now().toUtc());
      final rows = await customSelect(
        'SELECT id, due_day, billing_cycle, last_paid_date, created_at FROM subscriptions WHERE next_due_date IS NULL',
      ).get();
      for (final row in rows) {
        final id = row.data['id'] as String;
        final dueDay = row.data['due_day'] as int;
        final billingCycle = row.data['billing_cycle'] as String;
        final createdAt = typeMapping.read(DriftSqlType.dateTime, row.data['created_at'])!;
        final lastPaidDate = typeMapping.read(DriftSqlType.dateTime, row.data['last_paid_date']);
        final nextDue = SubscriptionScheduleService.migrateLegacyNextDueDate(
          dueDay: dueDay,
          billingCycle: billingCycle,
          createdAt: createdAt,
          lastPaidDate: lastPaidDate,
        );
        await customUpdate(
          'UPDATE subscriptions SET next_due_date = ?, updated_at = ?, is_synced = 0 WHERE id = ?',
          variables: [Variable.withDateTime(nextDue), nowVar, Variable.withString(id)],
          updates: {subscriptions},
        );
      }
      await m.alterTable(TableMigration(subscriptions));
    });
  }
}
