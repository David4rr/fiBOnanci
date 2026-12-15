import 'package:drift/drift.dart' as drift;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'package:fibonanci_app/core/native_bridge/notification_bridge.dart';
import 'package:fibonanci_app/data/database/app_database.dart';
import 'package:fibonanci_app/data/repositories/finance_repository.dart';

void main() {
  setUpAll(() async {
    await initializeDateFormatting('id_ID', null);
  });

  group('Subscription + Notification Deduplication Tests', () {
    late AppDatabase db;
    late DriftFinanceRepository repo;

    setUp(() {
      db = AppDatabase(NativeDatabase.memory());
      repo = DriftFinanceRepository(db);
    });

    tearDown(() async {
      NotificationBridge.clearPendingNotifications();
      await db.close();
    });

    test('markSubscriptionAsPaid links matching notification_auto tx instead of double-charging SeaBank', () async {
      await db.delete(db.notificationRules).go();
      await db.delete(db.wallets).go();

      await repo.addWallet(
        name: 'SeaBank',
        type: 'bank',
        initialBalance: 1000000.0,
        colorHex: '#FF5722',
        iconName: 'landmark',
        boundPackageName: 'com.seabank.id',
      );
      final seabank = (await repo.getWallets()).single;
      final cat = (await (db.select(db.categories)..where((c) => c.type.equals('expense'))).get()).first;
      final now = DateTime.now();

      await db.into(db.subscriptions).insert(SubscriptionsCompanion(
        id: const drift.Value('sub-spinjam'),
        profileId: drift.Value(seabank.profileId),
        walletId: drift.Value(seabank.id),
        categoryId: drift.Value(cat.id),
        title: const drift.Value('SPinjam'),
        cost: const drift.Value(250000.0),
        billingCycle: const drift.Value('monthly'),
        dueDay: drift.Value(now.day),
        nextDueDate: drift.Value(DateTime(now.year, now.month, now.day)),
        isInstallment: const drift.Value(true),
        totalCycles: const drift.Value(6),
        paidCycles: const drift.Value(0),
        createdAt: drift.Value(now.toUtc()),
        updatedAt: drift.Value(now.toUtc()),
      ));

      // 1. SeaBank push notification arrives after user pays SPinjam
      await NotificationBridge.handleRawNotification(
        {
          'package': 'com.seabank.id',
          'title': 'SeaBank',
          'text': 'Kamu telah melakukan transfer virtual account sebesar Rp250.000 kepada SPinjam pada 02 Des 2026 19:00 WIB',
          'timestamp': now.millisecondsSinceEpoch,
        },
        db,
      );

      var updatedWallet = (await repo.getWallets()).single;
      expect(updatedWallet.balance, 750000.0);

      // 2. User marks SPinjam as paid in Tagihan & Cicilan
      await repo.markSubscriptionAsPaid('sub-spinjam');

      final txs = await (db.select(db.transactions)..where((t) => t.isDeleted.equals(false))).get();
      expect(txs.length, 1);
      expect(txs.single.externalRef, 'sub_sub-spinjam');

      updatedWallet = (await repo.getWallets()).single;
      expect(updatedWallet.balance, 750000.0);

      final sub = await (db.select(db.subscriptions)..where((s) => s.id.equals('sub-spinjam'))).getSingle();
      expect(sub.paidCycles, 1);
      expect(sub.lastPaidDate, isNotNull);
    });

    test('markSubscriptionAsPaid links explicit existingTransactionId even if notification notes are generic', () async {
      await db.delete(db.notificationRules).go();
      await db.delete(db.wallets).go();

      await repo.addWallet(
        name: 'SeaBank',
        type: 'bank',
        initialBalance: 1000000.0,
        colorHex: '#FF5722',
        iconName: 'landmark',
        boundPackageName: 'com.seabank.id',
      );
      final seabank = (await repo.getWallets()).single;
      final cat = (await (db.select(db.categories)..where((c) => c.type.equals('expense'))).get()).first;
      final now = DateTime.now();

      await db.into(db.subscriptions).insert(SubscriptionsCompanion(
        id: const drift.Value('sub-spinjam-2'),
        profileId: drift.Value(seabank.profileId),
        walletId: drift.Value(seabank.id),
        categoryId: drift.Value(cat.id),
        title: const drift.Value('SPinjam'),
        cost: const drift.Value(300000.0),
        billingCycle: const drift.Value('monthly'),
        dueDay: drift.Value(now.day),
        nextDueDate: drift.Value(DateTime(now.year, now.month, now.day)),
        createdAt: drift.Value(now.toUtc()),
        updatedAt: drift.Value(now.toUtc()),
      ));

      await NotificationBridge.handleRawNotification(
        {
          'package': 'com.seabank.id',
          'title': 'SeaBank',
          'text': 'Pembayaran QRIS sebesar Rp300.000 kepada Merchant VA berhasil.',
          'timestamp': now.millisecondsSinceEpoch,
        },
        db,
      );

      final notifTx = (await (db.select(db.transactions)..where((t) => t.isDeleted.equals(false))).get()).single;
      await repo.markSubscriptionAsPaid('sub-spinjam-2', existingTransactionId: notifTx.id);

      final txs = await (db.select(db.transactions)..where((t) => t.isDeleted.equals(false))).get();
      expect(txs.length, 1);
      expect(txs.single.externalRef, 'sub_sub-spinjam-2');

      final updatedWallet = (await repo.getWallets()).single;
      expect(updatedWallet.balance, 700000.0);
    });

    test('Two 100k expenses on same wallet with different counterparties are NOT falsely deduplicated', () async {
      await db.delete(db.notificationRules).go();
      await db.delete(db.wallets).go();

      await repo.addWallet(
        name: 'SeaBank',
        type: 'bank',
        initialBalance: 500000.0,
        colorHex: '#FF5722',
        iconName: 'landmark',
        boundPackageName: 'com.seabank.id',
      );
      final seabank = (await repo.getWallets()).single;
      final cat = (await (db.select(db.categories)..where((c) => c.type.equals('expense'))).get()).first;
      final now = DateTime.now();

      await db.into(db.subscriptions).insert(SubscriptionsCompanion(
        id: const drift.Value('sub-spotify'),
        profileId: drift.Value(seabank.profileId),
        walletId: drift.Value(seabank.id),
        categoryId: drift.Value(cat.id),
        title: const drift.Value('Spotify'),
        cost: const drift.Value(100000.0),
        billingCycle: const drift.Value('monthly'),
        dueDay: drift.Value(now.day),
        nextDueDate: drift.Value(DateTime(now.year, now.month, now.day)),
        createdAt: drift.Value(now.toUtc()),
        updatedAt: drift.Value(now.toUtc()),
      ));

      // 1. Unrelated 100k QRIS expense at Warung arrives via SeaBank notification
      await NotificationBridge.handleRawNotification(
        {
          'package': 'com.seabank.id',
          'title': 'SeaBank',
          'text': 'Pembayaran QRIS sebesar Rp100.000 kepada Warung Kopi berhasil.',
          'timestamp': now.millisecondsSinceEpoch,
        },
        db,
      );

      // 2. User pays Spotify 100k in Tagihan & Cicilan (without linking Warung Kopi)
      await repo.markSubscriptionAsPaid('sub-spotify');

      // Both 100k expenses must exist, balance = 500k - 100k - 100k = 300k
      final txs = await (db.select(db.transactions)..where((t) => t.isDeleted.equals(false))).get();
      expect(txs.length, 2);
      final updatedWallet = (await repo.getWallets()).single;
      expect(updatedWallet.balance, 300000.0);
    });

    test('Two subscriptions with identical 100k cost do not steal each other linked notification tx', () async {
      await db.delete(db.notificationRules).go();
      await db.delete(db.wallets).go();

      await repo.addWallet(
        name: 'SeaBank',
        type: 'bank',
        initialBalance: 500000.0,
        colorHex: '#FF5722',
        iconName: 'landmark',
        boundPackageName: 'com.seabank.id',
      );
      final seabank = (await repo.getWallets()).single;
      final cat = (await (db.select(db.categories)..where((c) => c.type.equals('expense'))).get()).first;
      final now = DateTime.now();

      for (final id in ['sub-a', 'sub-b']) {
        await db.into(db.subscriptions).insert(SubscriptionsCompanion(
          id: drift.Value(id),
          profileId: drift.Value(seabank.profileId),
          walletId: drift.Value(seabank.id),
          categoryId: drift.Value(cat.id),
          title: const drift.Value('SPinjam'),
          cost: const drift.Value(100000.0),
          billingCycle: const drift.Value('monthly'),
          dueDay: drift.Value(now.day),
          nextDueDate: drift.Value(DateTime(now.year, now.month, now.day)),
          createdAt: drift.Value(now.toUtc()),
          updatedAt: drift.Value(now.toUtc()),
        ));
      }

      // Single 100k SPinjam notification arrives
      await NotificationBridge.handleRawNotification(
        {
          'package': 'com.seabank.id',
          'title': 'SeaBank',
          'text': 'Kamu telah melakukan transfer virtual account sebesar Rp100.000 kepada SPinjam pada 02 Des 2026 19:00 WIB',
          'timestamp': now.millisecondsSinceEpoch,
        },
        db,
      );

      // First bill links to the notification tx; second bill must create its own 100k expense
      await repo.markSubscriptionAsPaid('sub-a');
      await repo.markSubscriptionAsPaid('sub-b');

      final txs = await (db.select(db.transactions)..where((t) => t.isDeleted.equals(false))).get();
      expect(txs.length, 2);
      expect(txs.where((t) => t.externalRef == 'sub_sub-a').length, 1);
      expect(txs.where((t) => t.externalRef == 'sub_sub-b').length, 1);

      final updatedWallet = (await repo.getWallets()).single;
      expect(updatedWallet.balance, 300000.0);
    });

    test('Last month notification_auto 100k tx is NOT linked to current month subscription payment', () async {
      await db.delete(db.notificationRules).go();
      await db.delete(db.wallets).go();

      await repo.addWallet(
        name: 'SeaBank',
        type: 'bank',
        initialBalance: 500000.0,
        colorHex: '#FF5722',
        iconName: 'landmark',
        boundPackageName: 'com.seabank.id',
      );
      final seabank = (await repo.getWallets()).single;
      final cat = (await (db.select(db.categories)..where((c) => c.type.equals('expense'))).get()).first;
      final now = DateTime.now();
      final lastMonth = DateTime(now.year, now.month - 1, 15);

      await db.into(db.subscriptions).insert(SubscriptionsCompanion(
        id: const drift.Value('sub-spinjam-month'),
        profileId: drift.Value(seabank.profileId),
        walletId: drift.Value(seabank.id),
        categoryId: drift.Value(cat.id),
        title: const drift.Value('SPinjam'),
        cost: const drift.Value(100000.0),
        billingCycle: const drift.Value('monthly'),
        dueDay: drift.Value(now.day),
        nextDueDate: drift.Value(DateTime(now.year, now.month, now.day)),
        createdAt: drift.Value(now.toUtc()),
        updatedAt: drift.Value(now.toUtc()),
      ));

      await NotificationBridge.handleRawNotification(
        {
          'package': 'com.seabank.id',
          'title': 'SeaBank',
          'text': 'Kamu telah melakukan transfer virtual account sebesar Rp100.000 kepada SPinjam pada 15 Nov 2026 10:00 WIB',
          'timestamp': lastMonth.millisecondsSinceEpoch,
        },
        db,
      );

      await repo.markSubscriptionAsPaid('sub-spinjam-month');

      final txs = await (db.select(db.transactions)..where((t) => t.isDeleted.equals(false))).get();
      expect(txs.length, 2);
      final updatedWallet = (await repo.getWallets()).single;
      expect(updatedWallet.balance, 300000.0);
    });

    test('Pressing Pay first then receiving bank notification within 30 min drops duplicate notification', () async {
      await db.delete(db.notificationRules).go();
      await db.delete(db.wallets).go();

      await repo.addWallet(
        name: 'SeaBank',
        type: 'bank',
        initialBalance: 1000000.0,
        colorHex: '#FF5722',
        iconName: 'landmark',
        boundPackageName: 'com.seabank.id',
      );
      final seabank = (await repo.getWallets()).single;
      final cat = (await (db.select(db.categories)..where((c) => c.type.equals('expense'))).get()).first;
      final now = DateTime.now();

      await db.into(db.subscriptions).insert(SubscriptionsCompanion(
        id: const drift.Value('sub-pay-first'),
        profileId: drift.Value(seabank.profileId),
        walletId: drift.Value(seabank.id),
        categoryId: drift.Value(cat.id),
        title: const drift.Value('IndiHome'),
        cost: const drift.Value(350000.0),
        billingCycle: const drift.Value('monthly'),
        dueDay: drift.Value(now.day),
        nextDueDate: drift.Value(DateTime(now.year, now.month, now.day)),
        createdAt: drift.Value(now.toUtc()),
        updatedAt: drift.Value(now.toUtc()),
      ));

      // 1. User presses Bayar in fiBOnanci first
      await repo.markSubscriptionAsPaid('sub-pay-first', paymentDate: now);

      // 2. 5 minutes later, bank notification arrives (even with generic VA counterparty)
      await NotificationBridge.handleRawNotification(
        {
          'package': 'com.seabank.id',
          'title': 'SeaBank',
          'text': 'Pembayaran QRIS sebesar Rp350.000 kepada Merchant VA berhasil.',
          'timestamp': now.add(const Duration(minutes: 5)).millisecondsSinceEpoch,
        },
        db,
      );

      final txs = await (db.select(db.transactions)..where((t) => t.isDeleted.equals(false))).get();
      expect(txs.length, 1);
      expect(txs.single.source, 'subscription_recurring');
      final updatedWallet = (await repo.getWallets()).single;
      expect(updatedWallet.balance, 650000.0);
    });

    test('Pressing Pay first then receiving matching title notification 3 hours later drops duplicate', () async {
      await db.delete(db.notificationRules).go();
      await db.delete(db.wallets).go();

      await repo.addWallet(
        name: 'SeaBank',
        type: 'bank',
        initialBalance: 1000000.0,
        colorHex: '#FF5722',
        iconName: 'landmark',
        boundPackageName: 'com.seabank.id',
      );
      final seabank = (await repo.getWallets()).single;
      final cat = (await (db.select(db.categories)..where((c) => c.type.equals('expense'))).get()).first;
      final now = DateTime.now();

      await db.into(db.subscriptions).insert(SubscriptionsCompanion(
        id: const drift.Value('sub-pay-first-3h'),
        profileId: drift.Value(seabank.profileId),
        walletId: drift.Value(seabank.id),
        categoryId: drift.Value(cat.id),
        title: const drift.Value('SPinjam'),
        cost: const drift.Value(200000.0),
        billingCycle: const drift.Value('monthly'),
        dueDay: drift.Value(now.day),
        nextDueDate: drift.Value(DateTime(now.year, now.month, now.day)),
        createdAt: drift.Value(now.toUtc()),
        updatedAt: drift.Value(now.toUtc()),
      ));

      await repo.markSubscriptionAsPaid('sub-pay-first-3h', paymentDate: now);

      await NotificationBridge.handleRawNotification(
        {
          'package': 'com.seabank.id',
          'title': 'SeaBank',
          'text': 'Kamu telah melakukan transfer virtual account sebesar Rp200.000 kepada SPinjam berhasil.',
          'timestamp': now.add(const Duration(hours: 3)).millisecondsSinceEpoch,
        },
        db,
      );

      final txs = await (db.select(db.transactions)..where((t) => t.isDeleted.equals(false))).get();
      expect(txs.length, 1);
      final updatedWallet = (await repo.getWallets()).single;
      expect(updatedWallet.balance, 800000.0);
    });

    test('Pressing Pay for Spotify 100k then receiving unrelated Warung Kopi 100k notif 2 hours later keeps both', () async {
      await db.delete(db.notificationRules).go();
      await db.delete(db.wallets).go();

      await repo.addWallet(
        name: 'SeaBank',
        type: 'bank',
        initialBalance: 500000.0,
        colorHex: '#FF5722',
        iconName: 'landmark',
        boundPackageName: 'com.seabank.id',
      );
      final seabank = (await repo.getWallets()).single;
      final cat = (await (db.select(db.categories)..where((c) => c.type.equals('expense'))).get()).first;
      final now = DateTime.now();

      await db.into(db.subscriptions).insert(SubscriptionsCompanion(
        id: const drift.Value('sub-spotify-first'),
        profileId: drift.Value(seabank.profileId),
        walletId: drift.Value(seabank.id),
        categoryId: drift.Value(cat.id),
        title: const drift.Value('Spotify'),
        cost: const drift.Value(100000.0),
        billingCycle: const drift.Value('monthly'),
        dueDay: drift.Value(now.day),
        nextDueDate: drift.Value(DateTime(now.year, now.month, now.day)),
        createdAt: drift.Value(now.toUtc()),
        updatedAt: drift.Value(now.toUtc()),
      ));

      await repo.markSubscriptionAsPaid('sub-spotify-first', paymentDate: now);

      await NotificationBridge.handleRawNotification(
        {
          'package': 'com.seabank.id',
          'title': 'SeaBank',
          'text': 'Pembayaran QRIS sebesar Rp100.000 kepada Warung Kopi berhasil.',
          'timestamp': now.add(const Duration(hours: 2)).millisecondsSinceEpoch,
        },
        db,
      );

      final txs = await (db.select(db.transactions)..where((t) => t.isDeleted.equals(false))).get();
      expect(txs.length, 2);
      final updatedWallet = (await repo.getWallets()).single;
      expect(updatedWallet.balance, 300000.0);
    });
  });
}
