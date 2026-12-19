import 'package:fibonanci_app/data/database/app_database.dart';
import 'package:fibonanci_app/domain/services/split_bill_service.dart';
import 'package:fibonanci_app/l10n/app_localizations.dart';
import 'package:fibonanci_app/presentation/screens/dashboard/dashboard_history_section.dart';
import 'package:fibonanci_app/presentation/screens/history/expense_history_app_bar.dart';
import 'package:fibonanci_app/presentation/screens/history/expense_history_deck_view.dart';
import 'package:intl/intl.dart';
import 'package:fibonanci_app/presentation/screens/wallet_detail/wallet_detail_actions_and_chart.dart';
import 'package:fibonanci_app/presentation/widgets/inline_cashflow_strip.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

void main() {
  setUpAll(() => initializeDateFormatting('id_ID', null));

  final now = DateTime.now();
  WalletEntry wallet() => WalletEntry(
        id: 'w1',
        profileId: 'p1',
        name: 'SeaBank',
        type: 'bank',
        balance: 500000,
        currency: 'IDR',
        colorHex: '#26D9D9',
        iconName: 'bank',
        createdAt: now,
        updatedAt: now,
        isSynced: false,
        isDeleted: false,
      );

  TransactionEntry tx(
    String id,
    String type,
    double amount, {
    String source = 'manual',
    String? externalRef,
    String? destinationWalletId,
    bool isDeleted = false,
  }) =>
      TransactionEntry(
        id: id,
        profileId: 'p1',
        walletId: 'w1',
        categoryId: 'c1',
        amount: amount,
        type: type,
        destinationWalletId: destinationWalletId,
        notes: 'Test $id',
        transactionDate: now,
        source: source,
        externalRef: externalRef,
        createdAt: now,
        updatedAt: now,
        isSynced: false,
        isDeleted: isDeleted,
      );

  ReceivableEntry rec(String txId, double amount) => ReceivableEntry(
        id: 'r1',
        profileId: 'p1',
        transactionId: txId,
        debtorName: 'Budi',
        amount: amount,
        isSettled: false,
        createdAt: now,
        updatedAt: now,
        isSynced: false,
        isDeleted: false,
      );

  Widget wrap(Widget child) => MaterialApp(
        locale: const Locale('id'),
        localizationsDelegates: AppLocalizations.localizationsDelegates,
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(body: child),
      );

  test('InlineCashflowTotals excludes reimbursements, pockets, transfers, deleted, and applies split shares', () {
    final txs = [
      tx('t_in', 'income', 150000),
      tx('t_reimb', 'income', 50000, source: SplitBillService.reimbursementSource, externalRef: 'reimburse_r1'),
      tx('t_exp_split', 'expense', 100000),
      tx('t_barter', 'expense', 35000, source: SplitBillService.barterSource, externalRef: 'barter_r2'),
      tx('t_tf', 'transfer', 75000, destinationWalletId: 'w2'),
      tx('t_pocket', 'expense', 40000, externalRef: 'pocket_p1'),
      tx('t_del', 'expense', 99000, isDeleted: true),
    ];
    final totals = InlineCashflowTotals.fromTransactions(txs, receivables: [rec('t_exp_split', 35000)]);
    expect(totals.income, 150000);
    // 100k - 35k split share + 35k barter offset = 100k true expense
    expect(totals.expense, 100000);
  });

  testWidgets('InlineCashflowStrip shows non-zero only by default and both when showZero=true', (tester) async {
    await tester.pumpWidget(wrap(const InlineCashflowStrip(income: 0, expense: 45000)));
    expect(find.byKey(const Key('inline_cashflow_in')), findsNothing);
    expect(find.byKey(const Key('inline_cashflow_out')), findsOneWidget);

    await tester.pumpWidget(wrap(const InlineCashflowStrip(income: 0, expense: 45000, showZero: true)));
    expect(find.byKey(const Key('inline_cashflow_in')), findsOneWidget);
    expect(find.byKey(const Key('inline_cashflow_out')), findsOneWidget);
    expect(
      find.descendant(
        of: find.byType(InlineCashflowStrip),
        matching: find.byWidgetPredicate(
          (w) => w is Container && w.decoration is BoxDecoration && (w.decoration as BoxDecoration).shape == BoxShape.circle,
        ),
      ),
      findsNothing,
    );
  });

  testWidgets('DashboardHistorySection and ExpenseHistoryDeckView show daily totals inline', (tester) async {
    final txs = [tx('i1', 'income', 150000), tx('e1', 'expense', 65000)];
    final w = wallet();

    await tester.pumpWidget(wrap(SingleChildScrollView(
      child: DashboardHistorySection(
        searchQuery: '',
        isFiltering: false,
        filteredTransactions: txs,
        allTransactions: txs,
        wallets: [w],
      ),
    )));
    await tester.pumpAndSettle();
    expect(tester.widget<Text>(find.byKey(const Key('inline_cashflow_in'))).data, '+Rp 150.000');
    expect(tester.widget<Text>(find.byKey(const Key('inline_cashflow_out'))).data, '-Rp 65.000');
    expect(find.text('Hari ini'), findsOneWidget);
    final deckBottom = tester.getBottomLeft(find.byType(Hero)).dy;
    final stripTop = tester.getTopLeft(find.byType(InlineCashflowStrip)).dy;
    expect(stripTop, greaterThanOrEqualTo(deckBottom));

    final dayKey = '${now.year.toString().padLeft(4, '0')}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
    await tester.pumpWidget(wrap(Column(children: [
      ExpenseHistoryAppBar(
        totalFiltered: 65000,
        incomeTotal: 150000,
        expenseTotal: 65000,
        showBothFlows: true,
        currencyFormatter: NumberFormat.currency(locale: 'id_ID', symbol: 'Rp ', decimalDigits: 0),
      ),
      ExpenseHistoryDeckView(
        isFiltering: false,
        searchQuery: '',
        filtered: txs,
        sortedDays: [dayKey],
        currentDayKey: dayKey,
        currentDayTxs: txs,
        allTransactions: txs,
        wallets: [w],
      ),
    ])));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('inline_cashflow_in')), findsOneWidget);
    expect(find.byKey(const Key('inline_cashflow_out')), findsOneWidget);
    expect(tester.widget<Text>(find.byKey(const Key('inline_cashflow_in'))).data, '+Rp 150.000');
    expect(tester.widget<Text>(find.byKey(const Key('inline_cashflow_out'))).data, '-Rp 65.000');
    expect(find.textContaining('Total Pengeluaran'), findsNothing);
    expect(find.descendant(of: find.byType(ExpenseHistoryDeckView), matching: find.byType(InlineCashflowStrip)), findsNothing);
  });

  testWidgets('WalletDetailActionsAndChart shows static 30-day totals above chart without tapping', (tester) async {
    final w = wallet();
    final txs = [tx('i1', 'income', 300000), tx('e1', 'expense', 120000)];
    await tester.pumpWidget(wrap(WalletDetailActionsAndChart(
      wallet: w,
      cardColor: const Color(0xFF26D9D9),
      transactions: txs,
    )));
    await tester.pumpAndSettle();
    expect(find.text('+Rp 300.000'), findsOneWidget);
    expect(find.text('-Rp 120.000'), findsOneWidget);
    expect(find.text('30 hari terakhir'), findsOneWidget);
  });
}
