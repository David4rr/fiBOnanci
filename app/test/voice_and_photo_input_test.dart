import 'package:drift/native.dart';
import 'package:fibonanci_app/core/smart_input/smart_input_bridge.dart';
import 'package:fibonanci_app/core/smart_input/smart_transaction_parser.dart';
import 'package:fibonanci_app/data/database/app_database.dart';
import 'package:fibonanci_app/data/repositories/finance_repository.dart';
import 'package:fibonanci_app/main.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

void main() {
  setUpAll(() async {
    await initializeDateFormatting('id_ID', null);
  });

  tearDown(() {
    SmartInputBridge.testVoiceOverride = null;
    SmartInputBridge.testPhotoOcrOverride = null;
  });

  group('IndonesianAmountParser & SmartTransactionParser Unit Tests', () {
    late AppDatabase db;
    late List<WalletEntry> wallets;
    late List<CategoryEntry> categories;

    setUp(() async {
      db = AppDatabase(NativeDatabase.memory());
      wallets = await db.select(db.wallets).get();
      categories = await db.select(db.categories).get();
    });

    tearDown(() async {
      await db.close();
    });

    test('parses spoken Indonesian number words, shorthand, and formatted IDR', () {
      expect(
        IndonesianAmountParser.parseVoiceOrInlineAmount(
          'Beli kopi kenangan dua puluh lima ribu pakai GoPay',
        ),
        25000,
      );
      expect(
        IndonesianAmountParser.parseVoiceOrInlineAmount(
          'Isi bensin pertamax seratus lima puluh ribu',
        ),
        150000,
      );
      expect(
        IndonesianAmountParser.parseVoiceOrInlineAmount(
          'Terima gaji lima belas juta masuk ke BCA',
        ),
        15000000,
      );
      expect(
        IndonesianAmountParser.parseVoiceOrInlineAmount(
          'Dapat bonus proyek 2,5 juta',
        ),
        2500000,
      );
      expect(
        IndonesianAmountParser.parseVoiceOrInlineAmount(
          'Makan siang 45rb dari Mandiri',
        ),
        45000,
      );
    });

    test('parses multi-line receipt OCR and ignores TUNAI/KEMBALI lines', () {
      const receiptText = '''
INDOMARET CABANG SUDIRMAN
JL. JEND SUDIRMAN NO 12
ROTI TAWAR           18.500
SUSU UHT 1L          24.000
---------------------------
TOTAL BAYAR       Rp 42.500
TUNAI             Rp 50.000
KEMBALI           Rp  7.500
''';
      final draft = SmartTransactionParser.parse(
        rawText: receiptText,
        source: SmartInputSource.camera,
        wallets: wallets,
        categories: categories,
      );

      expect(draft.amount, 42500);
      expect(draft.type, 'expense');
      expect(draft.walletId, isNull);
      expect(draft.notes, 'INDOMARET CABANG SUDIRMAN');

      final noWalletDraft = SmartTransactionParser.parse(
        rawText: 'WARUNG KOPI\nTOTAL BAYAR Rp 25.000',
        source: SmartInputSource.camera,
        wallets: wallets,
        categories: categories,
      );
      expect(noWalletDraft.amount, 25000);
      expect(noWalletDraft.walletId, isNull);
      final cat = categories.firstWhere((c) => c.id == draft.categoryId);
      expect(cat.name, contains('Belanja'));
    });

    test('ignores date 16 and time 16:00 and accurately parses 14k total', () {
      const receiptWithDate16 = '''
CAFE KENANGAN FIBONANCI
TGL: 16/10/2026 16:00:00
KASIR: SITI
---------------------------
ES KOPI SUSU        14.000
---------------------------
TOTAL               14.000
BAYAR TUNAI         20.000
KEMBALI              6.000
TERIMA KASIH
''';
      final draft = SmartTransactionParser.parse(
        rawText: receiptWithDate16,
        source: SmartInputSource.camera,
        wallets: wallets,
        categories: categories,
      );
      expect(draft.amount, 14000);

      const receiptWith14kShorthand = '''
WARUNG KOPI LOKAL
16-10-2026
KOPI HITAM          14k
---------------------------
TOTAL: 14k
''';
      final draft2 = SmartTransactionParser.parse(
        rawText: receiptWith14kShorthand,
        source: SmartInputSource.camera,
        wallets: wallets,
        categories: categories,
      );
      expect(draft2.amount, 14000);

      const receiptMultiLineTotal = '''
BAKSO MALANG
TGL: 16 OKT 2026
TOTAL HARGA
---------------------------
14.000
''';
      final draft3 = SmartTransactionParser.parse(
        rawText: receiptMultiLineTotal,
        source: SmartInputSource.camera,
        wallets: wallets,
        categories: categories,
      );
      expect(draft3.amount, 14000);

      const receiptOcrTypos = '''
WARUNG NUSANTARA
TOTAL BAYAR       Rp 42.5OO
''';
      final draftTypo = SmartTransactionParser.parse(
        rawText: receiptOcrTypos,
        source: SmartInputSource.camera,
        wallets: wallets,
        categories: categories,
      );
      expect(draftTypo.amount, 42500);
      expect(IndonesianAmountParser.parseReceiptAmount('TOTAL l4.000'), 14000);
      expect(IndonesianAmountParser.parseReceiptAmount('TOTAL 1O.000'), 10000);
    });

    test('parses voice expense, income, and inter-wallet transfer accurately', () {
      final expenseDraft = SmartTransactionParser.parse(
        rawText: 'Beli kopi kenangan dua puluh lima ribu pakai OVO',
        source: SmartInputSource.voice,
        wallets: wallets,
        categories: categories,
      );
      expect(expenseDraft.amount, 25000);
      expect(expenseDraft.type, 'expense');
      expect(expenseDraft.notes, 'Beli kopi kenangan');
      final ovoWallet = wallets.firstWhere((w) => w.id == expenseDraft.walletId);
      expect(ovoWallet.name.toLowerCase(), contains('ovo'));

      final incomeDraft = SmartTransactionParser.parse(
        rawText: 'Terima gaji bulanan 12 juta masuk ke BCA',
        source: SmartInputSource.voice,
        wallets: wallets,
        categories: categories,
      );
      expect(incomeDraft.amount, 12000000);
      expect(incomeDraft.type, 'income');
      final bcaWallet = wallets.firstWhere((w) => w.id == incomeDraft.walletId);
      expect(bcaWallet.name.toLowerCase(), contains('bca'));

      final transferDraft = SmartTransactionParser.parse(
        rawText: 'Transfer 500rb dari BCA ke OVO',
        source: SmartInputSource.voice,
        wallets: wallets,
        categories: categories,
      );
      expect(transferDraft.amount, 500000);
      expect(transferDraft.type, 'transfer');
      expect(transferDraft.walletId, bcaWallet.id);
      expect(transferDraft.destinationWalletId, ovoWallet.id);
    });
    test('accurately parses "saya mendapat 5000 di rekening bca" as income with BCA wallet', () {
      final draft = SmartTransactionParser.parse(
        rawText: 'saya mendapat 5000 di rekening bca',
        source: SmartInputSource.voice,
        wallets: wallets,
        categories: categories,
      );
      expect(draft.amount, 5000);
      expect(draft.type, 'income');
      final bcaWallet = wallets.firstWhere((w) => w.id == draft.walletId);
      expect(bcaWallet.name.toLowerCase(), contains('bca'));
      expect(draft.notes, isNull);
      final draftDapat = SmartTransactionParser.parse(
        rawText: 'saya dapat 5000 di rekening bca',
        source: SmartInputSource.voice,
        wallets: wallets,
        categories: categories,
      );
      expect(draftDapat.amount, 5000);
      expect(draftDapat.type, 'income');

      final draftMenerima = SmartTransactionParser.parse(
        rawText: 'menerima 100 ribu di mandiri dari andi',
        source: SmartInputSource.voice,
        wallets: wallets,
        categories: categories,
      );
      expect(draftMenerima.amount, 100000);
      expect(draftMenerima.type, 'income');
      expect(draftMenerima.notes, 'Menerima dari andi');
    });

    test('parses Indonesian colloquial amounts like goceng, ceban, goban, and perak/rupiah', () {
      expect(IndonesianAmountParser.parseVoiceOrInlineAmount('dapat goceng di bca'), 5000);
      expect(IndonesianAmountParser.parseVoiceOrInlineAmount('terima ceban'), 10000);
      expect(IndonesianAmountParser.parseVoiceOrInlineAmount('bonus goban'), 50000);
      expect(IndonesianAmountParser.parseVoiceOrInlineAmount('500 rupiah'), 500);
      expect(IndonesianAmountParser.parseVoiceOrInlineAmount('500 perak'), 500);
      expect(IndonesianAmountParser.parseVoiceOrInlineAmount('beli es teh 5 rebu'), 5000);
    });

    test('parses reverse transfer syntax (ke ... dari ...) and top up syntax', () {
      final ovoWallet = wallets.firstWhere((w) => w.name.toLowerCase().contains('ovo'));
      final bcaWallet = wallets.firstWhere((w) => w.name.toLowerCase().contains('bca'));

      final revTransfer = SmartTransactionParser.parse(
        rawText: 'Transfer 50rb ke OVO dari BCA',
        source: SmartInputSource.voice,
        wallets: wallets,
        categories: categories,
      );
      expect(revTransfer.amount, 50000);
      expect(revTransfer.type, 'transfer');
      expect(revTransfer.walletId, bcaWallet.id);
      expect(revTransfer.destinationWalletId, ovoWallet.id);

      final topUpTransfer = SmartTransactionParser.parse(
        rawText: 'Top up OVO dari BCA 100rb',
        source: SmartInputSource.voice,
        wallets: wallets,
        categories: categories,
      );
      expect(topUpTransfer.amount, 100000);
      expect(topUpTransfer.type, 'transfer');
      expect(topUpTransfer.walletId, bcaWallet.id);
      expect(topUpTransfer.destinationWalletId, ovoWallet.id);
    });

    test('separates transaction type, cash wallet ("kas tunai"), and explicit/contextual notes cleanly', () {
      final cashWallet = wallets.first.copyWith(
        id: 'wallet_kas_tunai',
        name: 'Kas Tunai',
        balance: 500000,
      );
      final updatedWallets = [...wallets, cashWallet];
      final bcaWallet = updatedWallets.firstWhere((w) => w.name.toLowerCase().contains('bca'));

      // 1. Type + Amount + Cash Wallet with NO note -> notes must be null
      final plainCash = SmartTransactionParser.parse(
        rawText: 'pengeluaran 100.000 kas tunai',
        source: SmartInputSource.voice,
        wallets: updatedWallets,
        categories: categories,
      );
      expect(plainCash.type, 'expense');
      expect(plainCash.amount, 100000);
      expect(plainCash.walletId, cashWallet.id);
      expect(plainCash.notes, isNull);

      // 2. Spoken "tunai" / "cash" still resolves to Kas Tunai
      final shortCash = SmartTransactionParser.parse(
        rawText: 'pengeluaran 25rb tunai buat beli bensin',
        source: SmartInputSource.voice,
        wallets: updatedWallets,
        categories: categories,
      );
      expect(shortCash.type, 'expense');
      expect(shortCash.amount, 25000);
      expect(shortCash.walletId, cashWallet.id);
      expect(shortCash.notes, 'Beli bensin');

      // 3. Explicit note marker ("catatan ...") isolates note from wallet matching
      final explicitNote = SmartTransactionParser.parse(
        rawText: 'pengeluaran 75rb kas tunai catatan bayar parkir di bca',
        source: SmartInputSource.voice,
        wallets: updatedWallets,
        categories: categories,
      );
      expect(explicitNote.type, 'expense');
      expect(explicitNote.amount, 75000);
      expect(explicitNote.walletId, cashWallet.id);
      expect(explicitNote.notes, 'Bayar parkir di bca');

      // 4. Direct transfer without "dari" ("pindah saldo kas tunai ke bca 200rb")
      final directTransfer = SmartTransactionParser.parse(
        rawText: 'pindah saldo kas tunai ke bca 200rb',
        source: SmartInputSource.voice,
        wallets: updatedWallets,
        categories: categories,
      );
      expect(directTransfer.type, 'transfer');
      expect(directTransfer.amount, 200000);
      expect(directTransfer.walletId, cashWallet.id);
      expect(directTransfer.destinationWalletId, bcaWallet.id);
      expect(directTransfer.notes, isNull);

      // 5. Substring safety: "sablon" must not false-match "blu"
      final substringSafe = SmartTransactionParser.parse(
        rawText: 'beli sablon kaos 50rb',
        source: SmartInputSource.voice,
        wallets: updatedWallets,
        categories: categories,
        preferredWalletId: cashWallet.id,
      );
      expect(substringSafe.type, 'expense');
      expect(substringSafe.amount, 50000);
      expect(substringSafe.walletId, cashWallet.id);
      expect(substringSafe.notes, 'Beli sablon kaos');
    });

    test('OCR handles m-Banking Nominal vs Total vs Saldo, Biaya Admin, and spaced thermal digits', () {
      expect(
        IndonesianAmountParser.parseReceiptAmount(
          'Transfer Berhasil\nNominal   Rp 50.000\nBiaya Admin   Rp 2.500\nTotal   Rp 52.500\nSaldo Tersedia   Rp 5.000.000',
        ),
        52500,
      );
      expect(
        IndonesianAmountParser.parseReceiptAmount(
          'Transfer Berhasil\nNominal   Rp 50.000\nBiaya Admin   Rp 0\nSaldo Tersedia   Rp 5.000.000',
        ),
        50000,
      );
      expect(
        IndonesianAmountParser.parseReceiptAmount(
          'Ringkasan Rekening\nTotal Saldo   Rp 12.000.000\nTransfer   Rp 75.000',
        ),
        75000,
      );
      expect(
        IndonesianAmountParser.parseReceiptAmount('WARUNG MAKAN\nTOTAL   12 500\nTERIMA KASIH'),
        12500,
      );
      expect(
        IndonesianAmountParser.parseReceiptAmount('INVOICE\nRp 1 250 000'),
        1250000,
      );
    });
  });

  group('Voice & Photo Capture UI Integration Tests', () {
    testWidgets('Speed-Dial FAB Foto option auto-fills TransactionModal from OCR and saves transaction', (tester) async {
      tester.view.physicalSize = const Size(400 * 2, 950 * 2);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final db = AppDatabase(NativeDatabase.memory());
      await db.select(db.wallets).get();
      final repo = DriftFinanceRepository(db);

      SmartInputBridge.testPhotoOcrOverride = (source) async =>
          'BUKTI TRANSAKSI BERHASIL\nMerchant: QRIS STARBUCKS\nSumber Dana: BCA\nTOTAL PEMBAYARAN Rp 58.000';

      await tester.pumpWidget(FiBOnanciApp(database: db, repository: repo));
      await tester.pumpAndSettle();

      // 1. Tap '+' dock button -> opens Speed-Dial FAB
      await tester.tap(find.byIcon(Icons.add_rounded));
      await tester.pumpAndSettle();

      // 2. Tap 'Foto' FAB -> opens Catat Transaksi and auto-fills 58.000 & 'QRIS STARBUCKS'
      await tester.tap(find.byKey(const Key('quick_input_photo_tile')));
      await tester.pumpAndSettle();

      expect(find.text('Catat Transaksi'), findsOneWidget);
      expect(find.text('Suara'), findsNothing);
      expect(find.text('Foto Struk'), findsNothing);
      expect(find.text('Bukti Galeri'), findsNothing);
      expect(find.text('58.000'), findsOneWidget);
      expect(find.text('QRIS STARBUCKS'), findsOneWidget);

      // 3. Save transaction and verify it persists in SQLite
      await tester.tap(find.text('Simpan Transaksi'));
      await tester.pumpAndSettle();

      final txs = await db.select(db.transactions).get();
      expect(txs.any((t) => t.amount == 58000 && t.notes == 'QRIS STARBUCKS'), isTrue);

      await db.close();
    });

    testWidgets('Tapping dock + button opens Speed-Dial FAB with Input Manual, Voice, and Foto options', (tester) async {
      tester.view.physicalSize = const Size(400 * 2, 950 * 2);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final db = AppDatabase(NativeDatabase.memory());
      await db.select(db.wallets).get();
      final repo = DriftFinanceRepository(db);

      SmartInputBridge.testVoiceOverride = () async =>
          'Makan malam sate ayam 65rb pakai BCA';

      await tester.pumpWidget(FiBOnanciApp(database: db, repository: repo));
      await tester.pumpAndSettle();

      // Tap '+' button on floating dock -> Speed-Dial FAB pops up
      await tester.tap(find.byIcon(Icons.add_rounded));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('quick_input_manual_tile')), findsOneWidget);
      expect(find.byKey(const Key('quick_input_voice_tile')), findsOneWidget);
      expect(find.byKey(const Key('quick_input_photo_tile')), findsOneWidget);

      // Tap 'Voice' FAB -> opens TransactionModal and immediately runs voice capture
      await tester.tap(find.byKey(const Key('quick_input_voice_tile')));
      await tester.pumpAndSettle();
      expect(find.text('Catat Transaksi'), findsOneWidget);
      expect(find.text('65.000'), findsOneWidget);

      await db.close();
    });

    testWidgets('Photo OCR without wallet mention requires explicit wallet selection before saving', (tester) async {
      tester.view.physicalSize = const Size(400 * 2, 950 * 2);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final db = AppDatabase(NativeDatabase.memory());
      await db.select(db.wallets).get();
      final repo = DriftFinanceRepository(db);

      SmartInputBridge.testPhotoOcrOverride = (source) async =>
          'WARUNG KOPI\nTOTAL BAYAR Rp 25.000';

      await tester.pumpWidget(FiBOnanciApp(database: db, repository: repo));
      await tester.pumpAndSettle();

      await tester.tap(find.byIcon(Icons.add_rounded));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('quick_input_photo_tile')));
      await tester.pumpAndSettle();

      expect(find.text('25.000'), findsOneWidget);
      expect(find.text('Pilih Rekening'), findsOneWidget);

      // Tapping Simpan without selecting a wallet must NOT persist transaction
      await tester.tap(find.text('Simpan Transaksi'));
      await tester.pumpAndSettle();
      final txs = await db.select(db.transactions).get();
      expect(txs.any((t) => t.amount == 25000 && t.notes == 'WARUNG KOPI'), isFalse);

      await db.close();
    });
  });
}
