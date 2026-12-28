import 'package:drift/native.dart';
import 'package:fibonanci_app/bloc/finance/finance_bloc.dart';
import 'package:fibonanci_app/bloc/finance/finance_event.dart';
import 'package:fibonanci_app/data/database/app_database.dart';
import 'package:fibonanci_app/data/repositories/finance_repository.dart';
import 'package:fibonanci_app/l10n/app_localizations.dart';
import 'package:fibonanci_app/presentation/modals/settings/category_flow_branch_painter.dart';
import 'package:fibonanci_app/presentation/modals/settings/category_flow_tree_math.dart';
import 'package:fibonanci_app/presentation/modals/settings/settings_category_section.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_test/flutter_test.dart';

CategoryEntry _cat(String id, String name, String hex) => CategoryEntry(
  id: id, name: name, type: 'expense', iconName: 'food', colorHex: hex,
  createdAt: DateTime(2026, 1, 1), updatedAt: DateTime(2026, 1, 1), isSynced: false, isDeleted: false,
);

TransactionEntry _tx(String id, String catId, double amt) => TransactionEntry(
  id: id, walletId: 'w1', categoryId: catId, amount: amt, type: 'expense',
  transactionDate: DateTime(2026, 12, 1), source: 'manual',
  createdAt: DateTime(2026, 12, 1), updatedAt: DateTime(2026, 12, 1), isSynced: false, isDeleted: false,
);

void main() {
  test('CategoryFlowTreeData groups Sering/Sesekali/Belum and scales stem weights honestly', () {
    final cats = [_cat('c1', 'Makan', '#FF7052'), _cat('c2', 'Tagihan', '#71D196'), _cat('c3', 'Travel', '#94A3B8')];
    final txs = [
      for (int i = 0; i < 6; i++) _tx('f$i', 'c1', 25000),
      for (int i = 0; i < 2; i++) _tx('o$i', 'c2', 100000),
    ];

    final tree = CategoryFlowTreeData.build(categories: cats, transactions: txs);
    expect(tree.totalTxCount, 8);
    expect(tree.frequent.map((e) => e.category.id), ['c1']);
    expect(tree.occasional.map((e) => e.category.id), ['c2']);
    expect(tree.unused.map((e) => e.category.id), ['c3']);
    expect(tree.branchSharePct(CategoryBranchTier.frequent), 75);
    expect(tree.branchSharePct(CategoryBranchTier.occasional), 25);
    expect(tree.branchSharePct(CategoryBranchTier.unused), 0);
    expect(tree.branchStrokeWidth(CategoryBranchTier.frequent), greaterThan(tree.branchStrokeWidth(CategoryBranchTier.occasional)));
    expect(tree.branchStrokeWidth(CategoryBranchTier.occasional), greaterThan(tree.branchStrokeWidth(CategoryBranchTier.unused)));
  });

  testWidgets('Flow-Tree renders node-matched branch painter, supports tap peek, and Undo restores deleted category', (tester) async {
    tester.view.physicalSize = const Size(400 * 2, 900 * 2);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    final db = AppDatabase(NativeDatabase.memory());
    final repo = DriftFinanceRepository(db);
    final bloc = FinanceBloc(repository: repo)..add(const LoadFinanceData());
    await tester.pumpAndSettle();
    addTearDown(() async {
      await bloc.close();
      await db.close();
    });

    await tester.pumpWidget(MaterialApp(
      locale: const Locale('id'),
      localizationsDelegates: const [
        AppLocalizations.delegate, GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
      ],
      supportedLocales: AppLocalizations.supportedLocales,
      home: BlocProvider.value(
        value: bloc,
        child: Scaffold(
          body: BlocBuilder<FinanceBloc, dynamic>(
            builder: (_, _) => SettingsCategorySection(categories: bloc.state.categories),
          ),
        ),
      ),
    ));
    await tester.pumpAndSettle();

    expect(find.byWidgetPredicate((w) => w is CustomPaint && w.painter is CategoryFlowBranchPainter), findsOneWidget);
    expect(find.text('Sering'), findsOneWidget);
    expect(find.text('Sesekali'), findsOneWidget);
    expect(find.text('Belum'), findsOneWidget);

    final firstCat = bloc.state.categories.firstWhere((c) => !c.isDeleted && c.type == 'expense');
    final capsuleFinder = find.byKey(Key('settings_cat_capsule_${firstCat.id}'));
    await tester.ensureVisible(capsuleFinder);
    await tester.pumpAndSettle();
    await tester.tap(capsuleFinder);
    await tester.pumpAndSettle();

    final deleteFinder = find.byKey(Key('settings_delete_cat_${firstCat.id}'));
    final editFinder = find.byKey(Key('settings_edit_cat_${firstCat.id}'));
    await tester.ensureVisible(deleteFinder);
    await tester.pumpAndSettle();
    expect(editFinder, findsOneWidget);
    expect(deleteFinder, findsOneWidget);
    // Inline action dock blossoms right inside the expanded tapped node (not stuck at tree bottom).
    final nodeTop = tester.getTopLeft(capsuleFinder).dy;
    final nodeBottom = tester.getBottomLeft(capsuleFinder).dy;
    final editTop = tester.getTopLeft(editFinder).dy;
    expect(editTop, greaterThan(nodeTop));
    expect(editTop, lessThan(nodeBottom));
    await tester.tap(deleteFinder);
    await tester.pumpAndSettle();

    expect(find.text('Batal'), findsOneWidget);
    expect(capsuleFinder, findsNothing);

    await tester.tap(find.text('Batal'));
    await tester.pumpAndSettle();

    expect(capsuleFinder, findsOneWidget);
  });
}
