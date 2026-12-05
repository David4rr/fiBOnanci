import 'package:drift/native.dart';
import 'package:fibonanci_app/core/smart_input/hybrid_smart_transaction_parser.dart';
import 'package:fibonanci_app/core/smart_input/smart_transaction_parser.dart';
import 'package:fibonanci_app/data/database/app_database.dart';
import 'package:flutter_test/flutter_test.dart';

class _MockAiProvider implements SmartVoiceAiProvider {
  bool called = false;
  final SmartTransactionDraft? Function()? handler;

  _MockAiProvider({this.handler});

  @override
  Future<SmartTransactionDraft?> parseTransaction({
    required String rawText,
    required SmartInputSource source,
    required List<WalletEntry> wallets,
    required List<CategoryEntry> categories,
    String? preferredWalletId,
  }) async {
    called = true;
    return handler?.call();
  }
}

void main() {
  late AppDatabase db;
  late List<WalletEntry> baseWallets;
  late List<CategoryEntry> categories;

  setUp(() async {
    db = AppDatabase(NativeDatabase.memory());
    baseWallets = await db.select(db.wallets).get();
    categories = await db.select(db.categories).get();
  });

  tearDown(() async {
    HybridSmartTransactionParser.configuredAiProvider = null;
    await db.close();
  });

  group('Tier 1 Dynamic Fuzzy & Phonetic Matching', () {
    test('tolerates Indonesian STT typos like "gas tunai" and custom wallet names', () {
      final cashWallet = baseWallets.first.copyWith(id: 'w_cash', name: 'Kas Tunai');
      final weddingWallet = baseWallets.first.copyWith(id: 'w_nikah', name: 'Tabungan Nikah');
      final seaBank = baseWallets.first.copyWith(id: 'w_sea', name: 'SeaBank');
      final gopay = baseWallets.first.copyWith(id: 'w_gopay', name: 'GoPay');
      final wallets = [cashWallet, weddingWallet, seaBank, gopay];

      final sttTypoCash = SmartTransactionParser.parse(
        rawText: 'pengeluaran 100.000 gas tunai',
        source: SmartInputSource.voice,
        wallets: wallets,
        categories: categories,
      );
      expect(sttTypoCash.type, 'expense');
      expect(sttTypoCash.amount, 100000);
      expect(sttTypoCash.walletId, cashWallet.id);
      expect(sttTypoCash.notes, isNull);
      expect(sttTypoCash.confidence, greaterThanOrEqualTo(0.75));

      final customWallet = SmartTransactionParser.parse(
        rawText: 'pemasukan 500rb tabungan nika',
        source: SmartInputSource.voice,
        wallets: wallets,
        categories: categories,
      );
      expect(customWallet.type, 'income');
      expect(customWallet.amount, 500000);
      expect(customWallet.walletId, weddingWallet.id);
      expect(customWallet.notes, isNull);

      final phoneticTransfer = SmartTransactionParser.parse(
        rawText: 'transfer 150rb dari sibank ke gopai',
        source: SmartInputSource.voice,
        wallets: wallets,
        categories: categories,
      );
      expect(phoneticTransfer.type, 'transfer');
      expect(phoneticTransfer.amount, 150000);
      expect(phoneticTransfer.walletId, seaBank.id);
      expect(phoneticTransfer.destinationWalletId, gopay.id);
      expect(phoneticTransfer.notes, isNull);
    });

    test('never false-matches short words like "kaos" to "Kas Tunai"', () {
      final cashWallet = baseWallets.first.copyWith(id: 'w_cash', name: 'Kas Tunai');
      final wallets = [...baseWallets, cashWallet];

      final draft = SmartTransactionParser.parse(
        rawText: 'beli sablon kaos 50rb',
        source: SmartInputSource.voice,
        wallets: wallets,
        categories: categories,
        preferredWalletId: baseWallets.first.id,
      );
      expect(draft.walletId, baseWallets.first.id);
      expect(draft.notes, 'Beli sablon kaos');
    });
  });

  group('Tier 2 Hybrid AI Orchestrator', () {
    test('skips AI provider when Tier 1 confidence is high', () async {
      final cashWallet = baseWallets.first.copyWith(id: 'w_cash', name: 'Kas Tunai');
      final wallets = [...baseWallets, cashWallet];
      final ai = _MockAiProvider();

      final result = await HybridSmartTransactionParser.parseAsync(
        rawText: 'pengeluaran 100.000 kas tunai',
        source: SmartInputSource.voice,
        wallets: wallets,
        categories: categories,
        aiProvider: ai,
      );

      expect(ai.called, isFalse);
      expect(result.usedAiFallback, isFalse);
      expect(result.walletId, cashWallet.id);
      expect(result.amount, 100000);
    });

    test('invokes AI provider when Tier 1 confidence is low and merges safely', () async {
      final cashWallet = baseWallets.first.copyWith(id: 'w_cash', name: 'Kas Tunai');
      final wallets = [...baseWallets, cashWallet];
      final ai = _MockAiProvider(
        handler: () => SmartTransactionDraft(
          amount: 45000,
          type: 'expense',
          walletId: cashWallet.id,
          notes: 'Patungan makan siang',
          rawText: 'tadi patungan makan siang pakai uang kertas',
          source: SmartInputSource.voice,
          confidence: 0.95,
          usedAiFallback: true,
        ),
      );

      final result = await HybridSmartTransactionParser.parseAsync(
        rawText: 'tadi patungan makan siang pakai uang kertas',
        source: SmartInputSource.voice,
        wallets: wallets,
        categories: categories,
        aiProvider: ai,
      );

      expect(ai.called, isTrue);
      expect(result.usedAiFallback, isTrue);
      expect(result.amount, 45000);
      expect(result.walletId, cashWallet.id);
      expect(result.notes, 'Patungan makan siang');
    });

    test('falls back gracefully to Tier 1 when AI provider returns null', () async {
      final ai = _MockAiProvider(handler: () => null);

      final result = await HybridSmartTransactionParser.parseAsync(
        rawText: 'beli kopi kenangan tanpa nominal',
        source: SmartInputSource.voice,
        wallets: baseWallets,
        categories: categories,
        aiProvider: ai,
      );

      expect(ai.called, isTrue);
      expect(result.usedAiFallback, isFalse);
      expect(result.notes, 'Beli kopi kenangan tanpa nominal');
    });

    test('invokes AI directly when forceAi is true even if Tier 1 confidence is high', () async {
      final cashWallet = baseWallets.first.copyWith(id: 'w_cash', name: 'Kas Tunai');
      final wallets = [...baseWallets, cashWallet];
      final ai = _MockAiProvider(
        handler: () => SmartTransactionDraft(
          amount: 100000,
          type: 'expense',
          walletId: cashWallet.id,
          notes: 'Kopi pagi kas tunai',
          rawText: 'pengeluaran 100.000 kas tunai',
          source: SmartInputSource.voice,
          confidence: 0.96,
          usedAiFallback: true,
        ),
      );

      final result = await HybridSmartTransactionParser.parseAsync(
        rawText: 'pengeluaran 100.000 kas tunai',
        source: SmartInputSource.voice,
        wallets: wallets,
        categories: categories,
        aiProvider: ai,
        forceAi: true,
      );

      expect(ai.called, isTrue);
      expect(result.usedAiFallback, isTrue);
      expect(result.notes, 'Kopi pagi kas tunai');
    });
  });
}
