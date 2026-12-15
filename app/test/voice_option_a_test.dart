import 'dart:io';

import 'package:fibonanci_app/core/smart_input/smart_transaction_parser.dart';
import 'package:fibonanci_app/core/storage/atomic_json_file.dart';
import 'package:fibonanci_app/core/storage/voice_input_preferences_storage.dart';
import 'package:fibonanci_app/data/database/app_database.dart';
import 'package:fibonanci_app/presentation/widgets/common/common_widgets.dart';
import 'package:fibonanci_app/presentation/widgets/smart_voice_confirm_view.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

void main() {
  setUpAll(() async {
    await initializeDateFormatting('id_ID', null);
  });

  final now = DateTime(2026, 12, 15);
  WalletEntry mkWallet(String id, String name) => WalletEntry(
        id: id,
        name: name,
        type: 'bank',
        balance: 1000000,
        currency: 'IDR',
        colorHex: '#3B82F6',
        iconName: 'account_balance',
        isSynced: false,
        isDeleted: false,
        createdAt: now,
        updatedAt: now,
      );
  CategoryEntry mkCat(String id, String name, String type) => CategoryEntry(
        id: id,
        name: name,
        type: type,
        colorHex: '#10B981',
        iconName: 'restaurant',
        isSynced: false,
        isDeleted: false,
        createdAt: now,
        updatedAt: now,
      );

  final cash = mkWallet('w_cash', 'Kas Tunai');
  final bca = mkWallet('w_bca', 'BCA');
  final seaBank = mkWallet('w_sea', 'SeaBank');
  final shopeePay = mkWallet('w_spay', 'ShopeePay');
  final wallets = [cash, bca, seaBank, shopeePay];
  final categories = [mkCat('c_food', 'Makanan & Minuman', 'expense')];

  tearDown(() {
    AtomicJsonFile.resetForTest();
    VoiceInputPreferencesStorage.resetForTest();
  });

  group('VoiceInputPreferencesStorage', () {
    test('persists per-profile default wallet IDs and handles clear/corrupt files', () async {
      final dir = await Directory.systemTemp.createTemp('voice_prefs_test_');
      addTearDown(() async {
        await AtomicJsonFile.flushPendingForTest();
        if (dir.existsSync()) await dir.delete(recursive: true);
      });
      AtomicJsonFile.diskIoDisabledResolver = () => false;
      final file = File('${dir.path}/voice_input_preferences.json');
      VoiceInputPreferencesStorage.setStorageFile(file);

      await VoiceInputPreferencesStorage.load();
      expect(VoiceInputPreferencesStorage.getDefaultWalletId('p1'), isNull);

      await VoiceInputPreferencesStorage.setDefaultWalletId('p1', 'w_cash');
      await VoiceInputPreferencesStorage.setDefaultWalletId('p2', 'w_bca');
      await AtomicJsonFile.flushPendingForTest();

      VoiceInputPreferencesStorage.setStorageFile(file);
      await VoiceInputPreferencesStorage.load();
      expect(VoiceInputPreferencesStorage.getDefaultWalletId('p1'), 'w_cash');
      expect(VoiceInputPreferencesStorage.getDefaultWalletId('p2'), 'w_bca');

      await VoiceInputPreferencesStorage.setDefaultWalletId('p1', null);
      expect(VoiceInputPreferencesStorage.getDefaultWalletId('p1'), isNull);
    });
  });

  group('SmartTransactionParser transfer zero-default and STT aliases', () {
    test('never applies default wallet or sibling guess on transfer', () {
      final bareTf = SmartTransactionParser.parse(
        rawText: 'tf 100rb',
        source: SmartInputSource.voice,
        wallets: [bca, seaBank],
        categories: categories,
        preferredWalletId: bca.id,
      );
      expect(bareTf.type, 'transfer');
      expect(bareTf.amount, 100000);
      expect(bareTf.walletId, isNull);
      expect(bareTf.destinationWalletId, isNull);
      expect(bareTf.usedDefaultWallet, isFalse);

      final dstOnly = SmartTransactionParser.parse(
        rawText: 'tf ke sibank 150rb',
        source: SmartInputSource.voice,
        wallets: wallets,
        categories: categories,
        preferredWalletId: cash.id,
      );
      expect(dstOnly.type, 'transfer');
      expect(dstOnly.walletId, isNull);
      expect(dstOnly.destinationWalletId, seaBank.id);
      expect(dstOnly.usedDefaultWallet, isFalse);

      final srcOnly = SmartTransactionParser.parse(
        rawText: 'tf dari be ce a 200rb',
        source: SmartInputSource.voice,
        wallets: wallets,
        categories: categories,
        preferredWalletId: cash.id,
      );
      expect(srcOnly.type, 'transfer');
      expect(srcOnly.walletId, bca.id);
      expect(srcOnly.destinationWalletId, isNull);
      expect(srcOnly.usedDefaultWallet, isFalse);
    });

    test('matches spaced STT aliases and distinguishes expense paid via tf', () {
      final spacedTf = SmartTransactionParser.parse(
        rawText: 'tf b c a ke so pi pey 75rb',
        source: SmartInputSource.voice,
        wallets: wallets,
        categories: categories,
      );
      expect(spacedTf.type, 'transfer');
      expect(spacedTf.walletId, bca.id);
      expect(spacedTf.destinationWalletId, shopeePay.id);
      expect(spacedTf.amount, 75000);

      final expenseViaTf = SmartTransactionParser.parse(
        rawText: 'beli kopi bayar tf bca 20rb',
        source: SmartInputSource.voice,
        wallets: wallets,
        categories: categories,
      );
      expect(expenseViaTf.type, 'expense');
      expect(expenseViaTf.walletId, bca.id);
      expect(expenseViaTf.usedDefaultWallet, isFalse);
    });

    test('marks usedDefaultWallet only when explicit default fills an expense/income', () {
      final withDefault = SmartTransactionParser.parse(
        rawText: 'kopi 25rb',
        source: SmartInputSource.voice,
        wallets: wallets,
        categories: categories,
        preferredWalletId: cash.id,
      );
      expect(withDefault.walletId, cash.id);
      expect(withDefault.usedDefaultWallet, isTrue);

      final withoutDefault = SmartTransactionParser.parse(
        rawText: 'kopi 25rb',
        source: SmartInputSource.voice,
        wallets: wallets,
        categories: categories,
      );
      expect(withoutDefault.walletId, isNull);
      expect(withoutDefault.usedDefaultWallet, isFalse);
    });

    test('matches Bank Jago variants and broad Indonesian banks & e-wallets', () {
      final cases = <String, String>{
        'Bank Jago': 'beli makan 25rb pakai bank jago',
        'Kantong Jago': 'beli kopi 20rb bang jago',
        'Jago': 'bayar parkir 5rb beng jago',
        'Jago Syariah': 'makan 30rb bank djago',
        'CIMB Niaga': 'belanja 50rb pakai octo mobile',
        'Permata': 'bayar listrik 100rb permata me',
        'Danamon': 'kopi 25rb di bank danamon',
        'Krom Bank': 'makan 40rb pakai krom',
        'Superbank': 'jajan 15rb super bank',
        'Neobank': 'beli pulsa 50rb bnc',
        'Line Bank': 'belanja 75rb lain bank',
        'Bank Saqu': 'kopi 22rb bank saku',
        'BTN': 'bayar tagihan 100rb bale btn',
        'OCBC NISP': 'makan 60rb one mobile ocbc',
        'Maybank': 'bensin 50rb m2u',
        'Bank Mega': 'belanja 80rb msmile',
        'Sinarmas': 'makan 35rb simobi',
        'BJB': 'bayar 40rb digi bjb',
        'Bank DKI': 'parkir 10rb jakone',
        'DBS': 'kopi 30rb digibank',
        'UOB': 'makan 50rb tmrw',
        'Aladin': 'sedekah 25rb bank aladin',
        'Flip': 'belanja 45rb pakai flip',
        'i.saku': 'indomaret 30rb i saku',
        'AstraPay': 'bensin 20rb astra pay',
      };
      for (final entry in cases.entries) {
        final target = mkWallet('w_target', entry.key);
        final draft = SmartTransactionParser.parse(
          rawText: entry.value,
          source: SmartInputSource.voice,
          wallets: [cash, bca, target],
          categories: categories,
        );
        expect(draft.walletId, target.id, reason: 'wallet=${entry.key} text="${entry.value}"');
      }
    });
  });

  group('SmartVoiceConfirmView Option A UX', () {
    testWidgets('shows default tag transparently and clears it when user picks another wallet', (tester) async {
      SmartTransactionDraft? saved;
      final draft = SmartTransactionParser.parse(
        rawText: 'kopi 25rb',
        source: SmartInputSource.voice,
        wallets: wallets,
        categories: categories,
        preferredWalletId: cash.id,
      );

      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: SmartVoiceConfirmView(
            initialDraft: draft,
            wallets: wallets,
            categories: categories,
            onConfirm: (d) => saved = d,
            onEditFull: (_) {},
            onClose: () {},
          ),
        ),
      ));

      expect(find.text('Kas Tunai · default'), findsOneWidget);
      await tester.tap(find.byKey(const Key('voice_confirm_wallet')));
      await tester.pump();
      await tester.tap(find.text('BCA'));
      await tester.pump();

      expect(find.text('BCA'), findsOneWidget);
      await tester.tap(find.byKey(const Key('voice_confirm_save_btn')));
      expect(saved?.walletId, bca.id);
      expect(saved?.usedDefaultWallet, isFalse);
    });

    testWidgets('locks Save on incomplete transfer until source wallet is picked', (tester) async {
      SmartTransactionDraft? saved;
      final draft = SmartTransactionParser.parse(
        rawText: 'tf ke seabank 100rb',
        source: SmartInputSource.voice,
        wallets: wallets,
        categories: categories,
        preferredWalletId: cash.id,
      );

      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: SmartVoiceConfirmView(
            initialDraft: draft,
            wallets: wallets,
            categories: categories,
            onConfirm: (d) => saved = d,
            onEditFull: (_) {},
            onClose: () {},
          ),
        ),
      ));

      expect(find.text('Pilih asal ▾'), findsOneWidget);
      expect(find.text('SeaBank'), findsOneWidget);
      expect(
        tester.widget<PrimaryActionButton>(find.byKey(const Key('voice_confirm_save_btn'))).onPressed,
        isNull,
      );

      await tester.tap(find.byKey(const Key('voice_confirm_src_wallet')));
      await tester.pump();
      // SeaBank is already destination so it must not appear as a selectable source chip.
      expect(find.text('SeaBank'), findsOneWidget);
      await tester.tap(find.text('BCA'));
      await tester.pump();

      expect(
        tester.widget<PrimaryActionButton>(find.byKey(const Key('voice_confirm_save_btn'))).onPressed,
        isNotNull,
      );
      await tester.tap(find.byKey(const Key('voice_confirm_save_btn')));
      expect(saved?.type, 'transfer');
      expect(saved?.walletId, bca.id);
      expect(saved?.destinationWalletId, seaBank.id);
    });
  });
}
