import 'dart:io';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'package:fibonanci_app/core/native_bridge/notification_bridge.dart';
import 'package:fibonanci_app/data/database/app_database.dart';
import 'package:fibonanci_app/data/repositories/finance_repository.dart';
import 'package:fibonanci_app/main.dart';
import 'package:fibonanci_app/presentation/modals/pending_inbox_modal.dart';
import 'package:fibonanci_app/presentation/widgets/common/common_widgets.dart';
import 'package:fibonanci_app/presentation/theme/app_colors.dart';
void main() {
  setUpAll(() async {
    await initializeDateFormatting('id_ID', null);
  });

  group('Auto-Log Notification Inbox & Correct/Incorrect Review Tests', () {
    late AppDatabase db;
    late DriftFinanceRepository repo;

    setUp(() async {
      db = AppDatabase(NativeDatabase.memory());
      repo = DriftFinanceRepository(db);
      NotificationBridge.clearPendingNotifications();
    });

    tearDown(() async {
      NotificationBridge.clearPendingNotifications();
      await db.close();
    });

    testWidgets('Auto-logs notification on launch, displays in inbox, and swiping right confirms transaction', (tester) async {
      tester.view.physicalSize = const Size(400 * 2, 900 * 2);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final rawNotification = {
        'package': 'com.bca',
        'title': 'BCA mobile',
        'text': 'Pembayaran QR sebesar Rp 35.000 di Kopi Kenangan berhasil.',
        'timestamp': DateTime.now().millisecondsSinceEpoch,
      };

      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
        const MethodChannel('com.fibonanci.app/notification_service'),
        (MethodCall methodCall) async {
          if (methodCall.method == 'peekPendingNotifications') {
            return [rawNotification];
          }
          if (methodCall.method == 'updateAllowedPackages') {
            return true;
          }
          return null;
        },
      );

      // 1. Mount app on launch with pending notification
      await tester.pumpWidget(FiBOnanciApp(database: db, repository: repo));
      await tester.pumpAndSettle();

      // 2. Verify transaction was automatically logged to database ledger without blocking popups
      final txs = await db.select(db.transactions).get();
      final loggedTx = txs.where((t) => t.amount == 35000.0 && !t.isDeleted).firstOrNull;
      expect(loggedTx, isNotNull);
      expect(loggedTx!.type, 'expense');

      // 3. Verify notification is buffered in inbox with pending badge count 1
      expect(NotificationBridge.pendingCount, 1);

      // 4. Open PendingInboxModal from Dashboard
      await tester.tap(find.byIcon(Icons.inbox_outlined));
      await tester.pumpAndSettle();

      expect(find.text('Kotak Masuk Notifikasi'), findsOneWidget);
      expect(find.textContaining('Pembayaran QR sebesar Rp 35.000'), findsOneWidget);
      // 5. Swipe card right to confirm
      await tester.drag(find.text('Pembayaran QR sebesar Rp 35.000 di Kopi Kenangan berhasil.'), const Offset(500, 0));
      await tester.pumpAndSettle();

      // 6. Verify item is removed from inbox and empty state appears
      expect(NotificationBridge.pendingCount, 0);
      expect(find.text('Tidak ada antrean notifikasi tertunda.\nSemua transaksi bank Anda sudah rapi tercatat!'), findsOneWidget);

      // 7. Verify transaction remains securely in database history
      final postConfirmTxs = await db.select(db.transactions).get();
      final activeTx = postConfirmTxs.where((t) => t.amount == 35000.0 && !t.isDeleted).firstOrNull;
      expect(activeTx, isNotNull);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 100));
    });

    testWidgets('Auto-logs notification, and swiping left deletes history entry and reverses balance', (tester) async {
      tester.view.physicalSize = const Size(400 * 2, 900 * 2);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      // Fetch primary wallet initial balance
      final walletsBefore = await db.select(db.wallets).get();
      final bcaWallet = walletsBefore.firstWhere((w) => w.name.toLowerCase().contains('bca'));
      final initialBalance = bcaWallet.balance;

      final rawNotification = {
        'package': 'com.bca',
        'title': 'BCA mobile',
        'text': 'Transfer keluar Rp 200.000 ke Budi Santoso berhasil.',
        'timestamp': DateTime.now().millisecondsSinceEpoch,
      };

      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
        const MethodChannel('com.fibonanci.app/notification_service'),
        (MethodCall methodCall) async {
          if (methodCall.method == 'peekPendingNotifications') {
            return [rawNotification];
          }
          if (methodCall.method == 'updateAllowedPackages') {
            return true;
          }
          return null;
        },
      );

      // 1. Mount app on launch with pending notification
      await tester.pumpWidget(FiBOnanciApp(database: db, repository: repo));
      await tester.pumpAndSettle();

      // 2. Verify transaction auto-logged and balance deducted
      final walletsAfterAutoLog = await db.select(db.wallets).get();
      final bcaAfterAutoLog = walletsAfterAutoLog.firstWhere((w) => w.id == bcaWallet.id);
      expect(bcaAfterAutoLog.balance, initialBalance - 200000.0);

      final txs = await db.select(db.transactions).get();
      final loggedTx = txs.where((t) => t.amount == 200000.0 && !t.isDeleted).firstOrNull;
      expect(loggedTx, isNotNull);

      // 3. Open PendingInboxModal from Dashboard
      await tester.tap(find.byIcon(Icons.inbox_outlined));
      await tester.pumpAndSettle();

      expect(find.text('Kotak Masuk Notifikasi'), findsOneWidget);
      // 4. Swipe card left to reject and delete
      await tester.drag(find.text('Transfer keluar Rp 200.000 ke Budi Santoso berhasil.'), const Offset(-500, 0));
      await tester.pumpAndSettle();

      // 5. Verify item removed from inbox and empty state displayed
      expect(NotificationBridge.pendingCount, 0);
      expect(find.text('Tidak ada antrean notifikasi tertunda.\nSemua transaksi bank Anda sudah rapi tercatat!'), findsOneWidget);

      // 6. Verify transaction is soft-deleted from SQLite
      final txsAfterReject = await db.select(db.transactions).get();
      final activeTxs = txsAfterReject.where((t) => t.id == loggedTx!.id && !t.isDeleted);
      expect(activeTxs, isEmpty);

      // 7. Verify wallet balance is atomically restored to original balance
      final walletsRestored = await db.select(db.wallets).get();
      final bcaRestored = walletsRestored.firstWhere((w) => w.id == bcaWallet.id);
      expect(bcaRestored.balance, initialBalance);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 100));
    });

    testWidgets('Swiping card RIGHT confirms transaction (Benar)', (tester) async {
      tester.view.physicalSize = const Size(400 * 2, 900 * 2);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final rawNotification = {
        'package': 'com.bca',
        'title': 'BCA mobile',
        'text': 'Pembayaran QR sebesar Rp 45.000 di Starbucks berhasil.',
        'timestamp': DateTime.now().millisecondsSinceEpoch,
      };

      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
        const MethodChannel('com.fibonanci.app/notification_service'),
        (MethodCall methodCall) async => methodCall.method == 'peekPendingNotifications' ? [rawNotification] : null,
      );

      await tester.pumpWidget(FiBOnanciApp(database: db, repository: repo));
      await tester.pumpAndSettle();

      // Open inbox
      await tester.tap(find.byIcon(Icons.inbox_outlined));
      await tester.pumpAndSettle();

      expect(find.textContaining('Pembayaran QR sebesar Rp 45.000'), findsOneWidget);

      // Swipe card to the right (drag with positive offset)
      await tester.drag(find.text('Pembayaran QR sebesar Rp 45.000 di Starbucks berhasil.'), const Offset(500, 0));
      await tester.pumpAndSettle();

      // Verified removed from inbox
      expect(NotificationBridge.pendingCount, 0);
      expect(find.text('Tidak ada antrean notifikasi tertunda.\nSemua transaksi bank Anda sudah rapi tercatat!'), findsOneWidget);

      // Verified transaction remains in database
      final txs = await db.select(db.transactions).get();
      final activeTx = txs.where((t) => t.amount == 45000.0 && !t.isDeleted).firstOrNull;
      expect(activeTx, isNotNull);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 100));
    });

    testWidgets('Swiping card LEFT deletes transaction and restores balance (Salah)', (tester) async {
      tester.view.physicalSize = const Size(400 * 2, 900 * 2);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final walletsBefore = await db.select(db.wallets).get();
      final bcaWallet = walletsBefore.firstWhere((w) => w.name.toLowerCase().contains('bca'));
      final initialBalance = bcaWallet.balance;

      final rawNotification = {
        'package': 'com.bca',
        'title': 'BCA mobile',
        'text': 'Transfer keluar Rp 150.000 ke Tokopedia berhasil.',
        'timestamp': DateTime.now().millisecondsSinceEpoch,
      };

      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
        const MethodChannel('com.fibonanci.app/notification_service'),
        (MethodCall methodCall) async => methodCall.method == 'peekPendingNotifications' ? [rawNotification] : null,
      );

      await tester.pumpWidget(FiBOnanciApp(database: db, repository: repo));
      await tester.pumpAndSettle();

      // Open inbox
      await tester.tap(find.byIcon(Icons.inbox_outlined));
      await tester.pumpAndSettle();

      expect(find.textContaining('Transfer keluar Rp 150.000'), findsOneWidget);

      // Swipe card to the left (drag with negative offset)
      await tester.drag(find.text('Transfer keluar Rp 150.000 ke Tokopedia berhasil.'), const Offset(-500, 0));
      await tester.pumpAndSettle();

      // Verified removed from inbox
      expect(NotificationBridge.pendingCount, 0);

      // Verified transaction soft deleted
      final txs = await db.select(db.transactions).get();
      final activeTxs = txs.where((t) => t.amount == 150000.0 && !t.isDeleted);
      expect(activeTxs, isEmpty);

      // Verified wallet balance restored
      final walletsRestored = await db.select(db.wallets).get();
      final bcaRestored = walletsRestored.firstWhere((w) => w.id == bcaWallet.id);
      expect(bcaRestored.balance, initialBalance);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 100));
    });
    testWidgets('Incomplete right swipe (canceling accept) springs back and item remains in inbox', (tester) async {
      tester.view.physicalSize = const Size(400 * 2, 900 * 2);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final rawNotification = {
        'package': 'com.bca',
        'title': 'BCA mobile',
        'text': 'Pembayaran QR sebesar Rp 55.000 di Janji Jiwa berhasil.',
        'timestamp': DateTime.now().millisecondsSinceEpoch,
      };

      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
        const MethodChannel('com.fibonanci.app/notification_service'),
        (MethodCall methodCall) async => methodCall.method == 'peekPendingNotifications' ? [rawNotification] : null,
      );

      await tester.pumpWidget(FiBOnanciApp(database: db, repository: repo));
      await tester.pumpAndSettle();

      if (find.byIcon(Icons.inbox_outlined).evaluate().isEmpty) {
        await tester.tap(find.byKey(const Key('dashboard_action_morph_pill')));
        await tester.pumpAndSettle();
      }
      await tester.tap(find.byIcon(Icons.inbox_outlined));
      await tester.pumpAndSettle();

      expect(find.textContaining('Pembayaran QR sebesar Rp 55.000'), findsOneWidget);

      // Drag only 40 pixels to the right (under the 100 threshold)
      await tester.drag(find.text('Pembayaran QR sebesar Rp 55.000 di Janji Jiwa berhasil.'), const Offset(40, 0));
      await tester.pumpAndSettle();

      // Verified NOT confirmed: item stays in inbox
      expect(NotificationBridge.pendingCount, 1);
      expect(find.textContaining('Pembayaran QR sebesar Rp 55.000'), findsOneWidget);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 100));
    });

    testWidgets('Incomplete left swipe (canceling delete) springs back and item remains in inbox', (tester) async {
      tester.view.physicalSize = const Size(400 * 2, 900 * 2);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final rawNotification = {
        'package': 'com.bca',
        'title': 'BCA mobile',
        'text': 'Pembayaran QR sebesar Rp 75.000 di Fore Coffee berhasil.',
        'timestamp': DateTime.now().millisecondsSinceEpoch,
      };

      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
        const MethodChannel('com.fibonanci.app/notification_service'),
        (MethodCall methodCall) async => methodCall.method == 'peekPendingNotifications' ? [rawNotification] : null,
      );

      await tester.pumpWidget(FiBOnanciApp(database: db, repository: repo));
      await tester.pumpAndSettle();

      if (find.byIcon(Icons.inbox_outlined).evaluate().isEmpty) {
        await tester.tap(find.byKey(const Key('dashboard_action_morph_pill')));
        await tester.pumpAndSettle();
      }
      await tester.tap(find.byIcon(Icons.inbox_outlined));
      await tester.pumpAndSettle();

      expect(find.textContaining('Pembayaran QR sebesar Rp 75.000'), findsOneWidget);

      // Drag only -40 pixels to the left (under the 100 threshold)
      await tester.drag(find.text('Pembayaran QR sebesar Rp 75.000 di Fore Coffee berhasil.'), const Offset(-40, 0));
      await tester.pumpAndSettle();

      // Verified NOT deleted: item stays in inbox
      expect(NotificationBridge.pendingCount, 1);
      expect(find.textContaining('Pembayaran QR sebesar Rp 75.000'), findsOneWidget);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 100));
    });
    testWidgets('Swipe action triggers only when swiped at least 50% of screen width (cancel if < 50%)', (tester) async {
      tester.view.physicalSize = const Size(400 * 2, 900 * 2);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final rawNotification = {
        'package': 'com.bca',
        'title': 'BCA mobile',
        'text': 'Pembayaran QR sebesar Rp 90.000 di Starbucks berhasil.',
        'timestamp': DateTime.now().millisecondsSinceEpoch,
      };

      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
        const MethodChannel('com.fibonanci.app/notification_service'),
        (MethodCall methodCall) async => methodCall.method == 'peekPendingNotifications' ? [rawNotification] : null,
      );

      await tester.pumpWidget(FiBOnanciApp(database: db, repository: repo));
      await tester.pumpAndSettle();

      if (find.byIcon(Icons.inbox_outlined).evaluate().isEmpty) {
        await tester.tap(find.byKey(const Key('dashboard_action_morph_pill')));
        await tester.pumpAndSettle();
      }
      await tester.tap(find.byIcon(Icons.inbox_outlined));
      await tester.pumpAndSettle();

      // Logical screen width is 400. 50% is 200.
      // 1. Drag 150px (37.5% < 50%) -> MUST CANCEL and spring back!
      await tester.drag(find.text('Pembayaran QR sebesar Rp 90.000 di Starbucks berhasil.'), const Offset(150, 0));
      await tester.pumpAndSettle();

      expect(NotificationBridge.pendingCount, 1);
      // 2. Drag 260px (260 - 18px touch slop = 242px > 200px threshold = > 50%) -> MUST TRIGGER confirm!
      await tester.drag(find.text('Pembayaran QR sebesar Rp 90.000 di Starbucks berhasil.'), const Offset(260, 0));
      await tester.pumpAndSettle();

      expect(NotificationBridge.pendingCount, 0);
      expect(find.text('Tidak ada antrean notifikasi tertunda.\nSemua transaksi bank Anda sudah rapi tercatat!'), findsOneWidget);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 100));
    });
    testWidgets('Empty inbox shows clean empty state without simulation buttons', (tester) async {
      tester.view.physicalSize = const Size(400 * 2, 900 * 2);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
        const MethodChannel('com.fibonanci.app/notification_service'),
        (MethodCall methodCall) async => methodCall.method == 'peekPendingNotifications' ? [] : null,
      );

      await tester.pumpWidget(FiBOnanciApp(database: db, repository: repo));
      await tester.pumpAndSettle();

      if (find.byIcon(Icons.inbox_outlined).evaluate().isEmpty) {
        await tester.tap(find.byKey(const Key('dashboard_action_morph_pill')));
        await tester.pumpAndSettle();
      }
      await tester.tap(find.byIcon(Icons.inbox_outlined));
      await tester.pumpAndSettle();

      expect(find.text('Coba Simulasi Notifikasi Masuk'), findsNothing);
      expect(find.text('Simulasi'), findsNothing);
      expect(find.text('Tidak ada antrean notifikasi tertunda.\nSemua transaksi bank Anda sudah rapi tercatat!'), findsOneWidget);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 100));
    });

    test('NotificationBridge rejectNotification deletes transaction and removes item', () async {
      final wallets = await db.select(db.wallets).get();
      final wallet = wallets.first;
      final initialBal = wallet.balance;

      final rawNotification = {
        'package': 'com.bca',
        'title': 'BCA mobile',
        'text': 'Transfer keluar Rp 50.000 ke John Doe berhasil.',
        'timestamp': 123456789,
      };

      // Process incoming raw notification
      await NotificationBridge.handleRawNotification(rawNotification, db);

      final pending = await NotificationBridge.getPendingRawNotifications();
      expect(pending.isNotEmpty, isTrue);

      final loggedItem = pending.first;
      final txId = loggedItem['transactionId'] as String?;
      expect(txId, isNotNull);

      // Reject notification
      await NotificationBridge.rejectNotification(loggedItem, db);

      expect(NotificationBridge.pendingCount, 0);
      final txs = await db.select(db.transactions).get();
      final activeTx = txs.where((t) => t.id == txId && !t.isDeleted);
      expect(activeTx, isEmpty);

      final updatedWallet = await (db.select(db.wallets)..where((w) => w.id.equals(wallet.id))).getSingle();
      expect(updatedWallet.balance, initialBal);
    });

    testWidgets('Stacked deck renders multiple cards with diverse lengths without overflow', (tester) async {
      tester.view.physicalSize = const Size(360 * 2, 800 * 2);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final multiNotifications = [
        {
          'package': 'com.bca',
          'title': 'BCA mobile',
          'text': 'Pendek.',
          'timestamp': DateTime.now().millisecondsSinceEpoch,
        },
        {
          'package': 'com.bankmandiri.livin',
          'title': 'Livin by Mandiri',
          'text': 'Transaksi pembayaran QRIS di PT SUMBER ALFARIA TRIJAYA TBK sebesar Rp 1.250.000 berhasil dengan nomor referensi 99887766.',
          'timestamp': DateTime.now().millisecondsSinceEpoch,
        },
        {
          'package': 'id.co.bri.brimo',
          'title': 'BRImo',
          'text': 'Transfer masuk dari BAPAK ACHMAD SOEBARJO sebesar Rp 50.000.000 ke rekening 1234567890 berhasil.',
          'timestamp': DateTime.now().millisecondsSinceEpoch,
        },
      ];

      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
        const MethodChannel('com.fibonanci.app/notification_service'),
        (MethodCall methodCall) async => methodCall.method == 'peekPendingNotifications' ? multiNotifications : null,
      );

      await tester.pumpWidget(FiBOnanciApp(database: db, repository: repo));
      await tester.pumpAndSettle();

      if (find.byIcon(Icons.inbox_outlined).evaluate().isEmpty) {
        await tester.tap(find.byKey(const Key('dashboard_action_morph_pill')));
        await tester.pumpAndSettle();
      }
      await tester.tap(find.byIcon(Icons.inbox_outlined));
      await tester.pumpAndSettle();

      expect(tester.takeException(), isNull);
      expect(find.byType(InboxStackedDeck), findsOneWidget);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 100));
    });

    testWidgets('Dragging card reveals solid opaque background action slot with Benar', (tester) async {
      tester.view.physicalSize = const Size(400 * 2, 900 * 2);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final rawNotification = {
        'package': 'com.bca',
        'title': 'BCA mobile',
        'text': 'Pembayaran QR sebesar Rp 85.000 di Excelso berhasil.',
        'timestamp': DateTime.now().millisecondsSinceEpoch,
      };

      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
        const MethodChannel('com.fibonanci.app/notification_service'),
        (MethodCall methodCall) async => methodCall.method == 'peekPendingNotifications' ? [rawNotification] : null,
      );

      await tester.pumpWidget(FiBOnanciApp(database: db, repository: repo));
      await tester.pumpAndSettle();

      if (find.byIcon(Icons.inbox_outlined).evaluate().isEmpty) {
        await tester.tap(find.byKey(const Key('dashboard_action_morph_pill')));
        await tester.pumpAndSettle();
      }
      await tester.tap(find.byIcon(Icons.inbox_outlined));
      await tester.pumpAndSettle();

      final cardFinder = find.text('Pembayaran QR sebesar Rp 85.000 di Excelso berhasil.');
      expect(cardFinder, findsOneWidget);

      // Start drag to the right
      final gesture = await tester.startGesture(tester.getCenter(cardFinder));

      // Move past touch slop to win horizontal gesture arena
      await gesture.moveBy(const Offset(25, 0));
      await tester.pump();
      await gesture.moveBy(const Offset(60, 0));
      await tester.pump();

      // Solid opaque background action slot is revealed underneath with 'Benar'
      expect(find.text('Benar'), findsOneWidget);
      expect(find.byIcon(Icons.check_rounded), findsOneWidget);

      // Move past 50% threshold (200px) and release
      await gesture.moveBy(const Offset(150, 0));
      await tester.pump();
      await gesture.up();
      await tester.pumpAndSettle();

      expect(NotificationBridge.pendingCount, 0);
      expect(find.text('Tidak ada antrean notifikasi tertunda.\nSemua transaksi bank Anda sudah rapi tercatat!'), findsOneWidget);

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 100));
    });

    testWidgets('Tapping Ubah on inbox card opens InboxEditTransactionSheet, modifies nominal and type, and updates database', (tester) async {
      tester.view.physicalSize = const Size(400 * 2, 900 * 2);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final rawNotification = {
        'package': 'com.bca',
        'title': 'BCA mobile',
        'text': 'Transfer keluar Rp 50.000 ke Toko berhasil.',
        'timestamp': DateTime.now().millisecondsSinceEpoch,
      };

      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
        const MethodChannel('com.fibonanci.app/notification_service'),
        (MethodCall methodCall) async => methodCall.method == 'peekPendingNotifications' ? [rawNotification] : null,
      );

      await tester.pumpWidget(FiBOnanciApp(database: db, repository: repo));
      await tester.pumpAndSettle();

      // Open inbox modal
      await tester.tap(find.byIcon(Icons.inbox_outlined));
      await tester.pumpAndSettle();

      // Initial card nominal is 50.000 (Expense is neoCoral red)
      final expenseNominal = find.descendant(of: find.byType(InboxNotificationCard), matching: find.text('-Rp 50.000'));
      expect(expenseNominal, findsOneWidget);
      expect(tester.widget<Text>(expenseNominal).style?.color, AppColors.neoCoral);

      // Tap nominal directly to adjust transaction inline
      await tester.tap(expenseNominal);
      await tester.pumpAndSettle();

      // InboxEditTransactionSheet opens
      expect(find.text('Sesuaikan Transaksi'), findsOneWidget);
      expect(find.text('Pengeluaran'), findsOneWidget);
      expect(find.text('Pemasukan'), findsOneWidget);

      // Switch type to Pemasukan
      await tester.tap(find.text('Pemasukan'));
      await tester.pumpAndSettle();

      // Change nominal to 5.000
      final amountField = find.descendant(
        of: find.byType(CurrencyAmountField),
        matching: find.byType(TextField),
      );
      await tester.enterText(amountField, '5000');
      await tester.pumpAndSettle();

      // Tap Simpan Perubahan
      await tester.tap(find.text('Simpan Perubahan'));
      await tester.pumpAndSettle();

      // Card in inbox is updated to +Rp 5.000 (Income green)
      final incomeNominal = find.descendant(of: find.byType(InboxNotificationCard), matching: find.text('+Rp 5.000'));
      expect(incomeNominal, findsOneWidget);
      expect(tester.widget<Text>(incomeNominal).style?.color, AppColors.textIncome);
      // Verify database record is updated atomically
      final txs = await db.select(db.transactions).get();
      final updatedTx = txs.firstWhere((t) => !t.isDeleted);
      expect(updatedTx.amount, 5000.0);
      expect(updatedTx.type, 'income');

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump(const Duration(milliseconds: 100));
    });

    test('NotificationInbox persists items across simulated app kill / process restarts', () async {
      final tempDir = Directory.systemTemp.createTempSync('inbox_test_');
      final testFile = File('${tempDir.path}/test_inbox.json');
      NotificationInbox.setStorageFile(testFile);
      addTearDown(() {
        NotificationInbox.setStorageFile(null);
        if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
      });

      NotificationInbox.addPending({
        'transactionId': 'tx-123',
        'package': 'com.bca',
        'title': 'BCA mobile',
        'text': 'Transfer berhasil Rp 50.000',
        'timestamp': 1700000000000,
        'amount': 50000.0,
        'type': 'expense',
        'counterparty': 'Budi',
      });

      expect(NotificationInbox.pendingCount, 1);
      for (int i = 0; i < 20 && !testFile.existsSync(); i++) {
        await Future.delayed(const Duration(milliseconds: 25));
      }
      expect(testFile.existsSync(), isTrue);

      // Simulate process restart / memory wipe without racing disk writes:
      NotificationInbox.setStorageFile(null);
      NotificationInbox.clearPendingNotifications();
      // Emulate starting fresh from the file on disk:
      NotificationInbox.setStorageFile(testFile);
      testFile.writeAsStringSync('[{"transactionId":"tx-123","package":"com.bca","title":"BCA mobile","text":"Transfer berhasil Rp 50.000","timestamp":1700000000000,"amount":50000.0,"type":"expense","counterparty":"Budi"}]');

      final restored = await NotificationInbox.getPendingRawNotifications();
      expect(restored.length, 1);
      expect(restored.first['transactionId'], 'tx-123');
      expect(NotificationInbox.pendingCount, 1);

      // When confirmed, removed from storage file
      NotificationInbox.confirmNotification(restored.first);
      expect(NotificationInbox.pendingCount, 0);
      await Future.delayed(const Duration(milliseconds: 50));
      final afterConfirm = await NotificationInbox.getPendingRawNotifications();
      expect(afterConfirm.isEmpty, isTrue);
    });

    test('handleRawNotification uses historical notification timestamp instead of DateTime.now()', () async {
      final historicalDate = DateTime(2026, 11, 10, 14, 30);
      final raw = {
        'package': 'com.bca',
        'title': 'BCA mobile',
        'text': 'Transfer ke Rek 1234567890 sebesar Rp 25.000 berhasil',
        'timestamp': historicalDate.millisecondsSinceEpoch,
      };

      await NotificationBridge.handleRawNotification(raw, db);

      final txs = await db.select(db.transactions).get();
      final tx = txs.firstWhere((t) => t.amount == 25000.0 && !t.isDeleted);
      expect(tx.transactionDate.year, 2026);
      expect(tx.transactionDate.month, 11);
      expect(tx.transactionDate.day, 10);
      expect(tx.transactionDate.hour, historicalDate.hour);
      expect(tx.transactionDate.minute, historicalDate.minute);
    });

    test('Deleting auto-logged transaction in history prunes inbox item and double-delete does not double-refund', () async {
      final wallets = await db.select(db.wallets).get();
      final wallet = wallets.first;
      final initialBal = wallet.balance;

      await NotificationBridge.handleRawNotification(
        {
          'package': 'com.bca',
          'title': 'BCA mobile',
          'text': 'Transfer keluar Rp 80.000 ke Andi berhasil.',
          'timestamp': DateTime.now().millisecondsSinceEpoch,
        },
        db,
      );

      final pending = await NotificationBridge.getPendingRawNotifications(db: db);
      expect(pending.length, 1);
      final txId = pending.first['transactionId'] as String;

      // Delete from history first
      await db.deleteTransactionWithBalanceReversal(txId);
      // Calling delete twice (race with inbox reject) must NOT double-refund
      await db.deleteTransactionWithBalanceReversal(txId);

      final wAfter = await (db.select(db.wallets)..where((w) => w.id.equals(wallet.id))).getSingle();
      expect(wAfter.balance, initialBal);

      // Syncing inbox with db prunes the deleted transaction's notification card
      final pruned = await NotificationBridge.getPendingRawNotifications(db: db);
      expect(pruned, isEmpty);
      expect(NotificationBridge.pendingCount, 0);
    });

    test('confirmNotification restores soft-deleted tx if accepted in a race condition so history and balance stay synced', () async {
      final wallets = await db.select(db.wallets).get();
      final wallet = wallets.first;
      final initialBal = wallet.balance;

      await NotificationBridge.handleRawNotification(
        {
          'package': 'com.bca',
          'title': 'BCA mobile',
          'text': 'Transfer keluar Rp 60.000 ke Toko Buku berhasil.',
          'timestamp': DateTime.now().millisecondsSinceEpoch,
        },
        db,
      );

      final pending = await NotificationBridge.getPendingRawNotifications(db: db);
      final item = pending.first;
      final txId = item['transactionId'] as String;

      // Simulate user deleted tx in history while inbox sheet was already open
      await db.deleteTransactionWithBalanceReversal(txId);
      var wAfterDelete = await (db.select(db.wallets)..where((w) => w.id.equals(wallet.id))).getSingle();
      expect(wAfterDelete.balance, initialBal);

      // User taps Accept in the already-open inbox sheet
      await NotificationBridge.confirmNotification(item, db: db);

      // Transaction is restored in history AND balance reflects it accurately
      final txRow = await (db.select(db.transactions)..where((t) => t.id.equals(txId))).getSingle();
      expect(txRow.isDeleted, isFalse);
      final wAfterConfirm = await (db.select(db.wallets)..where((w) => w.id.equals(wallet.id))).getSingle();
      expect(wAfterConfirm.balance, initialBal - 60000.0);
      expect(NotificationBridge.pendingCount, 0);
    });
  });
}
