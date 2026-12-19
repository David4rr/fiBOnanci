import 'dart:io';
import 'package:drift/drift.dart' as drift hide isNotNull, isNull;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:uuid/uuid.dart';

import 'package:fibonanci_app/bloc/finance/finance_state.dart';
import 'package:fibonanci_app/core/native_bridge/notification_bridge.dart';
import 'package:fibonanci_app/core/native_bridge/notification_deduplicator.dart';
import 'package:fibonanci_app/core/native_bridge/notification_wallet_resolver.dart';
import 'package:fibonanci_app/core/notification_parser/bank_notification_parsers.dart';
import 'package:fibonanci_app/core/notification_parser/notification_parser.dart';
import 'package:fibonanci_app/core/notification_parser/notification_text_sanitizer.dart';
import 'package:fibonanci_app/core/smart_input/hybrid_smart_transaction_parser.dart';
import 'package:fibonanci_app/core/smart_input/smart_transaction_draft.dart';
import 'package:fibonanci_app/core/storage/notification_preferences_storage.dart';
import 'package:fibonanci_app/core/storage/voice_ai_settings_storage.dart';
import 'package:fibonanci_app/data/database/app_database.dart';
import 'package:fibonanci_app/presentation/modals/inbox/inbox_cards_list.dart';
import 'package:fibonanci_app/presentation/modals/inbox/inbox_notification_card.dart';
import 'package:fibonanci_app/presentation/modals/settings/settings_notif_listener_sub_page.dart';

class _FakeAiProvider implements SmartVoiceAiProvider {
  int calls = 0;
  @override
  Future<SmartTransactionDraft?> parseTransaction({
    required String rawText,
    required SmartInputSource source,
    required List<WalletEntry> wallets,
    required List<CategoryEntry> categories,
    String? preferredWalletId,
  }) async {
    calls++;
    return SmartTransactionDraft(
      amount: 88000,
      type: 'expense',
      notes: 'Bakery Lokal',
      rawText: rawText,
      source: source,
      confidence: 0.85,
    );
  }
}

Future<String> _insertWallet(
  AppDatabase db, {
  required String name,
  required String type,
  required double balance,
  String? accountNumber,
  String profileId = 'default_profile_1',
}) async {
  final id = const Uuid().v4();
  final now = DateTime.now().toUtc();
  await db.into(db.wallets).insert(WalletsCompanion(
    id: drift.Value(id),
    profileId: drift.Value(profileId),
    name: drift.Value(name),
    type: drift.Value(type),
    balance: drift.Value(balance),
    accountNumber: drift.Value(accountNumber),
    createdAt: drift.Value(now),
    updatedAt: drift.Value(now),
  ));
  return id;
}

void main() {
  setUpAll(() async => initializeDateFormatting('id_ID', null));

  setUp(() {
    NotificationBridge.clearPendingNotifications();
    NotificationDeduplicator.resetMemoryForTest();
    NotificationPreferencesStorage.resetForTest();
    VoiceAiSettingsStorage.resetForTest();
  });

  group('Parser, Blacklist & Sanitizer Robustness', () {
    test('generates distinct externalRef on different days with identical minute', () {
      final d1 = DateTime.utc(2026, 12, 1, 8, 15, 0);
      final d2 = DateTime.utc(2026, 12, 2, 8, 15, 0);
      final r1 = NotificationParser.parse(
        packageName: 'com.bca', title: 'BCA', body: 'Pembayaran QRIS Rp 25.000 di Kopi Tuku berhasil.', timestamp: d1,
      );
      final r2 = NotificationParser.parse(
        packageName: 'com.bca', title: 'BCA', body: 'Pembayaran QRIS Rp 25.000 di Kopi Tuku berhasil.', timestamp: d2,
      );
      expect(r1, isNotNull);
      expect(r2, isNotNull);
      expect(r1!.externalRef, isNot(equals(r2!.externalRef)));
    });

    test('allows PLN token listrik, cashback receipts, bonus income, and fraud-disclaimer footers', () {
      final pln = NotificationParser.parse(
        packageName: 'com.bca', title: 'myBCA', body: 'Pembayaran token listrik PLN Rp 100.000 di PLN Prepaid berhasil.',
      );
      final cb = NotificationParser.parse(
        packageName: 'com.gojek.gopay', title: 'GoPay', body: 'Pembayaran Rp 50.000 di Indomaret berhasil. Kamu dapat cashback Rp 2.000.',
      );
      final bonus = NotificationParser.parse(
        packageName: 'com.bca', title: 'myBCA', body: 'Transfer masuk Rp 5.000.000 dari PT Maju Bonus Tahunan.',
      );
      final footer = NotificationParser.parse(
        packageName: 'com.bankmandiri.livin',
        title: "Livin'",
        body: "Transaksi Livin' QRIS sebesar Rp 35.000 di Roti O berhasil. Waspada penipuan, jangan berikan kode OTP atau PIN kepada siapapun.",
      );
      expect(pln?.amount, 100000);
      expect(cb?.amount, 50000);
      expect(bonus?.type, 'income');
      expect(bonus?.amount, 5000000);
      expect(footer?.amount, 35000);
    });

    test('blocks OTP, PIN alerts, promos, and non-final statuses', () {
      const blocked = [
        ('com.bca', 'BCA', 'Kode OTP Anda adalah 123456. Jangan bagikan ke siapapun.'),
        ('com.bca', 'BCA', 'PIN m-BCA Anda berhasil diubah.'),
        ('com.gojek.gopay', 'Promo GoPay', 'Yuk pakai voucher cashback hingga Rp 50.000 hari ini!'),
        ('com.bca', 'myBCA', 'Transfer Rp 200.000 ke Budi gagal karena saldo tidak cukup.'),
        ('com.bca', 'myBCA', 'Pembayaran QRIS Rp 45.000 di Cafe dibatalkan.'),
        ('com.bca', 'myBCA', 'Tagihan Rp 300.000 jatuh tempo besok, menunggu pembayaran.'),
      ];
      for (final (pkg, title, body) in blocked) {
        expect(NotificationParser.parse(packageName: pkg, title: title, body: body), isNull, reason: body);
      }
    });

    test('fixes word-boundary IDR/dr collision and bank outgoing top-up direction', () {
      final neutral = NotificationParser.parse(packageName: 'com.custom.app', title: 'Info', body: 'Info IDR 50.000 tersedia.');
      expect(neutral, isNull);
      final incoming = NotificationParser.parse(packageName: 'com.custom.app', title: 'Mutasi', body: 'Transfer masuk IDR 50.000 dari Andi');
      expect(incoming?.type, 'income');

      final bankTopUp = NotificationParser.parse(
        packageName: 'com.bca', title: 'myBCA', body: 'Berhasil top up GoPay sebesar Rp 100.000.',
      );
      expect(bankTopUp?.type, 'expense');
      expect(bankTopUp?.amount, 100000);

      final ewalletTopUp = NotificationParser.parse(
        packageName: 'com.gojek.gopay', title: 'GoPay', body: 'Top up saldo Rp 100.000 dari BCA berhasil.',
      );
      expect(ewalletTopUp?.type, 'income');
      expect(ewalletTopUp?.amount, 100000);
    });

    test('strips English remaining balance and parses 1-digit decimal IDR', () {
      final res = NotificationParser.parse(
        packageName: 'com.btpn.dc',
        title: 'Jenius',
        body: 'You paid IDR 50,000 to Starbucks. Remaining balance: IDR 5,000,000.',
      );
      expect(res?.amount, 50000);
      expect(res?.type, 'expense');
      expect(BankNotificationParsers.parseIdr('50.000,5'), closeTo(50000.5, 0.001));
    });

    test('parses extended Indonesian bank formats (BSI, CIMB OCTO, wondr)', () {
      final bsi = NotificationParser.parse(
        packageName: 'com.bsm.activity2', title: 'BSI Mobile', body: 'Pembayaran QRIS sebesar Rp 42.000 di Warteg Bahari berhasil.',
      );
      final cimb = NotificationParser.parse(
        packageName: 'id.co.cimbniaga.mobile.android', title: 'OCTO Mobile', body: 'Transfer keluar Rp 250.000 ke Siti Aminah berhasil.',
      );
      final wondr = NotificationParser.parse(
        packageName: 'id.bni.wondr', title: 'wondr by BNI', body: 'Transfer Rp 120.000 ke Raka Pratama berhasil.',
      );
      expect(bsi?.amount, 42000);
      expect(cimb?.amount, 250000);
      expect(wondr?.amount, 120000);
    });
  });

  group('Routing, Dedup, Snapshots, Transfers, Drafts & AI Fallback', () {
    late AppDatabase db;
    late String bcaId;
    late String mandiriId;
    late String gopayId;

    setUp(() async {
      db = AppDatabase(NativeDatabase.memory());
      // Remove seeded wallets for deterministic routing checks
      await db.update(db.wallets).write(const WalletsCompanion(isDeleted: drift.Value(true)));
      bcaId = await _insertWallet(db, name: 'BCA Utama', type: 'bank', balance: 1000000, accountNumber: '1111222233');
      mandiriId = await _insertWallet(db, name: 'Mandiri Tabungan', type: 'bank', balance: 2000000, accountNumber: '9999888877');
      gopayId = await _insertWallet(db, name: 'GoPay', type: 'ewallet', balance: 200000);
    });

    tearDown(() => db.close());

    test('BCA transfer mentioning user own Mandiri account number resolves to BCA', () async {
      final wallet = await NotificationWalletResolver.resolve(
        db: db,
        pkg: 'com.bca',
        title: 'myBCA',
        text: 'Transfer berhasil Rp 300.000 ke rekening 9999888877 Mandiri.',
      );
      expect(wallet?.id, bcaId);
      expect(wallet?.id, isNot(mandiriId));
    });

    test('keeps distinct merchants with equal amount within 3 minutes', () async {
      final ts = DateTime.utc(2026, 12, 10, 9, 0, 0);
      await NotificationBridge.handleRawNotification({
        'package': 'com.bca', 'title': 'myBCA',
        'text': 'Pembayaran QRIS Rp 20.000 di Kopi Kenangan berhasil.',
        'timestamp': ts.millisecondsSinceEpoch,
      }, db);
      await NotificationBridge.handleRawNotification({
        'package': 'com.bca', 'title': 'myBCA',
        'text': 'Pembayaran QRIS Rp 20.000 di Indomaret berhasil.',
        'timestamp': ts.add(const Duration(seconds: 45)).millisecondsSinceEpoch,
      }, db);
      final txs = await (db.select(db.transactions)..where((t) => t.isDeleted.equals(false))).get();
      expect(txs.length, 2);
    });

    test('ignores stale balance snapshot and restores pre-snapshot balance on reject', () async {
      final tNew = DateTime.utc(2026, 12, 10, 12, 0, 0);
      final tOld = DateTime.utc(2026, 12, 10, 10, 0, 0);
      await NotificationBridge.handleRawNotification({
        'package': 'com.bca', 'title': 'myBCA',
        'text': 'Pembayaran QRIS Rp 100.000 di Cafe Baru berhasil. Sisa saldo Rp 850.000.',
        'timestamp': tNew.millisecondsSinceEpoch,
      }, db);
      var bca = await (db.select(db.wallets)..where((w) => w.id.equals(bcaId))).getSingle();
      expect(bca.balance, 850000);

      // Older notification arrives late with outdated balance snapshot
      await NotificationBridge.handleRawNotification({
        'package': 'com.bca', 'title': 'myBCA',
        'text': 'Pembayaran QRIS Rp 50.000 di Toko Lama berhasil. Sisa saldo Rp 950.000.',
        'timestamp': tOld.millisecondsSinceEpoch,
      }, db);
      bca = await (db.select(db.wallets)..where((w) => w.id.equals(bcaId))).getSingle();
      expect(bca.balance, 800000); // 850k - 50k, NOT clobbered to 950k

      // Rejecting latest transaction when it's the only remaining restores prior snapshot balance
      final pending = await NotificationBridge.getPendingRawNotifications(db: db);
      await NotificationBridge.rejectNotification(pending.first, db);
      bca = await (db.select(db.wallets)..where((w) => w.id.equals(bcaId))).getSingle();
      expect(bca.balance, 1000000);
    });

    test('auto-merges opposite-direction inter-wallet notifications into a single transfer', () async {
      final ts = DateTime.utc(2026, 12, 10, 14, 0, 0);
      await NotificationBridge.handleRawNotification({
        'package': 'com.bca', 'title': 'myBCA',
        'text': 'Berhasil top up GoPay sebesar Rp 150.000.',
        'timestamp': ts.millisecondsSinceEpoch,
      }, db);
      await NotificationBridge.handleRawNotification({
        'package': 'com.gojek.gopay', 'title': 'GoPay',
        'text': 'Top up saldo Rp 150.000 dari BCA berhasil.',
        'timestamp': ts.add(const Duration(seconds: 15)).millisecondsSinceEpoch,
      }, db);

      final txs = await (db.select(db.transactions)..where((t) => t.isDeleted.equals(false))).get();
      expect(txs.length, 1);
      expect(txs.single.type, 'transfer');
      expect(txs.single.walletId, bcaId);
      expect(txs.single.destinationWalletId, gopayId);

      final bca = await (db.select(db.wallets)..where((w) => w.id.equals(bcaId))).getSingle();
      final gopay = await (db.select(db.wallets)..where((w) => w.id.equals(gopayId))).getSingle();
      expect(bca.balance, 850000);
      expect(gopay.balance, 350000);
    });

    test('review-first mode queues draft without changing balance until confirmed', () async {
      await NotificationPreferencesStorage.setReviewFirstMode(true);
      await NotificationBridge.handleRawNotification({
        'package': 'com.bca', 'title': 'myBCA',
        'text': 'Pembayaran QRIS Rp 60.000 di Ramen Ya berhasil.',
        'timestamp': DateTime.utc(2026, 12, 10, 15, 0).millisecondsSinceEpoch,
      }, db);
      var bca = await (db.select(db.wallets)..where((w) => w.id.equals(bcaId))).getSingle();
      expect(bca.balance, 1000000);

      final pending = await NotificationBridge.getPendingRawNotifications(db: db);
      expect(pending.length, 1);
      expect(pending.single['isDraft'], isTrue);

      await NotificationBridge.confirmNotification(pending.single, db: db);
      bca = await (db.select(db.wallets)..where((w) => w.id.equals(bcaId))).getSingle();
      expect(bca.balance, 940000);
    });

    test('captures unmatched wallet and unparsed receipt while excluding OTP', () async {
      await NotificationBridge.handleRawNotification({
        'package': 'ovo.id', 'title': 'OVO',
        'text': 'Berhasil bayar Rp 30.000 di Chatime.',
        'timestamp': DateTime.utc(2026, 12, 10, 16, 0).millisecondsSinceEpoch,
      }, db);
      await NotificationBridge.handleRawNotification({
        'package': 'com.bca', 'title': 'myBCA',
        'text': 'Notifikasi mutasi Rp 40.000 kode referensi ABC123.',
        'timestamp': DateTime.utc(2026, 12, 10, 16, 1).millisecondsSinceEpoch,
      }, db);
      await NotificationBridge.handleRawNotification({
        'package': 'com.bca', 'title': 'myBCA',
        'text': 'Kode OTP Rp 0 Anda 654321 rahasia.',
        'timestamp': DateTime.utc(2026, 12, 10, 16, 2).millisecondsSinceEpoch,
      }, db);
      final unmatched = NotificationPreferencesStorage.unmatchedItems;
      expect(unmatched.length, 2);
      expect(unmatched.any((e) => e['reason'] == 'unmatched_wallet'), isTrue);
      expect(unmatched.any((e) => e['reason'] == 'unparsed'), isTrue);
    });

    test('invokes optional AI fallback only when regex misses and guards pass', () async {
      await VoiceAiSettingsStorage.save(enabled: true, provider: 'gemini', apiKey: 'test-key');
      final fake = _FakeAiProvider();
      HybridSmartTransactionParser.configuredAiProvider = fake;

      await NotificationBridge.handleRawNotification({
        'package': 'com.bca', 'title': 'myBCA',
        'text': 'Mutasi selesai Rp 88.000 referensi Bakery Lokal.',
        'timestamp': DateTime.utc(2026, 12, 10, 17, 0).millisecondsSinceEpoch,
      }, db);
      expect(fake.calls, 1);
      final txs = await (db.select(db.transactions)..where((t) => t.isDeleted.equals(false))).get();
      expect(txs.single.amount, 88000);
    });
  });

  group('Unstacked Inbox & Listener Settings UI', () {
    testWidgets('renders all pending cards simultaneously and allows swiping the second card first', (tester) async {
      final confirmed = <String>[];
      final items = [
        {'transactionId': 'tx-1', 'package': 'com.bca', 'title': 'BCA', 'text': 'Bayar A', 'amount': 10000.0, 'type': 'expense', 'counterparty': 'Merchant Satu'},
        {'transactionId': 'tx-2', 'package': 'com.bca', 'title': 'BCA', 'text': 'Bayar B', 'amount': 20000.0, 'type': 'expense', 'counterparty': 'Merchant Dua'},
        {'transactionId': 'tx-3', 'package': 'com.gojek.gopay', 'title': 'GoPay', 'text': 'Bayar C', 'amount': 30000.0, 'type': 'expense', 'counterparty': 'Merchant Tiga', 'isDraft': true},
      ];

      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: ListView(
            children: [
              InboxCardsList(
                items: items,
                onConfirm: (item) => confirmed.add(item['transactionId'] as String),
                onReject: (_) {},
              ),
            ],
          ),
        ),
      ));
      await tester.pumpAndSettle();

      expect(find.byType(InboxNotificationCard), findsNWidgets(3));
      expect(find.text('Merchant Satu'), findsOneWidget);
      expect(find.text('Merchant Dua'), findsOneWidget);
      expect(find.text('Merchant Tiga'), findsOneWidget);
      expect(find.textContaining('DRAFT'), findsOneWidget);

      await tester.drag(find.text('Merchant Dua'), const Offset(350, 0));
      await tester.pumpAndSettle();
      expect(confirmed, ['tx-2']);
    });

    testWidgets('SettingsNotifListenerSubPage displays status and toggles preferences', (tester) async {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
        const MethodChannel('com.fibonanci.app/notification_service'),
        (call) async => call.method == 'getListenerDiagnostics'
            ? {'permissionGranted': true, 'listenerConnected': true, 'batteryOptimizationIgnored': true, 'pendingQueueCount': 0}
            : null,
      );
      addTearDown(() => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
        const MethodChannel('com.fibonanci.app/notification_service'), null,
      ));

      await tester.pumpWidget(MaterialApp(
        home: Scaffold(body: SettingsNotifListenerSubPage(state: FinanceState())),
      ));
      await tester.pumpAndSettle();

      expect(find.text('Terhubung'), findsOneWidget);
      await tester.tap(find.byKey(const Key('notif_review_first_switch')));
      await tester.pumpAndSettle();
      expect(NotificationPreferencesStorage.reviewFirstMode, isTrue);

      await tester.tap(find.byKey(const Key('notif_ai_fallback_switch')));
      await tester.pumpAndSettle();
      expect(NotificationPreferencesStorage.aiFallbackEnabled, isFalse);
    });
  });

  group('Adversarial & Extreme-Path Security & Zero-Fallback Tests', () {
    test('rejects 0, negative, overflow, bare unprefixed numbers, and leading fraud-warning OTP', () {
      expect(NotificationTextSanitizer.parseIdr('0'), 0.0);
      expect(NotificationTextSanitizer.parseIdr('-50.000'), 0.0);
      expect(NotificationTextSanitizer.parseIdr('99.999.999.999.999'), 0.0);
      const rejected = [
        ('com.bca', 'myBCA', 'Pembayaran QRIS Rp 0 di Merchant berhasil.'),
        ('com.bca', 'myBCA', 'Pembayaran QRIS Rp -50.000 di Merchant berhasil.'),
        ('com.bca', 'myBCA', 'Transfer keluar Rp 99.999.999.999.999 ke Hacker berhasil.'),
        ('com.custom.app', 'Info', 'Transfer selesai referensi 123.456.'),
        ('com.bca', 'myBCA', '   \u0000\u202E  '),
        ('com.bca', 'myBCA', 'Waspada penipuan! Kode OTP Anda 654321 untuk Rp 50.000.'),
      ];
      for (final (pkg, title, body) in rejected) {
        expect(NotificationParser.parse(packageName: pkg, title: title, body: body), isNull, reason: body);
      }
    });

    test('strips null bytes & bidi overrides and handles SQLi/XSS merchant strings literally', () async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      await db.update(db.wallets).write(const WalletsCompanion(isDeleted: drift.Value(true)));
      await _insertWallet(db, name: 'BCA Utama', type: 'bank', balance: 500000);

      await NotificationBridge.handleRawNotification({
        'package': 'com.bca\u0000',
        'title': 'myBCA\u202E',
        'text': "Pembayaran QRIS Rp 25.000 di '; DROP TABLE transactions; -- <script>alert(1)</script> berhasil.",
        'timestamp': DateTime.utc(2026, 12, 10, 18, 0).millisecondsSinceEpoch,
      }, db);

      final txs = await (db.select(db.transactions)..where((t) => t.isDeleted.equals(false))).get();
      expect(txs.length, 1);
      expect(txs.single.amount, 25000);
      expect(txs.single.notes, contains('DROP TABLE'));
      expect(txs.single.notes?.contains('\u0000'), isFalse);
      expect(txs.single.notes?.contains('\u202E'), isFalse);
    });

    test('never matches destination-prefixed sibling account on outgoing transfer', () async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      await db.update(db.wallets).write(const WalletsCompanion(isDeleted: drift.Value(true)));
      final bcaSourceId = await _insertWallet(db, name: 'BCA Utama', type: 'bank', balance: 1000000, accountNumber: '1111222233');
      final bcaDestId = await _insertWallet(db, name: 'BCA Tabungan', type: 'bank', balance: 2000000, accountNumber: '4444555566');

      final resolved = await NotificationWalletResolver.resolve(
        db: db,
        pkg: 'com.bca',
        title: 'myBCA',
        text: 'Transfer berhasil Rp 100.000 ke rekening *5566.',
        txType: 'expense',
      );
      // Falls past Tier 1 (destination skipped) to active profile's first BCA wallet, never picking *5566 by destination match.
      expect(resolved?.id, bcaSourceId);
      expect(resolved?.id, isNot(bcaDestId));
    });

    test('rejects invalid AI outputs (bad type, blank notes, NaN, exception) without guessed defaults', () async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      await db.update(db.wallets).write(const WalletsCompanion(isDeleted: drift.Value(true)));
      await _insertWallet(db, name: 'BCA Utama', type: 'bank', balance: 1000000);
      await VoiceAiSettingsStorage.save(enabled: true, provider: 'gemini', apiKey: 'test-key');

      final badProviders = <SmartVoiceAiProvider>[
        _ConfigurableAiProvider((raw, src) async => SmartTransactionDraft(amount: 50000, type: 'transfer', notes: 'Test', rawText: raw, source: src)),
        _ConfigurableAiProvider((raw, src) async => SmartTransactionDraft(amount: 50000, type: 'expense', notes: '   ', rawText: raw, source: src)),
        _ConfigurableAiProvider((raw, src) async => SmartTransactionDraft(amount: double.nan, type: 'expense', notes: 'Cafe', rawText: raw, source: src)),
        _ConfigurableAiProvider((raw, src) async => throw StateError('boom')),
      ];
      for (var i = 0; i < badProviders.length; i++) {
        HybridSmartTransactionParser.configuredAiProvider = badProviders[i];
        await NotificationBridge.handleRawNotification({
          'package': 'com.bca',
          'title': 'myBCA',
          'text': 'Mutasi selesai Rp 50.000 referensi unik $i.',
          'timestamp': DateTime.utc(2026, 12, 10, 19, i * 5).millisecondsSinceEpoch,
        }, db);
      }
      final txs = await (db.select(db.transactions)..where((t) => t.isDeleted.equals(false))).get();
      expect(txs, isEmpty);
    });

    test('aborts cleanly when no active category matches tx type or transfer category is missing', () async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      await db.update(db.wallets).write(const WalletsCompanion(isDeleted: drift.Value(true)));
      await _insertWallet(db, name: 'BCA Utama', type: 'bank', balance: 1000000);
      await _insertWallet(db, name: 'GoPay', type: 'ewallet', balance: 200000);
      await (db.update(db.categories)..where((c) => c.type.equals('income'))).write(const CategoriesCompanion(isDeleted: drift.Value(true)));

      await NotificationBridge.handleRawNotification({
        'package': 'com.bca', 'title': 'myBCA',
        'text': 'Transfer masuk Rp 500.000 dari Kantor.',
        'timestamp': DateTime.utc(2026, 12, 10, 20, 0).millisecondsSinceEpoch,
      }, db);
      expect(await (db.select(db.transactions)..where((t) => t.isDeleted.equals(false))).get(), isEmpty);

      // Re-enable income, delete canonical transfer category -> inter-wallet merge skipped safely (2 separate txs)
      await (db.update(db.categories)..where((c) => c.type.equals('income'))).write(const CategoriesCompanion(isDeleted: drift.Value(false)));
      await (db.update(db.categories)..where((c) => c.id.equals('11111111-1111-4111-8111-111111111111')))
          .write(const CategoriesCompanion(isDeleted: drift.Value(true)));
      final ts = DateTime.utc(2026, 12, 10, 20, 10);
      await NotificationBridge.handleRawNotification({
        'package': 'com.bca', 'title': 'myBCA', 'text': 'Berhasil top up GoPay sebesar Rp 75.000.', 'timestamp': ts.millisecondsSinceEpoch,
      }, db);
      await NotificationBridge.handleRawNotification({
        'package': 'com.gojek.gopay', 'title': 'GoPay', 'text': 'Top up saldo Rp 75.000 dari BCA berhasil.', 'timestamp': ts.add(const Duration(seconds: 5)).millisecondsSinceEpoch,
      }, db);
      final txs = await (db.select(db.transactions)..where((t) => t.isDeleted.equals(false))).get();
      expect(txs.length, 2);
      expect(txs.any((t) => t.type == 'transfer'), isFalse);
    });

    test('isolates cross-profile transfers and serializes 5 concurrent identical burst events', () async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      await db.update(db.wallets).write(const WalletsCompanion(isDeleted: drift.Value(true)));
      final now = DateTime.now().toUtc();
      await db.into(db.profiles).insert(ProfilesCompanion(
        id: const drift.Value('biz_profile'),
        username: const drift.Value('biz'),
        fullName: const drift.Value('Bisnis'),
        isActive: const drift.Value(false),
        createdAt: drift.Value(now),
        updatedAt: drift.Value(now),
      ));
      await _insertWallet(db, name: 'BCA Utama', type: 'bank', balance: 1000000, profileId: 'default_profile_1');
      await _insertWallet(db, name: 'GoPay Bisnis', type: 'ewallet', balance: 200000, profileId: 'biz_profile');

      final ts = DateTime.utc(2026, 12, 10, 21, 0);
      await NotificationBridge.handleRawNotification({
        'package': 'com.bca', 'title': 'myBCA', 'text': 'Berhasil top up GoPay sebesar Rp 100.000.', 'timestamp': ts.millisecondsSinceEpoch,
      }, db);
      await NotificationBridge.handleRawNotification({
        'package': 'com.gojek.gopay', 'title': 'GoPay', 'text': 'Top up saldo Rp 100.000 dari BCA berhasil.', 'timestamp': ts.add(const Duration(seconds: 10)).millisecondsSinceEpoch,
      }, db);
      var txs = await (db.select(db.transactions)..where((t) => t.isDeleted.equals(false))).get();
      expect(txs.length, 2);
      expect(txs.any((t) => t.type == 'transfer'), isFalse);

      // 5 concurrent identical notifications must produce strictly 1 new tx
      final burstTs = ts.add(const Duration(minutes: 10)).millisecondsSinceEpoch;
      await Future.wait(List.generate(
        5,
        (i) => NotificationBridge.handleRawNotification({
          'queueId': 'q-$i',
          'package': 'com.bca',
          'title': 'myBCA',
          'text': 'Pembayaran QRIS Rp 33.000 di Alfamart berhasil.',
          'timestamp': burstTs,
        }, db),
      ));
      txs = await (db.select(db.transactions)..where((t) => t.isDeleted.equals(false) & t.amount.equals(33000.0))).get();
      expect(txs.length, 1);
    });

    test('handles corrupted JSON files and invalid diagnostics payload explicitly', () async {
      final dir = await Directory.systemTemp.createTemp('fibonanci_notif_test_');
      addTearDown(() => dir.delete(recursive: true));

      final badInbox = File('${dir.path}/inbox.json')..writeAsStringSync('{"wrong":"root"}');
      NotificationInbox.setStorageFile(badInbox);
      addTearDown(() => NotificationInbox.setStorageFile(null));
      await NotificationInbox.init();
      expect(NotificationInbox.lastError, 'corrupt_inbox_json');

      final badPrefs = File('${dir.path}/prefs.json')..writeAsStringSync('[1,2,3]');
      NotificationPreferencesStorage.resetForTest(customFile: badPrefs);
      await NotificationPreferencesStorage.load();
      expect(NotificationPreferencesStorage.lastError, 'corrupt_prefs_json');
      expect(NotificationPreferencesStorage.unmatchedItems, isEmpty);

      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
        const MethodChannel('com.fibonanci.app/notification_service'),
        (call) async => call.method == 'getListenerDiagnostics' ? {'legacy': true} : null,
      );
      addTearDown(() => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
        const MethodChannel('com.fibonanci.app/notification_service'), null,
      ));
      final diag = await NotificationBridge.getDiagnostics();
      expect(diag.error, 'invalid_diagnostics_payload');
      expect(diag.permissionGranted, isFalse);
    });
  });
}

class _ConfigurableAiProvider implements SmartVoiceAiProvider {
  final Future<SmartTransactionDraft?> Function(String raw, SmartInputSource source) _fn;
  _ConfigurableAiProvider(this._fn);

  @override
  Future<SmartTransactionDraft?> parseTransaction({
    required String rawText,
    required SmartInputSource source,
    required List<WalletEntry> wallets,
    required List<CategoryEntry> categories,
    String? preferredWalletId,
  }) =>
      _fn(rawText, source);
}
