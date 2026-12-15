import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart' as drift;
import 'package:drift/native.dart';
import 'package:fibonanci_app/core/native_bridge/notification_bridge.dart';
import 'package:fibonanci_app/core/smart_input/local_llm_model_manager.dart';
import 'package:fibonanci_app/core/smart_input/local_llm_security.dart';
import 'package:fibonanci_app/core/storage/atomic_json_file.dart';
import 'package:fibonanci_app/data/database/app_database.dart';
import 'package:fibonanci_app/data/repositories/finance_repository.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late AppDatabase db;
  late DriftFinanceRepository repo;
  late Directory tmpDir;
  late File inboxFile;

  setUp(() async {
    tmpDir = await Directory.systemTemp.createTemp('fibonanci_hp_');
    inboxFile = File(p.join(tmpDir.path, 'inbox.json'));
    NotificationInbox.setStorageFile(inboxFile);
    NotificationInbox.clearPendingNotifications();
    await AtomicJsonFile.flushPendingForTest();
    db = AppDatabase(NativeDatabase.memory());
    repo = DriftFinanceRepository(db);
    await db.getProfiles();
  });

  tearDown(() async {
    await AtomicJsonFile.flushPendingForTest();
    NotificationInbox.setStorageFile(null);
    await db.close();
    if (await tmpDir.exists()) await tmpDir.delete(recursive: true);
  });

  test('NotificationInbox keeps unloaded on corrupt JSON, recovers, skips non-map entries, persists atomically', () async {
    await inboxFile.writeAsString('{"not":"a-list"}');
    await NotificationInbox.init();
    expect(NotificationInbox.lastError, 'corrupt_inbox_json');

    await inboxFile.writeAsString(jsonEncode([
      'garbage',
      {
        'transactionId': 'tx-1',
        'package': 'com.bca',
        'title': 'BCA',
        'text': 'Transfer Rp 20.000',
        'timestamp': 1700000000000,
      },
    ]));
    await Future.wait([NotificationInbox.init(), NotificationInbox.init()]);
    expect(NotificationInbox.lastError, isNull);
    expect(NotificationInbox.pendingCount, 1);

    NotificationInbox.addPending({
      'transactionId': 'tx-2',
      'package': 'com.jago',
      'title': 'Jago',
      'text': 'Bayar Rp 15.000',
      'timestamp': 1700000001000,
    });
    await AtomicJsonFile.flushPendingForTest();
    final disk = jsonDecode(await inboxFile.readAsString()) as List<dynamic>;
    expect(disk.length, 2);
  });

  test('NotificationInboxActions rejects invalid/mismatched draft category without dropping card and rejects atomically', () async {
    final now = DateTime.now().toUtc();
    await db.into(db.wallets).insert(WalletsCompanion.insert(
      id: 'w_hp', name: 'BCA HP', type: 'bank', colorHex: const drift.Value('#FFFFFF'), iconName: const drift.Value('account_balance'),
      balance: const drift.Value(500000.0), profileId: const drift.Value('default_profile_1'),
      createdAt: now, updatedAt: now,
    ));
    await db.into(db.categories).insert(CategoriesCompanion.insert(
      id: 'cat_exp', name: 'Makan', type: 'expense', iconName: const drift.Value('restaurant'), colorHex: const drift.Value('#FFFFFF'),
      createdAt: now, updatedAt: now,
    ));
    await db.into(db.categories).insert(CategoriesCompanion.insert(
      id: 'cat_inc', name: 'Gaji', type: 'income', iconName: const drift.Value('payments'), colorHex: const drift.Value('#FFFFFF'),
      createdAt: now, updatedAt: now,
    ));

    final missingCatDraft = <String, dynamic>{
      'isDraft': true,
      'queueId': 'q-missing',
      'package': 'com.bca',
      'text': 'Transfer Kopi Rp 25.000',
      'walletId': 'w_hp',
      'type': 'expense',
      'amount': 25000.0,
      'counterparty': 'Kopi',
      'timestamp': now.millisecondsSinceEpoch,
    };
    NotificationInbox.addPending(missingCatDraft);
    expect(await NotificationBridge.confirmNotification(missingCatDraft, db: db), isFalse);
    expect(NotificationInbox.pendingCount, 1);

    final wrongTypeDraft = Map<String, dynamic>.from(missingCatDraft)
      ..['queueId'] = 'q-wrong'
      ..['text'] = 'Transfer Roti Rp 25.000'
      ..['categoryId'] = 'cat_inc';
    NotificationInbox.addPending(wrongTypeDraft);
    expect(await NotificationBridge.confirmNotification(wrongTypeDraft, db: db), isFalse);
    expect(NotificationInbox.pendingCount, 2);

    final validDraft = Map<String, dynamic>.from(missingCatDraft)
      ..['queueId'] = 'q-ok'
      ..['text'] = 'Transfer Makan Rp 25.000'
      ..['categoryId'] = 'cat_exp';
    NotificationInbox.addPending(validDraft);
    expect(await NotificationBridge.confirmNotification(validDraft, db: db), isTrue);
    expect(NotificationInbox.pendingCount, 2);
    final walletAfter = await (db.select(db.wallets)..where((w) => w.id.equals('w_hp'))).getSingle();
    expect(walletAfter.balance, 475000.0);

    // Log a newer tx then reject an older tx carrying a stale balanceBeforeSnapshot.
    await db.logTransactionWithBalanceMutation(
      tx: TransactionsCompanion.insert(
        id: 'tx_old', walletId: 'w_hp', categoryId: 'cat_exp', amount: 10000.0, type: 'expense',
        profileId: const drift.Value('default_profile_1'),
        transactionDate: now.subtract(const Duration(minutes: 5)), createdAt: now, updatedAt: now,
      ),
    );
    await db.logTransactionWithBalanceMutation(
      tx: TransactionsCompanion.insert(
        id: 'tx_new', walletId: 'w_hp', categoryId: 'cat_exp', amount: 5000.0, type: 'expense',
        profileId: const drift.Value('default_profile_1'),
        transactionDate: now.add(const Duration(minutes: 5)), createdAt: now, updatedAt: now,
      ),
    );
    await NotificationBridge.rejectNotification({
      'transactionId': 'tx_old',
      'balanceBeforeSnapshot': 999999.0,
    }, db);
    final walletAfterReject = await (db.select(db.wallets)..where((w) => w.id.equals('w_hp'))).getSingle();
    expect(walletAfterReject.balance, 470000.0); // 475k - 10k - 5k + 10k (not overwritten to 999999)
  });

  test('unbounded transaction queries return all rows past 5000 without silent truncation', () async {
    final now = DateTime.now().toUtc();
    await db.into(db.wallets).insert(WalletsCompanion.insert(
      id: 'w_bulk', name: 'Bulk', type: 'bank', colorHex: const drift.Value('#FFFFFF'), iconName: const drift.Value('account_balance'),
      balance: const drift.Value(10000000.0), profileId: const drift.Value('default_profile_1'),
      createdAt: now, updatedAt: now,
    ));
    await db.into(db.categories).insert(CategoriesCompanion.insert(
      id: 'cat_bulk', name: 'Makan', type: 'expense', iconName: const drift.Value('restaurant'), colorHex: const drift.Value('#FFFFFF'),
      createdAt: now, updatedAt: now,
    ));
    const total = 5005;
    await db.batch((batch) {
      for (var i = 0; i < total; i++) {
        batch.insert(
          db.transactions,
          TransactionsCompanion.insert(
            id: 'bulk_$i',
            walletId: 'w_bulk',
            categoryId: 'cat_bulk',
            amount: 1000.0,
            type: 'expense',
            profileId: const drift.Value('default_profile_1'),
            transactionDate: now.subtract(Duration(seconds: i)),
            createdAt: now,
            updatedAt: now,
          ),
        );
      }
    });

    final capped = await repo.getTransactions(profileId: 'default_profile_1', limit: FinanceRepository.defaultTransactionLimit);
    final full = await repo.getTransactions(profileId: 'default_profile_1', limit: null);
    final streamed = await repo.watchRecentTransactions(profileId: 'default_profile_1', limit: null).first;

    expect(capped.length, 5000);
    expect(full.length, total);
    expect(streamed.length, total);
  });

  test('LocalLlmModelManager presets pin valid 64-hex SHA-256 digests', () {
    for (final preset in LocalLlmModelManager.presets) {
      expect(preset.expectedSha256, isNotNull, reason: preset.id);
      expect(LocalLlmSecurity.isValidSha256(preset.expectedSha256!), isTrue, reason: preset.id);
    }
  });
}
