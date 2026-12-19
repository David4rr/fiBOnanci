import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:fibonanci_app/bloc/finance/finance_bloc.dart';
import 'package:fibonanci_app/core/l10n/category_localizer.dart';
import 'package:fibonanci_app/data/database/app_database.dart';
import 'package:fibonanci_app/data/repositories/finance_repository.dart';
import 'package:fibonanci_app/l10n/app_localizations.dart';
import 'package:fibonanci_app/l10n/app_localizations_en.dart';
import 'package:fibonanci_app/l10n/app_localizations_id.dart';
import 'package:fibonanci_app/presentation/modals/settings/category_icon_picker.dart';
import 'package:fibonanci_app/presentation/theme/category_icon_resolver.dart';
import 'package:fibonanci_app/presentation/widgets/common/common_widgets.dart';
import 'package:fibonanci_app/presentation/widgets/smart_voice_confirm_view.dart';
import 'package:fibonanci_app/presentation/widgets/transaction_modal.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

void main() {
  setUpAll(() async {
    await initializeDateFormatting('id_ID', null);
  });

  final now = DateTime.utc(2026, 12, 19);

  CategoryEntry mkCat(String id, String name, String type, {String icon = 'category', bool deleted = false}) =>
      CategoryEntry(
        id: id,
        name: name,
        type: type,
        iconName: icon,
        colorHex: '#6366F1',
        createdAt: now,
        updatedAt: now,
        isSynced: false,
        isDeleted: deleted,
      );

  WalletEntry mkWallet(String id, String name) => WalletEntry(
        id: id,
        name: name,
        type: 'bank',
        balance: 1000000,
        currency: 'IDR',
        colorHex: '#3B82F6',
        iconName: 'banknote',
        createdAt: now,
        updatedAt: now,
        isSynced: false,
        isDeleted: false,
      );

  TransactionEntry mkTx(
    String id,
    String categoryId,
    String type,
    String? notes, {
    String? externalRef,
    String source = 'manual',
    bool deleted = false,
  }) =>
      TransactionEntry(
        id: id,
        walletId: 'w_bca',
        categoryId: categoryId,
        amount: 50000,
        type: type,
        notes: notes,
        source: source,
        externalRef: externalRef,
        transactionDate: now,
        createdAt: now,
        updatedAt: now,
        isSynced: false,
        isDeleted: deleted,
      );

  group('Word-boundary safety & custom short names', () {
    test('prevents substring false matches and excludes transfer sentinel', () {
      final cats = [
        mkCat('11111111-1111-4111-8111-111111111101', 'Makanan & Minuman', 'expense', icon: 'utensils'),
        mkCat('11111111-1111-4111-8111-111111111102', 'Transportasi', 'expense', icon: 'car'),
        mkCat('11111111-1111-4111-8111-111111111106', 'Kesehatan', 'expense', icon: 'heart_pulse'),
        mkCat('11111111-1111-4111-8111-111111111113', 'Rumah & Kos', 'expense', icon: 'home'),
        mkCat('11111111-1111-4111-8111-111111111111', 'Transfer Antar Rekening', 'expense', icon: 'repeat'),
      ];

      expect(
        SmartCategoryMatcher.matchCategory(
          categories: cats, type: 'expense', text: 'kursus memasak 200rb', allowFallback: false,
        ),
        isNull,
      );
      expect(
        SmartCategoryMatcher.matchCategory(
          categories: cats, type: 'expense', text: 'sewa kostum pesta 150rb', allowFallback: false,
        ),
        isNull,
      );
      expect(
        SmartCategoryMatcher.matchCategory(
          categories: cats, type: 'expense', text: 'beli botol plastik 40rb', allowFallback: false,
        ),
        isNull,
      );
      expect(
        SmartCategoryMatcher.matchCategory(
          categories: cats, type: 'expense', text: 'antar jemput anak 30rb', allowFallback: false,
        ),
        isNull,
      );
    });

    test('matches short custom category names directly on word boundaries', () {
      final cats = [
        mkCat('c_gym', 'Gym', 'expense'),
        mkCat('c_kos', 'Kos', 'expense'),
        mkCat('c_spa', 'Spa', 'expense'),
        mkCat('c_pet', 'Pet', 'expense'),
      ];

      expect(SmartCategoryMatcher.matchCategory(categories: cats, type: 'expense', text: 'bayar gym 300rb', allowFallback: false)?.id, 'c_gym');
      expect(SmartCategoryMatcher.matchCategory(categories: cats, type: 'expense', text: 'bayar kos 1.5jt', allowFallback: false)?.id, 'c_kos');
      expect(SmartCategoryMatcher.matchCategory(categories: cats, type: 'expense', text: 'spa santai 200rb', allowFallback: false)?.id, 'c_spa');
      expect(SmartCategoryMatcher.matchCategory(categories: cats, type: 'expense', text: 'vitamin pet 80rb', allowFallback: false)?.id, 'c_pet');
    });
  });

  group('Offline history-based category learning', () {
    late List<CategoryEntry> cats;
    setUp(() {
      cats = [
        mkCat('11111111-1111-4111-8111-111111111101', 'Makanan & Minuman', 'expense', icon: 'utensils'),
        mkCat('11111111-1111-4111-8111-111111111112', 'Kopi & Kafe', 'expense', icon: 'coffee'),
        mkCat('c_hobi', 'Hobi', 'expense'),
        mkCat('c_ngopi', 'Ngopi', 'expense'),
        mkCat('c_income', 'Bonus', 'income'),
      ];
    });

    test('learns custom category from first saved transaction note', () {
      final wallets = [mkWallet('w_bca', 'BCA')];
      final history = [mkTx('t1', 'c_hobi', 'expense', 'Senar gitar')];

      final unmatchedBefore = SmartTransactionParser.parse(
        rawText: 'beli senar gitar 85rb pakai bca',
        source: SmartInputSource.voice,
        wallets: wallets,
        categories: cats,
      );
      expect(unmatchedBefore.categoryId, isNull);

      final learnedAfter = SmartTransactionParser.parse(
        rawText: 'beli senar gitar 85rb pakai bca',
        source: SmartInputSource.voice,
        wallets: wallets,
        categories: cats,
        recentTransactions: history,
      );
      expect(learnedAfter.categoryId, 'c_hobi');
    });

    test('explicit user correction beats stacked keyword clusters for Kopi & Kafe', () {
      final historyExact = [mkTx('t1', 'c_ngopi', 'expense', 'Kopi Kenangan')];
      final resExact = SmartCategoryMatcher.matchCategory(
        categories: cats,
        type: 'expense',
        text: 'beli kopi kenangan 25rb',
        recentTransactions: historyExact,
        allowFallback: false,
      );
      expect(resExact?.id, 'c_ngopi');

      final historySingle = [mkTx('t2', 'c_ngopi', 'expense', 'kopi')];
      expect(
        SmartCategoryMatcher.matchCategory(
          categories: cats,
          type: 'expense',
          text: 'beli kopi 20rb',
          recentTransactions: historySingle,
          allowFallback: false,
        )?.id,
        'c_ngopi',
      );
      expect(
        SmartCategoryMatcher.matchCategory(
          categories: cats,
          type: 'expense',
          text: 'beli kopi kenangan 25rb',
          recentTransactions: historySingle,
          allowFallback: false,
        )?.id,
        '11111111-1111-4111-8111-111111111112',
      );
      final historyRepeatedSingle = [
        mkTx('t2', 'c_ngopi', 'expense', 'kopi'),
        mkTx('t3', 'c_ngopi', 'expense', 'kopi'),
      ];
      expect(
        SmartCategoryMatcher.matchCategory(
          categories: cats,
          type: 'expense',
          text: 'beli kopi kenangan 25rb',
          recentTransactions: historyRepeatedSingle,
          allowFallback: false,
        )?.id,
        'c_ngopi',
      );
    });

    test('ignores deleted, pocket, reimbursement, barter, stopword-only, and wrong-type notes', () {
      final noisyHistory = [
        mkTx('t1', 'c_hobi', 'expense', 'senar gitar', deleted: true),
        mkTx('t2', 'c_hobi', 'expense', 'senar gitar', externalRef: 'pocket_in_abc'),
        mkTx('t3', 'c_hobi', 'expense', 'senar gitar', source: 'reimbursement'),
        mkTx('t4', 'c_hobi', 'expense', 'senar gitar', externalRef: 'barter_xyz'),
        mkTx('t5', 'c_hobi', 'expense', 'bayar transaksi via bca'),
        mkTx('t6', 'c_income', 'income', 'senar gitar'),
      ];

      expect(
        SmartCategoryMatcher.matchCategory(
          categories: cats,
          type: 'expense',
          text: 'beli senar gitar via bca 85rb',
          recentTransactions: noisyHistory,
          allowFallback: false,
        ),
        isNull,
      );
    });
  });

  group('Zero-fallback voice UX', () {
    test('returns null categoryId on unmatched voice even with a single category', () {
      final draft = SmartTransactionParser.parse(
        rawText: 'beli sesuatu misterius 15rb',
        source: SmartInputSource.voice,
        wallets: [mkWallet('w_bca', 'BCA')],
        categories: [mkCat('only_food', 'Makanan & Minuman', 'expense', icon: 'utensils')],
      );
      expect(draft.categoryId, isNull);
    });

    testWidgets('SmartVoiceConfirmView shows Pilih kategori and locks Save until chosen', (tester) async {
      final cats = [
        mkCat('c_food', 'Makanan & Minuman', 'expense', icon: 'utensils'),
        mkCat('c_hobby', 'Hobi', 'expense'),
      ];
      final wallets = [mkWallet('w_bca', 'BCA')];
      SmartTransactionDraft? saved;

      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: SmartVoiceConfirmView(
            initialDraft: SmartTransactionDraft(
              amount: 85000, type: 'expense', walletId: 'w_bca', notes: 'Senar gitar',
              rawText: 'senar gitar 85rb bca', source: SmartInputSource.voice, confidence: 0.9,
            ),
            wallets: wallets,
            categories: cats,
            onConfirm: (d) => saved = d,
            onEditFull: (_) {},
            onClose: () {},
          ),
        ),
      ));

      expect(find.text('Pilih kategori ▾'), findsOneWidget);
      expect(tester.widget<PrimaryActionButton>(find.byKey(const Key('voice_confirm_save_btn'))).onPressed, isNull);

      await tester.tap(find.byKey(const Key('voice_confirm_category')));
      await tester.pump();
      await tester.tap(find.text('Hobi'));
      await tester.pump();

      await tester.tap(find.byKey(const Key('voice_confirm_save_btn')));
      expect(saved?.categoryId, 'c_hobby');
    });

    testWidgets('TransactionModal preserves null category on unmatched draft instead of defaulting', (tester) async {
      final db = AppDatabase(NativeDatabase.memory());
      final repo = DriftFinanceRepository(db);
      final bloc = FinanceBloc(repository: repo);
      addTearDown(() async {
        await bloc.close();
        await db.close();
      });

      final wallets = await repo.getWallets();
      await tester.pumpWidget(
        BlocProvider<FinanceBloc>.value(
          value: bloc,
          child: MaterialApp(
            home: Scaffold(
              body: TransactionModal(
                initialDraft: SmartTransactionDraft(
                  amount: 85000,
                  type: 'expense',
                  walletId: wallets.first.id,
                  notes: 'Senar gitar',
                  rawText: 'senar gitar 85rb',
                  source: SmartInputSource.voice,
                  confidence: 0.8,
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Simpan Transaksi'));
      await tester.pumpAndSettle();
      final txs = await db.select(db.transactions).get();
      expect(txs.where((t) => t.amount == 85000), isEmpty);
    });
  });

  group('Expanded real-world default categories & idempotent migration', () {
    test('seeds 23 categories (16 expense, 6 income, 1 transfer) and classifies real-world inputs', () async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);

      final cats = await db.select(db.categories).get();
      expect(cats.length, 23);
      expect(cats.where((c) => c.type == 'expense' && c.id != '11111111-1111-4111-8111-111111111111').length, 16);
      expect(cats.where((c) => c.type == 'income').length, 6);
      expect(cats.where((c) => c.id == '11111111-1111-4111-8111-111111111111').length, 1);

      for (final c in cats) {
        expect(CategoryIconResolver.mapCategoryIcon(c.iconName, fallback: Icons.error), isNot(Icons.error));
      }

      final cases = <String, (String, String)>{
        '11111111-1111-4111-8111-111111111112': ('expense', 'beli kopi kenangan 25rb'),
        '11111111-1111-4111-8111-111111111113': ('expense', 'bayar kosan bulan ini 1.5jt'),
        '11111111-1111-4111-8111-111111111114': ('expense', 'cicilan kpr bca 3jt'),
        '11111111-1111-4111-8111-111111111115': ('expense', 'tiket pesawat garuda liburan 1.2jt'),
        '11111111-1111-4111-8111-111111111116': ('expense', 'bayar gym fithub 300rb'),
        '11111111-1111-4111-8111-111111111117': ('expense', 'potong rambut di barbershop 45rb'),
        '11111111-1111-4111-8111-111111111123': ('expense', 'beli popok bayi pampers 120rb'),
        '11111111-1111-4111-8111-111111111118': ('expense', 'sedekah masjid 50rb'),
        '11111111-1111-4111-8111-111111111119': ('expense', 'pakan kucing whiskas 75rb'),
        '11111111-1111-4111-8111-111111111120': ('income', 'penjualan toko online 500rb'),
        '11111111-1111-4111-8111-111111111121': ('income', 'terima cashback shopee 25rb'),
      };
      for (final entry in cases.entries) {
        final match = SmartCategoryMatcher.matchCategory(
          categories: cats,
          type: entry.value.$1,
          text: entry.value.$2,
          allowFallback: false,
        );
        expect(match?.id, entry.key, reason: 'input="${entry.value.$2}" got="${match?.name}"');
      }
    });

    test('ensureDefaultCategories inserts missing rows without overwriting renames or resurrecting deletes', () async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);

      // Rename one default, soft-delete another, hard-delete a third to simulate upgrade from older DB.
      await (db.update(db.categories)..where((c) => c.id.equals('11111111-1111-4111-8111-111111111101')))
          .write(const CategoriesCompanion(name: Value('Kuliner')));
      await (db.update(db.categories)..where((c) => c.id.equals('11111111-1111-4111-8111-111111111119')))
          .write(const CategoriesCompanion(isDeleted: Value(true)));
      await (db.delete(db.categories)..where((c) => c.id.equals('11111111-1111-4111-8111-111111111123'))).go();

      await db.ensureDefaultCategories();

      final renamed = await (db.select(db.categories)..where((c) => c.id.equals('11111111-1111-4111-8111-111111111101'))).getSingle();
      final softDeleted = await (db.select(db.categories)..where((c) => c.id.equals('11111111-1111-4111-8111-111111111119'))).getSingle();
      final restoredMissing = await (db.select(db.categories)..where((c) => c.id.equals('11111111-1111-4111-8111-111111111123'))).getSingle();

      expect(renamed.name, 'Kuliner');
      expect(softDeleted.isDeleted, isTrue);
      expect(restoredMissing.name, 'Keluarga & Anak');
    });

    test('CategoryLocalizer localizes unedited defaults in EN/ID and preserves user renames', () {
      final en = AppLocalizationsEn();
      final id = AppLocalizationsId();

      expect(CategoryLocalizer.byL10n(en, id: '11111111-1111-4111-8111-111111111112', rawName: 'Kopi & Kafe'), 'Coffee & Cafe');
      expect(CategoryLocalizer.byL10n(id, id: '11111111-1111-4111-8111-111111111112', rawName: 'Kopi & Kafe'), 'Kopi & Kafe');
      expect(CategoryLocalizer.byL10n(en, id: '11111111-1111-4111-8111-111111111123', rawName: 'Keluarga & Anak'), 'Family & Kids');
      expect(CategoryLocalizer.byL10n(en, id: '11111111-1111-4111-8111-111111111122', rawName: 'Pendapatan Lainnya'), 'Other Income');
      expect(CategoryLocalizer.byL10n(en, id: '11111111-1111-4111-8111-111111111111', rawName: 'Transfer Antar Rekening'), 'Account Transfer');
      // User-renamed default UUID must remain verbatim even in English.
      expect(CategoryLocalizer.byL10n(en, id: '11111111-1111-4111-8111-111111111101', rawName: 'Kuliner'), 'Kuliner');
      expect(CategoryIconResolver.localizedLabel(en, 'spa'), 'Personal Care');
      expect(CategoryIconResolver.localizedLabel(id, 'spa'), 'Perawatan');
      expect(CategoryIconResolver.localizedLabel(en, 'child_care'), 'Family');
      expect(CategoryIconResolver.localizedLabel(en, 'account_balance'), 'Bank & Other');
      expect(CategoryIconResolver.localizedLabel(en, 'card_giftcard'), 'Gifts');
    });

    testWidgets('SmartVoiceConfirmView and CategoryIconPicker switch cleanly to English l10n', (tester) async {
      final cats = [mkCat('11111111-1111-4111-8111-111111111112', 'Kopi & Kafe', 'expense', icon: 'coffee')];
      final wallets = [mkWallet('w_bca', 'BCA')];

      await tester.pumpWidget(MaterialApp(
        locale: const Locale('en'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: Column(
            children: [
              SmartVoiceConfirmView(
                initialDraft: SmartTransactionDraft(
                  amount: 25000, type: 'expense', walletId: 'w_bca',
                  rawText: 'kopi 25rb', source: SmartInputSource.voice, confidence: 0.9,
                ),
                wallets: wallets,
                categories: cats,
                onConfirm: (_) {},
                onEditFull: (_) {},
                onClose: () {},
              ),
              CategoryIconPicker(selectedIcon: 'spa', onIconChanged: (_) {}),
            ],
          ),
        ),
      ));
      await tester.pumpAndSettle();

      expect(find.text('Pick category ▾'), findsOneWidget);
      expect(find.text('Save'), findsOneWidget);
      expect(find.text('Expense'), findsOneWidget);
      expect(find.text('PICK ICON'), findsOneWidget);
      expect(find.text('Personal Care'), findsOneWidget);

      await tester.tap(find.byKey(const Key('voice_confirm_category')));
      await tester.pump();
      expect(find.text('Coffee & Cafe'), findsOneWidget);
    });
  });

  group('Adversarial & boundary edge cases', () {
    test('handles empty, null-byte, punctuation, regex metachars, >5KB notes, and cache cap safely', () {
      final weirdCats = [
        mkCat('c_cpp', 'C++', 'expense'),
        mkCat('c_promo', '[Promo]*? (2026)', 'expense'),
        mkCat('c_food', 'Makanan & Minuman', 'expense', icon: 'utensils'),
      ];
      final junkNotes = [
        '', '   \t\n  ', '\u0000\u0001\u0002', '!!! ??? --- ***', '🍜☕💸', '123456 999',
        'x' * 6000,
      ];
      for (final note in junkNotes) {
        expect(
          SmartCategoryMatcher.matchCategory(
            categories: weirdCats,
            type: 'expense',
            text: note,
            recentTransactions: [mkTx('t_$note', 'c_cpp', 'expense', note)],
            allowFallback: false,
          ),
          isNull,
        );
      }

      // Regex metacharacters in custom category name / note must never throw.
      expect(
        SmartCategoryMatcher.matchCategory(
          categories: weirdCats,
          type: 'expense',
          text: 'kursus [Promo]*? (2026) 500rb',
          allowFallback: false,
        )?.id,
        'c_promo',
      );
      expect(
        SmartCategoryMatcher.matchCategory(
          categories: weirdCats,
          type: 'expense',
          text: 'buku C++ 120rb',
          recentTransactions: [mkTx('t_cpp', 'c_cpp', 'expense', 'buku C++')],
          allowFallback: false,
        )?.id,
        'c_cpp',
      );

      // Exceeding the 512-entry regex cache must clear cleanly without throwing.
      final manyHistory = [
        for (var i = 0; i < 600; i++) mkTx('t_c_$i', 'c_cpp', 'expense', 'tokenxyz$i unikitem$i'),
      ];
      expect(
        SmartCategoryMatcher.matchCategory(
          categories: weirdCats,
          type: 'expense',
          text: 'beli tokenxyz599 unikitem599 10rb',
          recentTransactions: manyHistory,
          allowFallback: false,
        )?.id,
        'c_cpp',
      );
    });

    test('concurrent ensureDefaultCategories calls remain idempotent', () async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      await (db.delete(db.categories)..where((c) => c.id.equals('11111111-1111-4111-8111-111111111123'))).go();
      await Future.wait([
        db.ensureDefaultCategories(),
        db.ensureDefaultCategories(),
        db.ensureDefaultCategories(),
      ]);
      final cats = await db.select(db.categories).get();
      expect(cats.length, 23);
    });
  });
}
