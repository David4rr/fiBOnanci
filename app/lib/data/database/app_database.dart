import 'dart:io';
import 'package:drift/drift.dart';
import 'package:path_provider/path_provider.dart';
import 'package:path/path.dart' as p;
import 'package:uuid/uuid.dart';

import '../../core/notification_parser/bank_presets.dart';
import '../../domain/services/subscription_payment_matcher.dart';
import '../../domain/services/subscription_schedule_service.dart';
import 'seed/default_categories.dart';
import 'seed/default_wallets.dart';
import 'tables/tables.dart';
import 'database_encryption.dart';

part 'app_database.g.dart';
part 'database_seeder.dart';
part 'database_queries.dart';
part 'mutations/transaction_mutations.dart';
part 'mutations/wallet_and_pocket_mutations.dart';
part 'mutations/profile_and_rule_mutations.dart';
part 'mutations/cross_profile_mutations.dart';
part 'database_repair.dart';

@DriftDatabase(tables: [
  Wallets,
  Categories,
  Transactions,
  Subscriptions,
  NotificationRules,
  Pockets,
  Profiles,
])
class AppDatabase extends _$AppDatabase {
  AppDatabase([QueryExecutor? e]) : super(e ?? _openConnection());

  @override
  int get schemaVersion => 8;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (Migrator m) async {
      await m.createAll();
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
      if (from < 7) {
        await migrateSubscriptionsToV7(m);
      }
      if (from < 8) {
        await m.addColumn(pockets, pockets.imagePath);
        await m.addColumn(pockets, pockets.autoSweepSurplus);
        await m.addColumn(pockets, pockets.reminderEnabled);
      }
    },
    beforeOpen: (details) async {
      final existingPockets = await customSelect(
        "SELECT name FROM sqlite_master WHERE type='table' AND name='pockets'",
      ).get();
      if (existingPockets.isEmpty) {
        final m = createMigrator();
        await m.createTable(pockets);
      }
      final existingProfiles = await customSelect(
        "SELECT name FROM sqlite_master WHERE type='table' AND name='profiles'",
      ).get();
      if (existingProfiles.isEmpty) {
        final m = createMigrator();
        await m.createTable(profiles);
        await _seedDefaultProfile();
      } else {
        final count = await customSelect(
          "SELECT COUNT(*) as c FROM profiles WHERE is_deleted = 0",
        ).getSingle();
        if ((count.data['c'] as int? ?? 0) == 0) {
          await _seedDefaultProfile();
        }
      }
      final walletColumns = await customSelect("PRAGMA table_info(wallets)").get();
      final hasAccountNumber = walletColumns.any((c) => c.data['name'] == 'account_number');
      if (!hasAccountNumber) {
        final m = createMigrator();
        await m.addColumn(wallets, wallets.accountNumber);
      }
      final subColumns = await customSelect("PRAGMA table_info(subscriptions)").get();
      final hasIsInstallment = subColumns.any((c) => c.data['name'] == 'is_installment');
      if (!hasIsInstallment) {
        final m = createMigrator();
        await m.addColumn(subscriptions, subscriptions.isInstallment);
        await m.addColumn(subscriptions, subscriptions.totalCycles);
        await m.addColumn(subscriptions, subscriptions.paidCycles);
        await m.addColumn(subscriptions, subscriptions.deadlineDate);
      }
      final walletCols = await customSelect("PRAGMA table_info(wallets)").get();
      final hasProfileId = walletCols.any((c) => c.data['name'] == 'profile_id');
      if (!hasProfileId) {
        final m = createMigrator();
        await m.addColumn(wallets, wallets.profileId);
        await m.addColumn(transactions, transactions.profileId);
        await m.addColumn(subscriptions, subscriptions.profileId);
        await m.addColumn(pockets, pockets.profileId);
        await m.addColumn(notificationRules, notificationRules.profileId);
      }
      final v7SubCols = await customSelect("PRAGMA table_info(subscriptions)").get();
      if (!v7SubCols.any((c) => c.data['name'] == 'next_due_date')) {
        await migrateSubscriptionsToV7(createMigrator());
      }
      final pocketCols = await customSelect("PRAGMA table_info(pockets)").get();
      if (!pocketCols.any((c) => c.data['name'] == 'auto_sweep_surplus')) {
        final m = createMigrator();
        await m.addColumn(pockets, pockets.imagePath);
        await m.addColumn(pockets, pockets.autoSweepSurplus);
        await m.addColumn(pockets, pockets.reminderEnabled);
      }
      await repairAndMigrateProfiles();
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
