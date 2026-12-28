import 'package:fibonanci_app/core/notifications/in_app_notification_storage.dart';
import 'package:fibonanci_app/bloc/finance/finance_bloc.dart';
import 'package:fibonanci_app/bloc/finance/finance_event.dart';
import 'package:fibonanci_app/data/database/app_database.dart';
import 'package:fibonanci_app/data/repositories/finance_repository.dart';
import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:fibonanci_app/presentation/screens/dashboard/dashboard_cashflow_sheets.dart';
import 'package:fibonanci_app/presentation/widgets/common/modal_sheet_scaffold.dart';
import 'package:fibonanci_app/presentation/modals/settle_receivable_sheet.dart';
import 'package:fibonanci_app/domain/services/dashboard_cashflow_insight_service.dart';
import 'package:fibonanci_app/domain/services/split_bill_service.dart';
import 'package:fibonanci_app/l10n/app_localizations.dart';
import 'package:fibonanci_app/presentation/screens/dashboard/dashboard_cashflow_ledger_card.dart';
import 'package:fibonanci_app/presentation/screens/dashboard/dashboard_split_bill_strip.dart';
import 'package:fibonanci_app/presentation/widgets/dashboard/empty_vault_ledger_illustration.dart';
import 'package:fibonanci_app/presentation/screens/dashboard/dashboard_header.dart';
import 'package:fibonanci_app/presentation/screens/dashboard/dashboard_history_section.dart';
import 'package:fibonanci_app/presentation/screens/history/expense_history_app_bar.dart';
import 'package:fibonanci_app/presentation/screens/history/expense_history_deck_view.dart';
import 'package:fibonanci_app/presentation/screens/wallet_detail/wallet_detail_actions_and_chart.dart';
import 'package:fibonanci_app/presentation/widgets/inline_cashflow_strip.dart';
import 'package:fibonanci_app/presentation/widgets/overlapping_deck_item.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:intl/intl.dart';

void main() {
  setUpAll(() => initializeDateFormatting('id_ID', null));

  final now = DateTime.now();
  WalletEntry wallet({String id = 'w1', String name = 'SeaBank', String type = 'bank'}) => WalletEntry(
        id: id, profileId: 'p1', name: name, type: type, balance: 500000, currency: 'IDR',
        colorHex: '#26D9D9', iconName: 'bank', createdAt: now, updatedAt: now, isSynced: false, isDeleted: false,
      );

  CategoryEntry cat(String id, String name) => CategoryEntry(
        id: id, name: name, type: 'expense', iconName: 'utensils', colorHex: '#EF4444',
        createdAt: now, updatedAt: now, isSynced: false, isDeleted: false,
      );

  TransactionEntry tx(
    String id, String type, double amount, {
    String walletId = 'w1', String catId = 'c1', String source = 'manual',
    String? externalRef, String? destinationWalletId, bool isDeleted = false,
  }) =>
      TransactionEntry(
        id: id, profileId: 'p1', walletId: walletId, categoryId: catId, amount: amount, type: type,
        destinationWalletId: destinationWalletId, notes: 'Test $id', transactionDate: now, source: source,
        externalRef: externalRef, createdAt: now, updatedAt: now, isSynced: false, isDeleted: isDeleted,
      );

  ReceivableEntry rec(String id, String txId, double amount, {String name = 'Budi'}) => ReceivableEntry(
        id: id, profileId: 'p1', transactionId: txId, debtorName: name, amount: amount,
        isSettled: false, createdAt: now, updatedAt: now, isSynced: false, isDeleted: false,
      );

  Widget wrap(Widget child) => MaterialApp(
        locale: const Locale('id'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(body: child),
      );

  test('InlineCashflowTotals excludes reimbursements, pockets, transfers, deleted, non-finite, and applies split shares globally', () {
    final txs = [
      tx('t_in', 'income', 150000),
      tx('t_reimb', 'income', 50000, source: SplitBillService.reimbursementSource, externalRef: 'reimburse_r1'),
      tx('t_exp_split', 'expense', 100000),
      tx('t_barter', 'expense', 35000, source: SplitBillService.barterSource, externalRef: 'barter_r2'),
      tx('t_tf', 'transfer', 75000, destinationWalletId: 'w2'),
      tx('t_pocket', 'expense', 40000, externalRef: 'pocket_p1'),
      tx('t_del', 'expense', 99000, isDeleted: true),
      tx('t_nan', 'income', double.nan),
      tx('t_neg', 'expense', -5000),
      tx('t_zero', 'income', 0),
    ];
    final totals = InlineCashflowTotals.fromTransactions(txs, receivables: [rec('r1', 't_exp_split', 35000)]);
    expect(totals.income, 150000);
    expect(totals.expense, 100000);
    expect(totals.net, 50000);
  });

  test('InlineCashflowTotals walletId mode accurately counts wallet transfers, pocket withdrawals, and excludes barter debits', () {
    final txs = [
      tx('t_in', 'income', 200000, walletId: 'w1'),
      tx('t_tf_in', 'transfer', 120000, walletId: 'w2', destinationWalletId: 'w1'),
      tx('t_tf_out', 'transfer', 80000, walletId: 'w1', destinationWalletId: 'w2'),
      tx('t_self_tf', 'transfer', 50000, walletId: 'w1', destinationWalletId: 'w1'),
      tx('t_pocket_out', 'transfer', 30000, walletId: 'w1', externalRef: 'pocket_out_p1'),
      tx('t_pocket_in', 'transfer', 45000, walletId: 'w1', externalRef: 'pocket_in_p1'),
      tx('t_exp', 'expense', 60000, walletId: 'w1'),
      tx('t_barter', 'expense', 25000, walletId: 'w1', source: SplitBillService.barterSource, externalRef: 'barter_r1'),
    ];
    final w1Totals = InlineCashflowTotals.fromTransactions(txs, walletId: 'w1');
    expect(w1Totals.income, 350000);
    expect(w1Totals.expense, 185000);
  });

  testWidgets('InlineCashflowStrip shows non-zero only by default and both when showZero=true', (tester) async {
    await tester.pumpWidget(wrap(const InlineCashflowStrip(income: 0, expense: 45000)));
    expect(find.byKey(const Key('inline_cashflow_in')), findsNothing);
    expect(find.byKey(const Key('inline_cashflow_out')), findsOneWidget);

    await tester.pumpWidget(wrap(const InlineCashflowStrip(income: 0, expense: 45000, showZero: true)));
    expect(find.byKey(const Key('inline_cashflow_in')), findsOneWidget);
    expect(find.byKey(const Key('inline_cashflow_out')), findsOneWidget);
  });

  testWidgets('DashboardHistorySection renders V2 ledger card, visible Split Bill strip, and bare Riwayat header above deck', (tester) async {
    tester.view.physicalSize = const Size(400 * 2, 900 * 2);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
    final txs = [
      tx('i1', 'income', 150000),
      tx('e1', 'expense', 65000, catId: 'c1'),
      tx('e2', 'expense', 20000, catId: 'c2'),
      tx('e3', 'expense', 15000, catId: 'c3'),
      tx('e4', 'expense', 10000, catId: 'c1'),
    ];
    final w = wallet();
    final cats = [cat('c1', 'Makan'), cat('c2', 'Kopi'), cat('c3', 'Transportasi'), cat('c4', 'Belanja'), cat('c5', 'Tagihan')];
    final recs = [rec('r1', 'e1', 30000, name: 'Budi'), rec('r2', 'e1', 20000, name: 'Ani')];

    await tester.pumpWidget(wrap(SingleChildScrollView(
      child: DashboardHistorySection(
        searchQuery: '', isFiltering: false, filteredTransactions: txs, allTransactions: txs,
        wallets: [w], categories: cats, receivables: recs, monthlyIncomeTarget: 5000000,
      ),
    )));
    await tester.pumpAndSettle();

    expect(find.byType(DashboardCashflowLedgerCard), findsOneWidget);
    expect(find.byKey(const Key('dashboard_card_earning')), findsOneWidget);
    expect(find.byKey(const Key('dashboard_card_spending')), findsOneWidget);
    expect(find.byKey(const Key('dashboard_card_split')), findsOneWidget);
    expect(tester.widget<Text>(find.byKey(const Key('inline_cashflow_in'))).data, '+Rp 150.000');
    expect(tester.widget<Text>(find.byKey(const Key('inline_cashflow_out'))).data, '-Rp 60.000');
    expect(find.text('Net +Rp 90.000'), findsOneWidget);
    expect(find.text('Rp 50.000'), findsOneWidget);
    expect(find.textContaining('Budi'), findsOneWidget);
    expect(find.text('Riwayat'), findsOneWidget);
    expect(find.text('5 hari ini'), findsOneWidget);

    // Cashflow card and Split Bill strip MUST sit cleanly ABOVE the transaction deck.
    final barBottom = tester.getBottomLeft(find.byKey(const Key('dashboard_cashflow_summary_bar'))).dy;
    final splitBottom = tester.getBottomLeft(find.byKey(const Key('dashboard_card_split'))).dy;
    final deckTop = tester.getTopLeft(find.byType(Hero)).dy;
    expect(barBottom, lessThanOrEqualTo(deckTop));
    expect(splitBottom, lessThanOrEqualTo(deckTop));

    // Deck uses exact unclipped natural height (zero ClipRect wrapping Hero / cutting off card 5).
    final deckHeroHeight = tester.getSize(find.byType(Hero)).height;
    expect(deckHeroHeight, OverlappingDeckItem.naturalDeckHeight(5, bottomPadding: 14.0));
    expect(find.descendant(of: find.byType(DashboardHistorySection), matching: find.byWidgetPredicate((w) => w is ClipRect && w.child is Hero)), findsNothing);

    // ExpenseHistoryAppBar still renders inline totals cleanly without duplicate strip in deck.
    final dayKey = '${now.year.toString().padLeft(4, '0')}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
    await tester.pumpWidget(wrap(Column(children: [
      ExpenseHistoryAppBar(
        totalFiltered: 65000, incomeTotal: 150000, expenseTotal: 65000, showBothFlows: true,
        currencyFormatter: NumberFormat.currency(locale: 'id_ID', symbol: 'Rp ', decimalDigits: 0),
      ),
      ExpenseHistoryDeckView(
        isFiltering: false, searchQuery: '', filtered: txs.take(2).toList(),
        sortedDays: [dayKey], currentDayKey: dayKey, currentDayTxs: txs.take(2).toList(),
        allTransactions: txs.take(2).toList(), wallets: [w],
      ),
    ])));
    await tester.pumpAndSettle();
    expect(tester.widget<Text>(find.byKey(const Key('inline_cashflow_in'))).data, '+Rp 150.000');
    expect(tester.widget<Text>(find.byKey(const Key('inline_cashflow_out'))).data, '-Rp 65.000');
    expect(find.descendant(of: find.byType(ExpenseHistoryDeckView), matching: find.byType(InlineCashflowStrip)), findsNothing);
  });

  testWidgets('DashboardCashflowLedgerCard masks figures when isBalanceHidden and handles narrow 320px viewports cleanly', (tester) async {
    tester.view.physicalSize = const Size(320 * 2, 700 * 2);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    final insight = DashboardCashflowInsightService.compute(
      earning: 125500000, spending: 48750000, filteredTransactions: const [], allTransactions: const [],
      wallets: const [], categories: const [], receivables: const [],
      isFiltering: false, monthlyIncomeTarget: 200000000,
    );

    await tester.pumpWidget(wrap(DashboardCashflowLedgerCard(insight: insight, isBalanceHidden: true)));
    await tester.pumpAndSettle();
    expect(find.textContaining('••••'), findsWidgets);
    expect(find.text('+Rp 125.500.000'), findsNothing);
    expect(tester.takeException(), isNull);

    await tester.pumpWidget(wrap(DashboardCashflowLedgerCard(insight: insight, isBalanceHidden: false)));
    await tester.pumpAndSettle();
    expect(find.text('+Rp 125.500.000'), findsOneWidget);
    expect(find.text('-Rp 48.750.000'), findsOneWidget);
    expect(find.text('Net +Rp 76.750.000'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('WalletDetailActionsAndChart shows static 30-day totals above chart without tapping', (tester) async {
    final w = wallet();
    final txs = [tx('i1', 'income', 300000), tx('e1', 'expense', 120000)];
    await tester.pumpWidget(wrap(WalletDetailActionsAndChart(wallet: w, cardColor: const Color(0xFF26D9D9), transactions: txs)));
    await tester.pumpAndSettle();
    expect(find.text('+Rp 300.000'), findsOneWidget);
    expect(find.text('-Rp 120.000'), findsOneWidget);
    expect(find.text('30 hari terakhir'), findsOneWidget);
  });

  testWidgets('DashboardHeader morphs 3-dot pill on tap, auto-collapses after 5s, and expands on new unread notification', (tester) async {
    final prevUnread = InAppNotificationStorage.unreadCountNotifier.value;
    InAppNotificationStorage.unreadCountNotifier.value = 0;
    addTearDown(() => InAppNotificationStorage.unreadCountNotifier.value = prevUnread);

    var toggled = 0;
    await tester.pumpWidget(wrap(DashboardHeader(
      username: 'Tester',
      walletCount: 1,
      txCount: 2,
      isBalanceHidden: false,
      onToggleBalanceVisibility: () => toggled++,
    )));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('dashboard_action_morph_pill')), findsOneWidget);
    expect(find.byIcon(Icons.visibility_outlined), findsNothing);
    expect(find.byKey(const Key('dashboard_unread_morph_dot')), findsNothing);

    await tester.tap(find.byKey(const Key('dashboard_action_morph_pill')));
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.visibility_outlined), findsOneWidget);
    await tester.tap(find.byKey(const Key('dashboard_toggle_balance_visibility')));
    await tester.pump();
    expect(toggled, 1);

    await tester.pumpWidget(wrap(DashboardHeader(
      username: 'Tester',
      walletCount: 1,
      txCount: 2,
      isBalanceHidden: true,
      onToggleBalanceVisibility: () => toggled++,
    )));
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.visibility_off_outlined), findsOneWidget);

    // Auto-collapses after 5 seconds of inactivity.
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.visibility_off_outlined), findsNothing);

    // Incoming notification expands the bar and shows the gliding unread dot,
    // then collapses after 5 s leaving the dot parked on the rightmost dot.
    InAppNotificationStorage.unreadCountNotifier.value = 1;
    await tester.pump();
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.inbox_outlined), findsOneWidget);
    expect(find.byKey(const Key('dashboard_unread_morph_dot')), findsOneWidget);

    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.inbox_outlined), findsNothing);
    expect(find.byKey(const Key('dashboard_unread_morph_dot')), findsOneWidget);
  });

  testWidgets('DashboardSplitBillStrip handles 5 long-name receivables at 320px width without overflow', (tester) async {
    tester.view.physicalSize = const Size(320 * 2, 700 * 2);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    final recs = List.generate(
      5,
      (i) => rec('r$i', 'e1', (i + 1) * 25000, name: 'Teman Nama Sangat Panjang $i'),
    );

    await tester.pumpWidget(wrap(Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: DashboardSplitBillStrip(pendingReceivables: recs, isBalanceHidden: false),
    )));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('dashboard_card_split')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Dashboard stacked deck drags internally to dock cards at 14px spacing like ExpenseHistory', (tester) async {
    tester.view.physicalSize = const Size(390 * 2, 844 * 2);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    final w = wallet();
    final txs = [
      tx('t1', 'income', 2000000),
      tx('t2', 'expense', 100000),
      tx('t3', 'expense', 550000),
      tx('t4', 'income', 3000000),
    ];

    await tester.pumpWidget(wrap(SingleChildScrollView(
      child: DashboardHistorySection(
        searchQuery: '', isFiltering: false, filteredTransactions: txs, allTransactions: txs, wallets: [w],
      ),
    )));
    await tester.pumpAndSettle();

    // At rest, cards sit unclipped at full 85px step.
    expect(tester.getTopLeft(find.byKey(const ValueKey('t2'))).dy - tester.getTopLeft(find.byKey(const ValueKey('t1'))).dy, closeTo(85.0, 0.01));

    // Drag up directly inside the deck -> cards dock tightly at 14px Passbook step.
    await tester.drag(find.byKey(const ValueKey('t2')), const Offset(0, -300));
    await tester.pumpAndSettle();
    final dy1 = tester.getTopLeft(find.byKey(const ValueKey('t1'))).dy;
    final dy2 = tester.getTopLeft(find.byKey(const ValueKey('t2'))).dy;
    final dy3 = tester.getTopLeft(find.byKey(const ValueKey('t3'))).dy;
    expect(dy2 - dy1, 14.0);
    expect(dy3 - dy2, 14.0);
    expect(tester.takeException(), isNull);
  });

  testWidgets('DashboardCashflowLedgerCard interactive category legend switches Keluar figure inline and resets on second tap', (tester) async {
    tester.view.physicalSize = const Size(390 * 2, 700 * 2);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    final w = wallet();
    final cats = [cat('c1', 'Makan'), cat('c2', 'Transport')];
    final txs = [tx('e1', 'expense', 60000, catId: 'c1'), tx('e2', 'expense', 40000, catId: 'c2')];
    final insight = DashboardCashflowInsightService.compute(
      earning: 0, spending: 100000, filteredTransactions: txs, allTransactions: txs,
      wallets: [w], categories: cats, receivables: const [], isFiltering: false,
    );

    await tester.pumpWidget(wrap(DashboardCashflowLedgerCard(insight: insight)));
    await tester.pumpAndSettle();
    expect(tester.widget<Text>(find.byKey(const Key('inline_cashflow_out'))).data, '-Rp 100.000');

    await tester.tap(find.byKey(const Key('spending_cat_bar_0')));
    await tester.pumpAndSettle();
    expect(tester.widget<Text>(find.byKey(const Key('inline_cashflow_out'))).data, '-Rp 60.000');

    await tester.tap(find.byKey(const Key('spending_cat_bar_0')));
    await tester.pumpAndSettle();
    expect(tester.widget<Text>(find.byKey(const Key('inline_cashflow_out'))).data, '-Rp 100.000');
    expect(tester.takeException(), isNull);
  });

  testWidgets('DashboardHistorySection shows EmptyVaultLedgerIllustration when no transactions today', (tester) async {
    await tester.pumpWidget(wrap(DashboardHistorySection(
      searchQuery: '', isFiltering: false, filteredTransactions: const [], allTransactions: const [], wallets: [wallet()],
    )));
    await tester.pumpAndSettle();
    expect(find.byType(EmptyVaultLedgerIllustration), findsOneWidget);
    expect(find.text('Belum ada transaksi hari ini'), findsOneWidget);
    expect(find.text('Ketuk + untuk catat manual, suara, atau foto struk.'), findsOneWidget);
  });

  testWidgets('SplitReceivablesSheet settles inline via SmoothPageView without stacking a second modal', (tester) async {
    tester.view.physicalSize = const Size(390 * 2, 844 * 2);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    final db = AppDatabase(NativeDatabase.memory());
    addTearDown(db.close);
    final repo = DriftFinanceRepository(db);
    final bloc = FinanceBloc(repository: repo)..add(const LoadFinanceData());
    addTearDown(bloc.close);
    await bloc.stream.firstWhere((s) => s.wallets.isNotEmpty);
    final wId = bloc.state.wallets.first.id;
    await db.into(db.receivables).insert(ReceivablesCompanion.insert(
      id: 'rec_inline_1', profileId: Value(bloc.state.profile.id), transactionId: 'tx_dummy',
      debtorName: 'Budi', amount: 50000, createdAt: now, updatedAt: now,
    ));
    await bloc.stream.firstWhere((s) => s.pendingReceivables.isNotEmpty);

    await tester.pumpWidget(BlocProvider.value(
      value: bloc,
      child: MaterialApp(
        locale: const Locale('id'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: Builder(
            builder: (ctx) => TextButton(
              onPressed: () => showSplitReceivablesSheet(ctx),
              child: const Text('Open Split'),
            ),
          ),
        ),
      ),
    ));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Open Split'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('receivable_row_rec_inline_1')), findsOneWidget);

    await tester.tap(find.byKey(const Key('receivable_row_rec_inline_1')));
    await tester.pumpAndSettle();
    expect(find.byType(SettleReceivableSheet), findsOneWidget);
    expect(find.byType(ModalSheetScaffold), findsNothing);
    expect(find.byIcon(Icons.keyboard_arrow_left_rounded), findsOneWidget);
    expect(wId.isNotEmpty, isTrue);

    await tester.tap(find.byIcon(Icons.keyboard_arrow_left_rounded));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('receivable_row_rec_inline_1')), findsOneWidget);
  });

  testWidgets('DashboardHistorySection renders all today transactions without 5-card cap or cutoff', (tester) async {
    tester.view.physicalSize = const Size(390 * 2, 844 * 2);
    tester.view.devicePixelRatio = 2.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    final w = wallet();
    final txs = [
      for (var i = 1; i <= 8; i++) tx('t$i', i == 1 ? 'income' : 'expense', i * 10000.0),
    ];

    await tester.pumpWidget(wrap(SingleChildScrollView(
      child: DashboardHistorySection(
        searchQuery: '', isFiltering: false, filteredTransactions: txs, allTransactions: txs, wallets: [w],
      ),
    )));
    await tester.pumpAndSettle();

    for (var i = 1; i <= 8; i++) {
      expect(find.byKey(ValueKey('t$i')), findsOneWidget);
    }

    final heroBottom = tester.getBottomLeft(find.byType(Hero)).dy;
    final lastCardBottom = tester.getBottomLeft(find.byKey(const ValueKey('t8'))).dy;
    expect(tester.getSize(find.byType(Hero)).height, OverlappingDeckItem.naturalDeckHeight(8, bottomPadding: 14.0));
    expect(lastCardBottom, lessThanOrEqualTo(heroBottom));
    expect(find.descendant(of: find.byType(DashboardHistorySection), matching: find.byWidgetPredicate((w) => w is ClipRect && w.child is Hero)), findsNothing);

    await tester.ensureVisible(find.byKey(const ValueKey('t8')));
    await tester.tap(find.byKey(const ValueKey('t8')));
    await tester.pumpAndSettle();
    expect(tester.getSize(find.byType(Hero)).height, OverlappingDeckItem.naturalDeckHeight(8, expandedIndex: 7, bottomPadding: 14.0));
    expect(tester.getBottomLeft(find.byKey(const ValueKey('t8'))).dy, lessThanOrEqualTo(tester.getBottomLeft(find.byType(Hero)).dy));
    expect(tester.takeException(), isNull);
  });
}
