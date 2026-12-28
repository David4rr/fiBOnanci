import 'package:drift/native.dart';
import 'package:fibonanci_app/data/database/app_database.dart';
import 'package:fibonanci_app/data/repositories/finance_repository.dart';
import 'package:fibonanci_app/l10n/app_localizations.dart';
import 'package:fibonanci_app/presentation/theme/app_colors.dart';
import 'package:fibonanci_app/presentation/widgets/common/common_widgets.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';

Widget _wrap(Widget child, {Locale locale = const Locale('id')}) => MaterialApp(
  locale: locale,
  localizationsDelegates: const [
    AppLocalizations.delegate,
    GlobalMaterialLocalizations.delegate,
    GlobalWidgetsLocalizations.delegate,
    GlobalCupertinoLocalizations.delegate,
  ],
  supportedLocales: AppLocalizations.supportedLocales,
  home: Scaffold(body: Padding(padding: const EdgeInsets.all(20), child: child)),
);

void main() {
  late AppDatabase db;
  late List<WalletEntry> wallets;
  late List<CategoryEntry> expenseCats;

  setUp(() async {
    db = AppDatabase(NativeDatabase.memory());
    final allWallets = await DriftFinanceRepository(db).getWallets();
    final now = DateTime.now();
    wallets = [
      WalletEntry(id: 'w_bca', profileId: 'default_profile_1', name: 'BCA', type: 'bank', currency: 'IDR', balance: 4200000, colorHex: '#38BDF8', iconName: 'bank', createdAt: now, updatedAt: now, isSynced: false, isDeleted: false),
      WalletEntry(id: 'w_gopay', profileId: 'default_profile_1', name: 'GoPay', type: 'ewallet', currency: 'IDR', balance: 350000, colorHex: '#71D196', iconName: 'wallet', createdAt: now, updatedAt: now, isSynced: false, isDeleted: false),
      ...allWallets,
    ];
    final allCats = await db.select(db.categories).get();
    expenseCats = allCats.where((c) => c.type == 'expense' && c.id != '11111111-1111-4111-8111-111111111111').toList();
  });

  tearDown(() async {
    AppColors.updateBrightness(Brightness.dark);
    await db.close();
  });

  testWidgets('QuickWalletRow shows compact balance only on active pill and handles 1-tap selection', (tester) async {
    String selected = 'w_bca';
    await tester.pumpWidget(_wrap(StatefulBuilder(
      builder: (_, setState) => QuickWalletRow(
        label: 'Rekening',
        wallets: wallets,
        selectedWalletId: selected,
        onSelected: (id) => setState(() => selected = id),
      ),
    )));
    await tester.pumpAndSettle();

    expect(find.text('4,2jt'), findsOneWidget);
    expect(find.text('350rb'), findsNothing);

    await tester.tap(find.byKey(const Key('tx_wallet_option_w_gopay')));
    await tester.pumpAndSettle();

    expect(selected, 'w_gopay');
    expect(find.text('350rb'), findsOneWidget);
    expect(find.text('4,2jt'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('QuickCategoryOrbs shows 5 orbs collapsed and expands all inline on Semua tap', (tester) async {
    String selected = expenseCats.first.id;
    await tester.pumpWidget(_wrap(StatefulBuilder(
      builder: (_, setState) => QuickCategoryOrbs(
        categories: expenseCats,
        selectedCategoryId: selected,
        onSelected: (id) => setState(() => selected = id),
      ),
    )));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('tx_category_expand_toggle')), findsOneWidget);
    expect(find.text('Semua'), findsOneWidget);
    expect(find.byKey(Key('tx_category_option_${expenseCats.last.id}')), findsNothing);

    await tester.tap(find.byKey(const Key('tx_category_expand_toggle')));
    await tester.pumpAndSettle();

    expect(find.text('Ringkas'), findsOneWidget);
    expect(find.byKey(Key('tx_category_option_${expenseCats.last.id}')), findsOneWidget);

    final firstIdBefore = expenseCats.first.id;
    final targetId = expenseCats.last.id;
    final firstPosBefore = tester.getTopLeft(find.byKey(Key('tx_category_option_$firstIdBefore')));
    final targetPosBefore = tester.getTopLeft(find.byKey(Key('tx_category_option_$targetId')));

    await tester.tap(find.byKey(Key('tx_category_option_$targetId')));
    await tester.pumpAndSettle();
    expect(selected, targetId);
    // Expanded grid order must stay stable (no teleporting selected item to index 0).
    expect(tester.getTopLeft(find.byKey(Key('tx_category_option_$firstIdBefore'))), firstPosBefore);
    expect(tester.getTopLeft(find.byKey(Key('tx_category_option_$targetId'))), targetPosBefore);

    // Collapsing keeps the selected distant category visible without shifting index 0.
    await tester.tap(find.byKey(const Key('tx_category_expand_toggle')));
    await tester.pumpAndSettle();
    expect(find.byKey(Key('tx_category_option_$firstIdBefore')), findsOneWidget);
    expect(find.byKey(Key('tx_category_option_$targetId')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('QuickCategoryOrbs pins selected distant category inside first row', (tester) async {
    final target = expenseCats.last;
    final ordered = sortCategoriesByUsage(expenseCats, const [], selectedCategoryId: target.id, pinSelectedFirst: true);
    expect(ordered.first.id, target.id);
  });

  testWidgets('SlideToDeleteButton ignores single tap and only deletes on slide past 75%', (tester) async {
    int deleteCalls = 0;
    await tester.pumpWidget(_wrap(SlideToDeleteButton(
      label: 'Geser untuk hapus transaksi',
      onSlideComplete: () => deleteCalls++,
    )));
    await tester.pumpAndSettle();

    await tester.tap(find.byType(SlideToDeleteButton));
    await tester.pumpAndSettle(const Duration(milliseconds: 400));
    expect(deleteCalls, 0);

    await tester.drag(find.byType(SlideToDeleteButton), const Offset(680, 0));
    await tester.pumpAndSettle(const Duration(milliseconds: 500));
    expect(deleteCalls, 1);
  });

  testWidgets('QuickWalletRow and QuickCategoryOrbs render cleanly in Light Soft Sage at 360px', (tester) async {
    tester.view.physicalSize = const Size(360 * 2, 780 * 2);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
    AppColors.updateBrightness(Brightness.light);

    await tester.pumpWidget(_wrap(Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        QuickWalletRow(label: 'Rekening', wallets: wallets, selectedWalletId: 'w_bca', onSelected: (_) {}),
        const SizedBox(height: 16),
        QuickCategoryOrbs(categories: expenseCats, selectedCategoryId: expenseCats.first.id, onSelected: (_) {}),
      ],
    )));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
