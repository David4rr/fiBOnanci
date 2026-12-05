import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:fibonanci_app/core/native_bridge/notification_bridge.dart';
import 'package:fibonanci_app/core/notification_parser/notification_parser.dart';
import 'package:fibonanci_app/data/database/app_database.dart';
import 'package:fibonanci_app/data/repositories/finance_repository.dart';

void main() {
  group('Gmail Bank Notification & Cross-Channel Deduplication', () {
    test('parses Livin Mandiri and BCA receipts from Gmail package', () {
      final livin = NotificationParser.parse(
        packageName: 'com.google.android.gm',
        title: "Resi Transaksi Livin' by Mandiri",
        body: "Transaksi Livin' QRIS sebesar Rp 45.000 di Kopi Kenangan berhasil.",
      );
      expect(livin, isNotNull);
      expect(livin!.amount, 45000);
      expect(livin.type, 'expense');

      final bca = NotificationParser.parse(
        packageName: 'com.google.android.gm',
        title: 'myBCA: Bukti Transaksi',
        body: 'Transfer keluar sebesar Rp 150.000 ke Budi Santoso berhasil.',
      );
      expect(bca, isNotNull);
      expect(bca!.amount, 150000);
      expect(bca.type, 'expense');
    });

    test('drops non-bank personal Gmail notifications even with Rp amounts', () {
      final personal = NotificationParser.parse(
        packageName: 'com.google.android.gm',
        title: 'Patungan makan siang',
        body: 'Tolong transfer Rp 50.000 nanti sore ya.',
      );
      expect(personal, isNull);
    });

    test('deduplicates Livin push notification and Gmail receipt for same tx', () async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);

      final repo = DriftFinanceRepository(db);
      final initialWallets = await repo.getWallets();
      final mandiriBefore = initialWallets.firstWhere((w) => w.name == 'Livin Mandiri');
      final ts1 = DateTime.utc(2026, 12, 5, 10, 0, 0);
      final ts2 = DateTime.utc(2026, 12, 5, 10, 1, 20);

      await NotificationBridge.handleRawNotification({
        'package': 'com.bankmandiri.livin',
        'title': "Livin' by Mandiri",
        'text': "Transaksi Livin' QRIS sebesar Rp 75.000 di Warung Mbak berhasil.",
        'timestamp': ts1.millisecondsSinceEpoch,
      }, db);

      await NotificationBridge.handleRawNotification({
        'package': 'com.google.android.gm',
        'title': "Resi Transaksi Livin' by Mandiri",
        'text': 'Pembayaran QRIS sebesar Rp 75.000 ke WARUNG MBAK berhasil.',
        'timestamp': ts2.millisecondsSinceEpoch,
      }, db);

      final txs = (await db.select(db.transactions).get()).where((t) => t.amount == 75000).toList();
      expect(txs.length, 1);

      final wallets = await db.select(db.wallets).get();
      final mandiriAfter = wallets.firstWhere((w) => w.id == mandiriBefore.id);
      expect(mandiriAfter.balance, mandiriBefore.balance - 75000);
    });

    test('deduplicates concurrent GoPay topup and PLN payment bursts', () async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);

      final repo = DriftFinanceRepository(db);
      await repo.addWallet(name: 'GoPay', type: 'ewallet', initialBalance: 100000, colorHex: '#00AA13', iconName: 'gopay');
      final ts = DateTime.utc(2026, 12, 5, 13, 0, 0);

      // Concurrent duplicate GoPay top-up notifications (Gojek + GoPay apps)
      await Future.wait([
        NotificationBridge.handleRawNotification({
          'package': 'com.gojek.app',
          'title': 'GoPay',
          'text': 'Top up saldo GoPay sebesar Rp 200.000 dari Bank Mandiri berhasil.',
          'timestamp': ts.millisecondsSinceEpoch,
        }, db),
        NotificationBridge.handleRawNotification({
          'package': 'com.gojek.gopay',
          'title': 'GoPay',
          'text': 'Kamu menerima saldo Rp 200.000 dari Livin Mandiri.',
          'timestamp': ts.add(const Duration(seconds: 2)).millisecondsSinceEpoch,
        }, db),
      ]);

      // Concurrent duplicate PLN payment notifications
      await Future.wait([
        NotificationBridge.handleRawNotification({
          'package': 'com.gojek.app',
          'title': 'GoPay',
          'text': 'Pembayaran Rp 50.000 ke PLN Mobile berhasil.',
          'timestamp': ts.add(const Duration(seconds: 30)).millisecondsSinceEpoch,
        }, db),
        NotificationBridge.handleRawNotification({
          'package': 'com.gojek.gopay',
          'title': 'Transaksi GoPay',
          'text': 'Pembayaran QRIS Rp 50.000 di PLN berhasil.',
          'timestamp': ts.add(const Duration(seconds: 31)).millisecondsSinceEpoch,
        }, db),
      ]);

      final txs = await db.select(db.transactions).get();
      expect(txs.where((t) => t.amount == 200000).length, 1);
      expect(txs.where((t) => t.amount == 50000).length, 1);

      final gopay = (await db.select(db.wallets).get()).firstWhere((w) => w.name == 'GoPay');
      expect(gopay.balance, 250000);
    });
  });
}
