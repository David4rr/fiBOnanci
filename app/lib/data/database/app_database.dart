import 'dart:io';
import 'package:drift/drift.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:uuid/uuid.dart';

import '../../core/notification_parser/bank_presets.dart';
import '../../core/services/runtime_env.dart';
import '../../domain/services/pocket_ledger_matcher.dart';
import '../../domain/services/pocket_surplus_sweep_service.dart';
import '../../domain/services/safe_to_spend_service.dart';
import '../../domain/services/split_bill_service.dart';
import '../../domain/services/subscription_payment_matcher.dart';
import '../../domain/services/subscription_schedule_service.dart';
import 'database_encryption.dart';
import 'seed/default_categories.dart';
import 'seed/default_wallets.dart';
import 'tables/tables.dart';

part 'app_database.g.dart';
part 'database_seeder.dart';
part 'database_queries.dart';
part 'database_indexes.dart';
part 'database_transaction_queries.dart';
part 'mutations/wallet_balance_helper.dart';
part 'mutations/transaction_mutations.dart';
part 'mutations/wallet_and_pocket_mutations.dart';
part 'mutations/pocket_sweep_mutation.dart';
part 'mutations/profile_and_rule_mutations.dart';
part 'mutations/cross_profile_mutations.dart';
part 'mutations/receivable_mutations.dart';
part 'mutations/receivable_sync_mutation.dart';
part 'database_repair.dart';
part 'database_subscription_migration.dart';
part 'database_backup_export.dart';

@DriftDatabase(tables: [
  Wallets,
  Categories,
  Transactions,
  Subscriptions,
  NotificationRules,
  Pockets,
  Profiles,
  Receivables,
])
class AppDatabase extends _$AppDatabase {
  AppDatabase([QueryExecutor? e]) : super(e ?? _openConnection());

  @override
  int get schemaVersion => 11;

  Future<Set<String>> _columnNames(String table) async {
    final rows = await customSelect('PRAGMA table_info($table)').get();
    return {for (final r in rows) r.data['name'] as String};
  }

  Future<bool> _tableExists(String table) async {
    final rows = await customSelect(
      "SELECT name FROM sqlite_master WHERE type='table' AND name=?",
      variables: [Variable.withString(table)],
    ).get();
    return rows.isNotEmpty;
  }

  Future<void> _ensureColumn(Migrator m, TableInfo table, Set<String> cols, GeneratedColumn col) async {
    if (!cols.contains(col.name)) {
      await m.addColumn(table, col);
      cols.add(col.name);
    }
  }

  @override
  MigrationStrategy get migration => MigrationStrategy(
        onCreate: (Migrator m) async {
          await m.createAll();
          await ensurePerformanceIndexes();
          await _seedInitialData();
        },
        onUpgrade: (Migrator m, int from, int to) async {
          if (from < 2) await m.createTable(pockets);
          if (from < 3) {
            await m.createTable(profiles);
            await _seedDefaultProfile();
          }
          if (from < 4) await m.addColumn(wallets, wallets.accountNumber);
          if (from < 5) {
            await m.addColumn(subscriptions, subscriptions.isInstallment);
            await m.addColumn(subscriptions, subscriptions.totalCycles);
            await m.addColumn(subscriptions, subscriptions.paidCycles);
            await m.addColumn(subscriptions, subscriptions.deadlineDate);
          }
          if (from < 6) {
            await m.addColumn(wallets, wallets.profileId);
            await m.addColumn(transactions, transactions.profileId);
            await m.addColumn(subscriptions, subscriptions.profileId);
            await m.addColumn(pockets, pockets.profileId);
            await m.addColumn(notificationRules, notificationRules.profileId);
          }
          if (from < 7) await migrateSubscriptionsToV7(m);
          if (from < 8) {
            await m.addColumn(pockets, pockets.imagePath);
            await m.addColumn(pockets, pockets.autoSweepSurplus);
            await m.addColumn(pockets, pockets.reminderEnabled);
          }
          if (from < 9) await m.createTable(receivables);
          if (from < 10) await ensurePerformanceIndexes();
          if (from < 11) {
            final subCols = await _columnNames('subscriptions');
            await _ensureColumn(m, subscriptions, subCols, subscriptions.cardThemeIndex);
            await backfillSubscriptionCardThemeIndexes();
          }
        },
        beforeOpen: (details) async {
          final m = createMigrator();
          if (!await _tableExists('pockets')) await m.createTable(pockets);
          if (!await _tableExists('profiles')) {
            await m.createTable(profiles);
            await _seedDefaultProfile();
          } else {
            final count = await customSelect('SELECT COUNT(*) as c FROM profiles WHERE is_deleted = 0').getSingle();
            if ((count.data['c'] as int? ?? 0) == 0) await _seedDefaultProfile();
          }
          if (!await _tableExists('receivables')) await m.createTable(receivables);

          final walletCols = await _columnNames('wallets');
          final txCols = await _columnNames('transactions');
          final subCols = await _columnNames('subscriptions');
          final pocketCols = await _columnNames('pockets');
          final ruleCols = await _columnNames('notification_rules');

          await _ensureColumn(m, wallets, walletCols, wallets.accountNumber);
          await _ensureColumn(m, wallets, walletCols, wallets.profileId);
          await _ensureColumn(m, transactions, txCols, transactions.profileId);
          await _ensureColumn(m, subscriptions, subCols, subscriptions.isInstallment);
          await _ensureColumn(m, subscriptions, subCols, subscriptions.totalCycles);
          await _ensureColumn(m, subscriptions, subCols, subscriptions.paidCycles);
          await _ensureColumn(m, subscriptions, subCols, subscriptions.deadlineDate);
          await _ensureColumn(m, subscriptions, subCols, subscriptions.profileId);
          await _ensureColumn(m, subscriptions, subCols, subscriptions.cardThemeIndex);
          await _ensureColumn(m, pockets, pocketCols, pockets.profileId);
          await _ensureColumn(m, pockets, pocketCols, pockets.imagePath);
          await _ensureColumn(m, pockets, pocketCols, pockets.autoSweepSurplus);
          await _ensureColumn(m, pockets, pocketCols, pockets.reminderEnabled);
          await _ensureColumn(m, notificationRules, ruleCols, notificationRules.profileId);

          final needsSubV7 = !subCols.contains('next_due_date') ||
              (await customSelect('SELECT 1 FROM subscriptions WHERE next_due_date IS NULL LIMIT 1').get()).isNotEmpty;
          if (needsSubV7) await migrateSubscriptionsToV7(m);

          await ensurePerformanceIndexes();
          await repairAndMigrateProfiles();
          await ensureDefaultCategories();
          final needsCardThemeBackfill = (await customSelect(
            "SELECT 1 FROM subscriptions WHERE is_deleted = 0 AND status != 'cancelled' AND card_theme_index IS NULL LIMIT 1",
          ).get()).isNotEmpty;
          if (needsCardThemeBackfill) await backfillSubscriptionCardThemeIndexes();
        },
      );

  static QueryExecutor _openConnection() {
    return LazyDatabase(() async {
      final dbFolder = await getApplicationDocumentsDirectory();
      final file = File(p.join(dbFolder.path, 'fibonanci.sqlite'));
      return DatabaseEncryption.openEncryptedFile(file);
    });
  }
}
