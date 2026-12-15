part of 'app_database.dart';

extension DatabaseRepair on AppDatabase {
  static const Set<String> _backupTableKeys = {
    'profiles',
    'categories',
    'wallets',
    'pockets',
    'subscriptions',
    'transactions',
    'receivables',
  };

  Future<void> repairAndMigrateProfiles() {
    return transaction(() async {
      final nowVar = Variable.withDateTime(DateTime.now().toUtc());
      final primary = await customSelect(
        'SELECT id FROM profiles WHERE is_deleted = 0 ORDER BY is_active DESC, created_at ASC LIMIT 1',
      ).getSingleOrNull();

      if (primary != null) {
        final primaryId = Variable.withString(primary.data['id'] as String);
        final scopedTables = <String, ResultSetImplementation<HasResultSet, dynamic>>{
          'wallets': wallets,
          'transactions': transactions,
          'subscriptions': subscriptions,
          'pockets': pockets,
          'notification_rules': notificationRules,
          'receivables': receivables,
        };
        for (final entry in scopedTables.entries) {
          await customUpdate(
            'UPDATE ${entry.key} SET profile_id = ?, updated_at = ?, is_synced = 0 WHERE profile_id IS NULL',
            variables: [primaryId, nowVar],
            updates: {entry.value},
          );
        }
      }

      final activeProfiles = await customSelect(
        'SELECT id, username FROM profiles WHERE is_deleted = 0 ORDER BY created_at ASC',
      ).get();
      final seen = <String>{};
      for (final p in activeProfiles) {
        final pid = p.data['id'] as String;
        final rawUname = p.data['username'] as String? ?? '';
        var uname = rawUname.trim().replaceAll('@', '');
        if (uname.isEmpty) {
          final suffix = pid.length <= 6 ? pid : pid.substring(0, 6);
          uname = 'profile_$suffix';
        }
        var candidate = uname;
        var counter = 2;
        while (seen.contains(candidate.toLowerCase())) {
          candidate = '${uname}_$counter';
          counter++;
        }
        seen.add(candidate.toLowerCase());
        if (candidate != rawUname) {
          await customUpdate(
            'UPDATE profiles SET username = ?, updated_at = ?, is_synced = 0 WHERE id = ?',
            variables: [Variable.withString(candidate), nowVar, Variable.withString(pid)],
            updates: {profiles},
          );
        }
      }
    });
  }

  List<Map<String, dynamic>> _requireMapList(Map<String, dynamic> data, String key) {
    final raw = data[key];
    if (raw == null) return const [];
    if (raw is! List) {
      throw FormatException('Tabel cadangan "$key" harus berupa daftar JSON.');
    }
    final result = <Map<String, dynamic>>[];
    for (final item in raw) {
      if (item is! Map) {
        throw FormatException('Entri pada tabel "$key" harus berupa objek JSON.');
      }
      result.add(Map<String, dynamic>.from(item));
    }
    return result;
  }

  void _requireBackupNumber(
    Object? raw,
    String field, {
    bool positive = false,
    bool nonNegative = false,
  }) {
    if (raw is! num) throw FormatException('Field "$field" wajib berupa angka.');
    final value = raw.toDouble();
    if (!value.isFinite) throw FormatException('Field "$field" tidak boleh NaN atau Infinity.');
    if (positive && value <= 0) throw FormatException('Field "$field" harus lebih besar dari 0.');
    if (nonNegative && value < 0) throw FormatException('Field "$field" tidak boleh negatif.');
  }

  T _parseEntry<T>(String table, T Function() parser) {
    try {
      return parser();
    } on FormatException {
      rethrow;
    } on Object catch (e) {
      throw FormatException('Entri cadangan "$table" tidak valid: $e');
    }
  }

  Future<void> restoreJsonBackup(Map<String, dynamic> data) async {
    if (!_backupTableKeys.any(data.containsKey)) {
      throw const FormatException('Format cadangan tidak valid: tidak ada tabel yang dikenali.');
    }
    final serializer = driftRuntimeOptions.defaultSerializer;
    await transaction(() async {
      for (final m in _requireMapList(data, 'profiles')) {
        await into(profiles).insertOnConflictUpdate(_parseEntry('profiles', () => ProfileEntry.fromJson(m)));
      }
      for (final m in _requireMapList(data, 'categories')) {
        await into(categories).insertOnConflictUpdate(_parseEntry('categories', () => CategoryEntry.fromJson(m)));
      }
      for (final m in _requireMapList(data, 'wallets')) {
        _requireBackupNumber(m['balance'], 'wallets.balance');
        await into(wallets).insertOnConflictUpdate(_parseEntry('wallets', () => WalletEntry.fromJson(m)));
      }
      for (final m in _requireMapList(data, 'pockets')) {
        _requireBackupNumber(m['currentAmount'], 'pockets.currentAmount', nonNegative: true);
        if (m['targetAmount'] != null) {
          _requireBackupNumber(m['targetAmount'], 'pockets.targetAmount', positive: true);
        }
        await into(pockets).insertOnConflictUpdate(_parseEntry('pockets', () => PocketEntry.fromJson(m)));
      }
      for (final m in _requireMapList(data, 'subscriptions')) {
        _requireBackupNumber(m['cost'], 'subscriptions.cost', positive: true);
        if (m['nextDueDate'] == null) {
          final migrated = _parseEntry('subscriptions', () {
            return SubscriptionScheduleService.migrateLegacyNextDueDate(
              dueDay: serializer.fromJson<int>(m['dueDay']),
              billingCycle: serializer.fromJson<String>(m['billingCycle']),
              createdAt: serializer.fromJson<DateTime>(m['createdAt']),
              lastPaidDate: serializer.fromJson<DateTime?>(m['lastPaidDate']),
            );
          });
          m['nextDueDate'] = serializer.toJson<DateTime>(migrated);
        }
        await into(subscriptions).insertOnConflictUpdate(_parseEntry('subscriptions', () => SubscriptionEntry.fromJson(m)));
      }
      for (final m in _requireMapList(data, 'transactions')) {
        _requireBackupNumber(m['amount'], 'transactions.amount', positive: true);
        final type = m['type'];
        if (type is! String || !WalletBalanceHelper.validTxTypes.contains(type)) {
          throw const FormatException('Field "transactions.type" tidak valid.');
        }
        await into(transactions).insertOnConflictUpdate(_parseEntry('transactions', () => TransactionEntry.fromJson(m)));
      }
      for (final m in _requireMapList(data, 'receivables')) {
        _requireBackupNumber(m['amount'], 'receivables.amount', positive: true);
        await into(receivables).insertOnConflictUpdate(_parseEntry('receivables', () => ReceivableEntry.fromJson(m)));
      }
    });
  }

  Future<void> migrateSubscriptionsToV7(Migrator m) {
    return transaction(() async {
      final subCols = await _columnNames('subscriptions');
      if (!subCols.contains('next_due_date')) {
        await customStatement('ALTER TABLE subscriptions ADD COLUMN next_due_date INTEGER');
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
