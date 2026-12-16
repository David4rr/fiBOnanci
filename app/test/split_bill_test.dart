import 'package:drift/drift.dart' hide Column, isNotNull;
import 'package:drift/native.dart';
import 'package:fibonanci_app/bloc/finance/finance_bloc.dart';
import 'package:fibonanci_app/bloc/finance/finance_event.dart';
import 'package:fibonanci_app/bloc/finance/finance_state.dart';
import 'package:fibonanci_app/data/database/app_database.dart';
import 'package:fibonanci_app/data/repositories/finance_repository.dart';
import 'package:fibonanci_app/domain/services/cashflow_analytics_service.dart';
import 'package:fibonanci_app/domain/services/cashflow_calendar_service.dart';
import 'package:fibonanci_app/domain/services/financial_report_service.dart';
import 'package:fibonanci_app/domain/services/split_bill_service.dart';
import 'package:fibonanci_app/presentation/screens/wallet/pending_receivables_section.dart';
import 'package:fibonanci_app/presentation/widgets/common/common_widgets.dart';
import 'package:fibonanci_app/presentation/widgets/expense_category_helpers.dart';
import 'package:fibonanci_app/presentation/widgets/transaction_modal.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

void main() {
  setUpAll(() => initializeDateFormatting('id_ID', null));

  group('SplitBillService Pure Domain Math & Validation', () {
    test('splitEqually handles includeSelf true/false and remainder deterministically', () {
      expect(SplitBillService.splitEqually(totalAmount: 300000, debtorCount: 2, includeSelf: true), [100000.0, 100000.0]);
      // Remainder stays with payer when includeSelf is true
      expect(SplitBillService.splitEqually(totalAmount: 100000, debtorCount: 2, includeSelf: true), [33333.0, 33333.0]);
      // 100% talangan sums strictly to total
      final full = SplitBillService.splitEqually(totalAmount: 100000, debtorCount: 3, includeSelf: false);
      expect(full, [33334.0, 33333.0, 33333.0]);
      expect(full.reduce((a, b) => a + b), 100000.0);
    });

    test('splitEqually returns empty list for zero, negative, NaN, Infinity, or 0 debtors', () {
      expect(SplitBillService.splitEqually(totalAmount: 0, debtorCount: 2), isEmpty);
      expect(SplitBillService.splitEqually(totalAmount: -50000, debtorCount: 2), isEmpty);
      expect(SplitBillService.splitEqually(totalAmount: double.nan, debtorCount: 2), isEmpty);
      expect(SplitBillService.splitEqually(totalAmount: double.infinity, debtorCount: 2), isEmpty);
      expect(SplitBillService.splitEqually(totalAmount: 100000, debtorCount: 0), isEmpty);
    });

    test('validateShares enforces boundaries and allows 100% talangan', () {
      expect(() => SplitBillService.validateShares(totalAmount: 0, shares: const [SplitShareDraft(debtorName: 'Budi', amount: 100)]), throwsArgumentError);
      expect(() => SplitBillService.validateShares(totalAmount: 100000, shares: const []), throwsArgumentError);
      expect(() => SplitBillService.validateShares(totalAmount: 100000, shares: const [SplitShareDraft(debtorName: '   ', amount: 50000)]), throwsArgumentError);
      expect(() => SplitBillService.validateShares(totalAmount: 100000, shares: const [SplitShareDraft(debtorName: 'Budi', amount: 0)]), throwsArgumentError);
      expect(() => SplitBillService.validateShares(totalAmount: 100000, shares: const [SplitShareDraft(debtorName: 'Budi', amount: -10)]), throwsArgumentError);
      expect(() => SplitBillService.validateShares(totalAmount: 100000, shares: const [SplitShareDraft(debtorName: 'Budi', amount: double.nan)]), throwsArgumentError);
      expect(
        () => SplitBillService.validateShares(
          totalAmount: 100000,
          shares: const [SplitShareDraft(debtorName: 'Budi', amount: 60000), SplitShareDraft(debtorName: 'Ani', amount: 50000)],
        ),
        throwsArgumentError,
      );
      final longName = 'A' * 80;
      expect(
        () => SplitBillService.validateShares(totalAmount: 100000, shares: [SplitShareDraft(debtorName: longName, amount: 100000)]),
        throwsArgumentError,
      );
      final exactMax = 'A' * 64;
      final ok = SplitBillService.validateShares(totalAmount: 100000, shares: [SplitShareDraft(debtorName: exactMax, amount: 100000)]);
      expect(ok.single.debtorName.length, 64);
    });

    test('buildWhatsAppReminder formats Indonesian and English reminders', () {
      final idMsg = SplitBillService.buildWhatsAppReminder(debtorName: 'Budi', formattedAmount: 'Rp 100.000', description: 'Makan malam');
      expect(idMsg, 'Halo Budi, reminder patungan Makan malam sebesar Rp 100.000 ya 🙏');
      final enMsg = SplitBillService.buildWhatsAppReminder(debtorName: 'Ani', formattedAmount: 'Rp 50.000', localeCode: 'en');
      expect(enMsg, 'Hi Ani, reminder for our split bill of Rp 50.000 🙏');
      expect(SplitBillService.buildWhatsAppUri(idMsg).host, 'wa.me');
    });
  });

  group('Split Bill Atomic DB Mutations, True Expense, & Reversals', () {
    late AppDatabase db;
    late DriftFinanceRepository repo;
    final refDate = DateTime(2026, 12, 10, 12, 0);
    const catFood = '11111111-1111-4111-8111-111111111101';

    setUp(() async {
      db = AppDatabase(NativeDatabase.memory());
      repo = DriftFinanceRepository(db);
      final now = DateTime.now().toUtc();
      await db.into(db.wallets).insert(WalletsCompanion.insert(
        id: 'w_cash', profileId: const Value('default_profile_1'), name: 'BCA', type: 'bank', balance: const Value(500000), createdAt: now, updatedAt: now,
      ));
      await db.into(db.wallets).insert(WalletsCompanion.insert(
        id: 'w_ewallet', profileId: const Value('default_profile_1'), name: 'GoPay', type: 'ewallet', balance: const Value(100000), createdAt: now, updatedAt: now,
      ));
    });

    tearDown(() => db.close());

    test('multi-debtor split debits full wallet, attributes only true share, and settles without inflating income', () async {
      await repo.addSplitTransaction(
        walletId: 'w_cash',
        categoryId: catFood,
        amount: 300000,
        notes: 'Sushi',
        transactionDate: refDate,
        shares: const [
          SplitShareDraft(debtorName: 'Budi', amount: 100000),
          SplitShareDraft(debtorName: 'Ani', amount: 100000),
        ],
      );

      final wCashAfterSplit = (await repo.getWallets()).firstWhere((w) => w.id == 'w_cash');
      expect(wCashAfterSplit.balance, 200000.0);

      final recs = await repo.getReceivables();
      expect(recs.length, 2);
      expect(SplitBillService.totalPendingReceivables(recs), 200000.0);

      final txsBefore = await repo.getTransactions();
      final cfBefore = CashflowAnalyticsService.calculateMonthlyCashflow(txsBefore, referenceDate: refDate, receivables: recs);
      expect(cfBefore.expense, 100000.0);
      expect(cfBefore.income, 0.0);

      // Partial settlement: Budi pays back Rp 100.000 into GoPay (different wallet)
      final budi = recs.firstWhere((r) => r.debtorName == 'Budi');
      await Future.wait([
        repo.settleReceivable(receivableId: budi.id, targetWalletId: 'w_ewallet'),
        repo.settleReceivable(receivableId: budi.id, targetWalletId: 'w_ewallet'),
      ]);

      final wEwallet = (await repo.getWallets()).firstWhere((w) => w.id == 'w_ewallet');
      expect(wEwallet.balance, 200000.0); // Credited strictly once under concurrent settle

      final recsAfter = await repo.getReceivables();
      expect(SplitBillService.totalPendingReceivables(recsAfter), 100000.0);
      final txsAfter = await repo.getTransactions();
      expect(txsAfter.where(SplitBillService.isReimbursementTransaction).length, 1);

      // Zero-income double counting & stable true expense across all analytics engines
      final cfAfter = CashflowAnalyticsService.calculateMonthlyCashflow(txsAfter, referenceDate: refDate, receivables: recsAfter);
      expect(cfAfter.income, 0.0);
      expect(cfAfter.expense, 100000.0);

      final report = FinancialReportService.generate(
        wallets: await repo.getWallets(),
        pockets: const [],
        categories: await repo.getCategories(),
        transactions: txsAfter,
        subscriptions: const [],
        receivables: recsAfter,
        referenceDate: refDate,
      );
      expect(report.totalIncome, 0.0);
      expect(report.totalExpense, 100000.0);
      expect(report.expenseByCategory.single.amount, 100000.0);

      final cal = CashflowCalendarService.calculate(
        transactions: txsAfter,
        year: 2026,
        month: 12,
        dailySafePace: 120000,
        receivables: recsAfter,
        referenceDate: refDate,
      );
      expect(cal.monthTotalIncome, 0.0);
      expect(cal.monthTotalExpense, 100000.0);

      // Visual resolver isolates reimbursement label from salary/income
      final settleTx = txsAfter.firstWhere(SplitBillService.isReimbursementTransaction);
      expect(TransactionVisualResolver.resolve(tx: settleTx).categoryLabel, 'PELUNASAN PATUNGAN');
    });

    test('deleting settlement tx reopens receivable; deleting parent split tx reverses pending & settled effects', () async {
      final parentTxId = await repo.addSplitTransaction(
        walletId: 'w_cash',
        categoryId: catFood,
        amount: 300000,
        notes: 'Kopi',
        transactionDate: refDate,
        shares: const [
          SplitShareDraft(debtorName: 'Budi', amount: 100000),
          SplitShareDraft(debtorName: 'Ani', amount: 100000),
        ],
      );

      final budi = (await repo.getReceivables()).firstWhere((r) => r.debtorName == 'Budi');
      await repo.settleReceivable(receivableId: budi.id, targetWalletId: 'w_ewallet');
      final settledBudi = (await repo.getReceivables()).firstWhere((r) => r.id == budi.id);
      expect(settledBudi.isSettled, isTrue);

      // 1. Delete settlement transaction -> GoPay drops back to 100k & Budi reopens
      await repo.deleteTransaction(settledBudi.settlementTransactionId!);
      expect((await repo.getWallets()).firstWhere((w) => w.id == 'w_ewallet').balance, 100000.0);
      expect((await repo.getReceivables()).firstWhere((r) => r.id == budi.id).isSettled, isFalse);

      // 2. Re-settle Budi, then delete parent split expense -> both wallets revert to initial balances & receivables soft-deleted
      await repo.settleReceivable(receivableId: budi.id, targetWalletId: 'w_ewallet');
      await repo.deleteTransaction(parentTxId);

      final wallets = await repo.getWallets();
      expect(wallets.firstWhere((w) => w.id == 'w_cash').balance, 500000.0);
      expect(wallets.firstWhere((w) => w.id == 'w_ewallet').balance, 100000.0);
      expect(await repo.getReceivables(), isEmpty);
    });

    test('settling into missing wallet throws StateError without mutating receivable', () async {
      await repo.addSplitTransaction(
        walletId: 'w_cash',
        categoryId: catFood,
        amount: 100000,
        shares: const [SplitShareDraft(debtorName: 'Budi', amount: 50000)],
      );
      final budi = (await repo.getReceivables()).single;
      await expectLater(
        repo.settleReceivable(receivableId: budi.id, targetWalletId: 'missing_wallet'),
        throwsStateError,
      );
      expect((await repo.getReceivables()).single.isSettled, isFalse);
    });
  });

  group('Split Bill Widget & FinanceBloc Flow', () {
    testWidgets('creates equal split via TransactionModal and settles via PendingReceivablesSection', (tester) async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      final repo = DriftFinanceRepository(db);
      final bloc = FinanceBloc(repository: repo)..add(const LoadFinanceData());
      addTearDown(bloc.close);
      await bloc.stream.firstWhere((s) => s.status == FinanceStatus.success && s.wallets.isNotEmpty);
      final targetWalletId = bloc.state.wallets.first.id;
      await repo.updateWalletBalance(targetWalletId, 500000);
      await bloc.stream.firstWhere((s) => s.wallets.firstWhere((w) => w.id == targetWalletId).balance == 500000);

      await tester.pumpWidget(
        BlocProvider<FinanceBloc>.value(
          value: bloc,
          child: MaterialApp(
            home: Scaffold(
              body: BlocBuilder<FinanceBloc, FinanceState>(
                builder: (ctx, state) => Column(
                  children: [
                    ElevatedButton(onPressed: () => TransactionModal.show(ctx, initialWalletId: targetWalletId), child: const Text('Add')),
                    PendingReceivablesSection(receivables: state.pendingReceivables, wallets: state.wallets),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Add'));
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextField).first, '300000');
      await tester.ensureVisible(find.byKey(const Key('tx_split_bill_toggle')));
      await tester.tap(find.byKey(const Key('tx_split_bill_toggle')));
      await tester.pumpAndSettle();

      for (final name in const ['Budi', 'Ani']) {
        await tester.enterText(find.byKey(const Key('tx_split_debtor_input')), name);
        await tester.ensureVisible(find.byKey(const Key('tx_split_add_debtor_btn')));
        await tester.tap(find.byKey(const Key('tx_split_add_debtor_btn')));
        await tester.pumpAndSettle();
      }
      expect(find.textContaining('Porsi kamu: Rp 100.000'), findsOneWidget);
      expect(find.textContaining('Talangan: Rp 200.000'), findsOneWidget);

      await tester.ensureVisible(find.byType(PrimaryActionButton));
      await tester.tap(find.byType(PrimaryActionButton));
      await tester.pumpAndSettle();

      expect(bloc.state.wallets.firstWhere((w) => w.id == targetWalletId).balance, 200000.0);
      expect(bloc.state.monthlyCashflow.expense, 100000.0);
      expect(bloc.state.totalPendingReceivables, 200000.0);
      expect(find.text('PIUTANG BELUM LUNAS'), findsOneWidget);
      expect(find.text('2 orang'), findsOneWidget);

      final budi = bloc.state.pendingReceivables.firstWhere((r) => r.debtorName == 'Budi');
      expect(find.byKey(Key('receivable_settle_${budi.id}')), findsNothing);

      await tester.tap(find.byKey(const Key('pending_receivables_toggle')));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(Key('receivable_settle_${budi.id}')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('confirm_settle_receivable_btn')));
      await tester.pumpAndSettle();

      expect(bloc.state.wallets.firstWhere((w) => w.id == targetWalletId).balance, 300000.0);
      expect(bloc.state.monthlyCashflow.income, 0.0);
      expect(bloc.state.monthlyCashflow.expense, 100000.0);
      expect(bloc.state.pendingReceivables.length, 1);
      expect(bloc.state.pendingReceivables.single.debtorName, 'Ani');
    });
  });
}
