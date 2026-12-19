import 'package:drift/drift.dart' hide Column, isNotNull;
import 'package:drift/native.dart';
import 'package:fibonanci_app/bloc/finance/finance_bloc.dart';
import 'package:fibonanci_app/bloc/finance/finance_event.dart';
import 'package:fibonanci_app/bloc/finance/finance_state.dart';
import 'package:fibonanci_app/data/database/app_database.dart';
import 'package:fibonanci_app/data/repositories/finance_repository.dart';
import 'package:fibonanci_app/l10n/app_localizations_id.dart';
import 'package:fibonanci_app/domain/services/cashflow_analytics_service.dart';
import 'package:fibonanci_app/domain/services/split_bill_service.dart';
import 'package:fibonanci_app/presentation/modals/settle_receivable_sheet.dart';
import 'package:fibonanci_app/presentation/screens/wallet_detail/wallet_detail_transaction_tile.dart';
import 'package:fibonanci_app/presentation/widgets/common/common_widgets.dart';
import 'package:fibonanci_app/presentation/widgets/transaction_modal.dart';
import 'package:fibonanci_app/presentation/widgets/transaction_split_rows.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:intl/intl.dart';

void main() {
  setUpAll(() => initializeDateFormatting('id_ID', null));

  group('SplitCheckoutCalculator (Paid Direct, Variance & Extremes)', () {
    test('58.000 split 5 ways with 2 paid direct and exact/more/less Mandiri debit', () {
      const shares = [
        SplitShareDraft(debtorName: 'Budi', amount: 11600, isPaidDirect: true),
        SplitShareDraft(debtorName: 'Ani', amount: 11600, isPaidDirect: true),
        SplitShareDraft(debtorName: 'Cici', amount: 11600),
        SplitShareDraft(debtorName: 'Dodi', amount: 11600),
      ];

      final exact = SplitCheckoutCalculator.evaluate(billTotal: 58000, shares: shares);
      expect(exact.isValid, isTrue);
      expect(exact.directPaidTotal, 23200);
      expect(exact.owedTotal, 23200);
      expect(exact.expectedWalletDebit, 34800);
      expect(exact.actualWalletDebit, 34800);
      expect(exact.debitVariance, 0);
      expect(exact.myShare, 11600);

      // Paid slightly MORE (e.g. 35.000 due to rounding/fee)
      final more = SplitCheckoutCalculator.evaluate(billTotal: 58000, shares: shares, actualWalletDebitOverride: 35000);
      expect(more.isValid, isTrue);
      expect(more.actualWalletDebit, 35000);
      expect(more.debitVariance, 200);
      expect(more.myShare, 11800);
      final noteMore = SplitCheckoutCalculator.appendCheckoutNote(
        userNote: 'Makan', summary: more, formatAmount: (v) => 'Rp ${v.toInt()}', isEn: false,
      );
      expect(noteMore, contains('Tagihan Rp 58000'));
      expect(noteMore, contains('Langsung: Budi Rp 11600, Ani Rp 11600'));
      expect(noteMore, contains('Selisih +Rp 200'));

      // Paid slightly LESS (e.g. 34.000 due to cashback/rounding discount)
      final less = SplitCheckoutCalculator.evaluate(billTotal: 58000, shares: shares, actualWalletDebitOverride: 34000);
      expect(less.isValid, isTrue);
      expect(less.actualWalletDebit, 34000);
      expect(less.debitVariance, -800);
      expect(less.myShare, 10800);

      // Paid LESS than owedTotal (20.000 < 23.200) -> fail fast!
      final belowOwed = SplitCheckoutCalculator.evaluate(billTotal: 58000, shares: shares, actualWalletDebitOverride: 20000);
      expect(belowOwed.isValid, isFalse);
      expect(belowOwed.error, SplitCheckoutError.walletDebitBelowOwed);
      expect(belowOwed.shortfall, 3200);
    });

    test('handles integer 58 split, uneven direct pay, all-direct pay, and adversarial bounds', () {
      // Literal 58 split 5 ways via floor -> 11 each, self 14
      final parts = SplitBillService.splitEqually(totalAmount: 58, debtorCount: 4, includeSelf: true);
      expect(parts, [11.0, 11.0, 11.0, 11.0]);
      final literal = SplitCheckoutCalculator.evaluate(
        billTotal: 58,
        shares: [
          SplitShareDraft(debtorName: 'A', amount: parts[0], isPaidDirect: true),
          SplitShareDraft(debtorName: 'B', amount: parts[1], isPaidDirect: true),
          SplitShareDraft(debtorName: 'C', amount: parts[2]),
          SplitShareDraft(debtorName: 'D', amount: parts[3]),
        ],
      );
      expect(literal.isValid, isTrue);
      expect(literal.actualWalletDebit, 36);
      expect(literal.myShare, 14);

      // Uneven direct payments (Budi 12.000, Ani 11.000) -> expected 35.000, self 11.800
      final uneven = SplitCheckoutCalculator.evaluate(
        billTotal: 58000,
        shares: const [
          SplitShareDraft(debtorName: 'Budi', amount: 12000, isPaidDirect: true),
          SplitShareDraft(debtorName: 'Ani', amount: 11000, isPaidDirect: true),
          SplitShareDraft(debtorName: 'Cici', amount: 11600),
          SplitShareDraft(debtorName: 'Dodi', amount: 11600),
        ],
      );
      expect(uneven.isValid, isTrue);
      expect(uneven.expectedWalletDebit, 35000);
      expect(uneven.myShare, 11800);

      // All friends paid direct -> owedShares empty, valid expense of 11.600
      final allDirect = SplitCheckoutCalculator.evaluate(
        billTotal: 58000,
        shares: const [
          SplitShareDraft(debtorName: 'Budi', amount: 11600, isPaidDirect: true),
          SplitShareDraft(debtorName: 'Ani', amount: 11600, isPaidDirect: true),
          SplitShareDraft(debtorName: 'Cici', amount: 11600, isPaidDirect: true),
          SplitShareDraft(debtorName: 'Dodi', amount: 11600, isPaidDirect: true),
        ],
      );
      expect(allDirect.isValid, isTrue);
      expect(allDirect.owedShares, isEmpty);
      expect(allDirect.actualWalletDebit, 11600);

      // Adversarial extremes
      expect(SplitCheckoutCalculator.evaluate(billTotal: 0, shares: const []).error, SplitCheckoutError.invalidBillTotal);
      expect(SplitCheckoutCalculator.evaluate(billTotal: double.nan, shares: const []).error, SplitCheckoutError.invalidBillTotal);
      expect(SplitCheckoutCalculator.evaluate(billTotal: double.infinity, shares: const []).error, SplitCheckoutError.invalidBillTotal);
      expect(SplitCheckoutCalculator.evaluate(billTotal: 58000, shares: const []).error, SplitCheckoutError.emptyShares);
      expect(SplitCheckoutCalculator.evaluate(billTotal: 58000, shares: const [SplitShareDraft(debtorName: '  ', amount: 10)]).error, SplitCheckoutError.emptyDebtorName);
      expect(SplitCheckoutCalculator.evaluate(billTotal: 58000, shares: [SplitShareDraft(debtorName: 'X' * 65, amount: 10)]).error, SplitCheckoutError.debtorNameTooLong);
      expect(SplitCheckoutCalculator.evaluate(billTotal: 58000, shares: const [SplitShareDraft(debtorName: 'A', amount: -5)]).error, SplitCheckoutError.invalidShareAmount);
      expect(SplitCheckoutCalculator.evaluate(billTotal: 58000, shares: const [SplitShareDraft(debtorName: 'A', amount: 58000, isPaidDirect: true)]).error, SplitCheckoutError.walletDebitZero);
      expect(SplitCheckoutCalculator.evaluate(billTotal: 58000, shares: const [SplitShareDraft(debtorName: 'A', amount: 30000, isPaidDirect: true), SplitShareDraft(debtorName: 'B', amount: 30000)]).error, SplitCheckoutError.sharesExceedBillTotal);
      expect(SplitCheckoutCalculator.evaluate(billTotal: 58000, shares: const [SplitShareDraft(debtorName: 'A', amount: 10000)], actualWalletDebitOverride: -1).error, SplitCheckoutError.invalidWalletDebit);
      expect(SplitCheckoutCalculator.evaluate(billTotal: 58000, shares: const [SplitShareDraft(debtorName: 'A', amount: 10000)], actualWalletDebitOverride: double.nan).error, SplitCheckoutError.invalidWalletDebit);
      expect(SplitCheckoutCalculator.evaluate(billTotal: 58000, shares: const [SplitShareDraft(debtorName: 'A', amount: 10000)], actualWalletDebitOverride: 0).error, SplitCheckoutError.walletDebitZero);
    });
  });

  group('Mandiri Full-Talangan Accuracy, Barter Wallet Outflow & Settlement Tracking', () {
    late AppDatabase db;
    late DriftFinanceRepository repo;
    final refDate = DateTime(2026, 12, 18, 12, 0);
    const catFood = '11111111-1111-4111-8111-111111111101';

    setUp(() async {
      db = AppDatabase(NativeDatabase.memory());
      repo = DriftFinanceRepository(db);
      final now = DateTime.now().toUtc();
      await db.into(db.wallets).insert(WalletsCompanion.insert(id: 'w_bca', profileId: const Value('default_profile_1'), name: 'BCA', type: 'bank', balance: const Value(100000), createdAt: now, updatedAt: now));
      await db.into(db.wallets).insert(WalletsCompanion.insert(id: 'w_mandiri', profileId: const Value('default_profile_1'), name: 'Mandiri', type: 'bank', balance: const Value(200000), createdAt: now, updatedAt: now));
      await db.into(db.wallets).insert(WalletsCompanion.insert(id: 'w_cash', profileId: const Value('default_profile_1'), name: 'Cash', type: 'cash', balance: const Value(50000), createdAt: now, updatedAt: now));
    });

    tearDown(() => db.close());

    test('Mandiri stays at -58.000, barter does not inflate Mandiri outflow, settled destination resolves accurately', () async {
      await repo.addSplitTransaction(
        walletId: 'w_mandiri', categoryId: catFood, amount: 58000, notes: 'Dinner', transactionDate: refDate,
        shares: const [
          SplitShareDraft(debtorName: 'Budi', amount: 11600),
          SplitShareDraft(debtorName: 'Ani', amount: 11600),
          SplitShareDraft(debtorName: 'Cici', amount: 11600),
          SplitShareDraft(debtorName: 'Dodi', amount: 11600),
        ],
      );
      final recs = await repo.getReceivables();
      await repo.settleReceivable(receivableId: recs.firstWhere((r) => r.debtorName == 'Budi').id, targetWalletId: 'w_bca');
      await repo.settleReceivable(receivableId: recs.firstWhere((r) => r.debtorName == 'Ani').id, targetWalletId: 'w_cash');
      await repo.settleReceivableBarter(receivableId: recs.firstWhere((r) => r.debtorName == 'Cici').id, note: 'Treated coffee');

      final wallets = await repo.getWallets();
      expect(wallets.firstWhere((w) => w.id == 'w_mandiri').balance, 142000);
      expect(wallets.firstWhere((w) => w.id == 'w_bca').balance, 111600);
      expect(wallets.firstWhere((w) => w.id == 'w_cash').balance, 61600);

      final txs = await repo.getTransactions();
      final recsAfter = await repo.getReceivables();

      // Mandiri wallet-scoped 30-day & weekly outflow MUST stay 58.000 (not 69.600!)
      final m30 = CashflowAnalyticsService.compute30DaySeries(txs, type: 'expense', walletId: 'w_mandiri', referenceDate: refDate);
      final mWeek = CashflowAnalyticsService.computeWeeklySpending(txs, walletId: 'w_mandiri', referenceDate: refDate);
      expect(m30.reduce((a, b) => a + b), 58000);
      expect(mWeek.reduce((a, b) => a + b), 58000);

      // Global monthly cashflow counts 11.600 own share + 11.600 barter = 23.200 expense, 0 income
      final cf = CashflowAnalyticsService.calculateMonthlyCashflow(txs, referenceDate: refDate, receivables: recsAfter);
      expect(cf.expense, 23200);
      expect(cf.income, 0);

      // Destination resolution (including cross-profile isolation & missing/deleted guards)
      final txById = {for (final t in txs) t.id: t};
      final walletById = {for (final w in wallets) w.id: w};
      expect(SplitCheckoutCalculator.resolveSettlement(receivable: recsAfter.firstWhere((r) => r.debtorName == 'Budi'), txById: txById, walletById: walletById).walletName, 'BCA');
      expect(SplitCheckoutCalculator.resolveSettlement(receivable: recsAfter.firstWhere((r) => r.debtorName == 'Ani'), txById: txById, walletById: walletById).walletName, 'Cash');
      expect(SplitCheckoutCalculator.resolveSettlement(receivable: recsAfter.firstWhere((r) => r.debtorName == 'Cici'), txById: txById, walletById: walletById).isBarter, isTrue);
      expect(SplitCheckoutCalculator.resolveSettlement(receivable: recsAfter.firstWhere((r) => r.debtorName == 'Budi'), txById: const {}, walletById: walletById).isTxMissing, isTrue);
      expect(SplitCheckoutCalculator.resolveSettlement(receivable: recsAfter.firstWhere((r) => r.debtorName == 'Budi'), txById: txById, walletById: const {}).isWalletDeleted, isTrue);

      // Repo lookup isolates by profileId and skips soft-deleted
      final budiTxId = recsAfter.firstWhere((r) => r.debtorName == 'Budi').settlementTransactionId!;
      expect((await repo.getTransactionsByIds([budiTxId], profileId: 'default_profile_1')).length, 1);
      expect(await repo.getTransactionsByIds([budiTxId], profileId: 'other_profile'), isEmpty);
    });
  });

  group('Split Bill Widget Integration', () {
    testWidgets('TransactionModal submits direct-paid split with variance override to exact Mandiri debit', (tester) async {
      final db = AppDatabase(NativeDatabase.memory());
      final repo = DriftFinanceRepository(db);
      final bloc = FinanceBloc(repository: repo)..add(const LoadFinanceData());
      addTearDown(() async {
        await bloc.close();
        await db.close();
      });
      await bloc.stream.firstWhere((s) => s.status == FinanceStatus.success && s.wallets.isNotEmpty);
      final wId = bloc.state.wallets.first.id;
      await repo.updateWalletBalance(wId, 200000);
      await bloc.stream.firstWhere((s) => s.wallets.firstWhere((w) => w.id == wId).balance == 200000);

      await tester.pumpWidget(BlocProvider<FinanceBloc>.value(
        value: bloc,
        child: MaterialApp(home: Scaffold(body: Builder(builder: (ctx) => ElevatedButton(onPressed: () => TransactionModal.show(ctx, initialWalletId: wId), child: const Text('Open'))))),
      ));
      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();

      await tester.enterText(find.byType(TextField).first, '58000');
      await tester.ensureVisible(find.byKey(const Key('tx_split_bill_toggle')));
      await tester.tap(find.byKey(const Key('tx_split_bill_toggle')));
      await tester.pumpAndSettle();

      for (final name in const ['Budi', 'Ani', 'Cici', 'Dodi']) {
        await tester.enterText(find.byKey(const Key('tx_split_debtor_input')), name);
        await tester.ensureVisible(find.byKey(const Key('tx_split_add_debtor_btn')));
        await tester.tap(find.byKey(const Key('tx_split_add_debtor_btn')));
        await tester.pumpAndSettle();
      }
      // Mark Budi & Ani as Paid Direct
      await tester.ensureVisible(find.byKey(const Key('tx_split_direct_0')));
      await tester.tap(find.byKey(const Key('tx_split_direct_0')));
      await tester.tap(find.byKey(const Key('tx_split_direct_1')));
      await tester.pumpAndSettle();

      // Override actual debit from 34.800 to 35.000 (+200 variance)
      await tester.ensureVisible(find.byKey(const Key('tx_split_actual_debit_field')));
      await tester.enterText(find.byKey(const Key('tx_split_actual_debit_field')), '35000');
      await tester.pumpAndSettle();
      expect(find.textContaining('Porsi kamu: Rp 11.800'), findsOneWidget);
      expect(find.textContaining('Selisih (+Rp 200)'), findsOneWidget);

      await tester.ensureVisible(find.byType(PrimaryActionButton));
      await tester.tap(find.byType(PrimaryActionButton));
      await tester.pumpAndSettle();

      expect(bloc.state.wallets.firstWhere((w) => w.id == wId).balance, 165000);
      expect(bloc.state.pendingReceivables.length, 2);
      expect(bloc.state.totalPendingReceivables, 23200);
      expect(bloc.state.monthlyCashflow.expense, 11800);
    });

    testWidgets('SettleReceivableSheet defaults to parent wallet and buildSettledReceivableRows shows destinations', (tester) async {
      final db = AppDatabase(NativeDatabase.memory());
      final repo = DriftFinanceRepository(db);
      final now = DateTime.now().toUtc();
      await db.into(db.wallets).insert(WalletsCompanion.insert(id: 'w_bca', profileId: const Value('default_profile_1'), name: 'BCA', type: 'bank', balance: const Value(100000), createdAt: now, updatedAt: now));
      await db.into(db.wallets).insert(WalletsCompanion.insert(id: 'w_mandiri', profileId: const Value('default_profile_1'), name: 'Mandiri', type: 'bank', balance: const Value(200000), createdAt: now, updatedAt: now));
      final bloc = FinanceBloc(repository: repo)..add(const LoadFinanceData());
      addTearDown(() async {
        await bloc.close();
        await db.close();
      });
      await bloc.stream.firstWhere((s) => s.status == FinanceStatus.success && s.wallets.any((w) => w.id == 'w_mandiri'));
      const catFood = '11111111-1111-4111-8111-111111111101';
      await repo.addSplitTransaction(walletId: 'w_mandiri', categoryId: catFood, amount: 58000, shares: const [SplitShareDraft(debtorName: 'Budi', amount: 11600), SplitShareDraft(debtorName: 'Ani', amount: 11600)]);
      final loaded = await bloc.stream.firstWhere((s) => s.pendingReceivables.length == 2);
      final budi = loaded.pendingReceivables.firstWhere((r) => r.debtorName == 'Budi');
      // Pass BCA first in wallets list to verify default picks parentTx wallet (Mandiri), not wallets.first!
      final orderedWallets = [loaded.wallets.firstWhere((w) => w.id == 'w_bca'), loaded.wallets.firstWhere((w) => w.id == 'w_mandiri')];

      await tester.pumpWidget(BlocProvider<FinanceBloc>.value(
        value: bloc,
        child: MaterialApp(home: Scaffold(body: SettleReceivableSheet(receivable: budi, wallets: orderedWallets))),
      ));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('confirm_settle_receivable_btn')));
      await tester.pumpAndSettle();
      expect(bloc.state.wallets.firstWhere((w) => w.id == 'w_mandiri').balance, 153600);
      expect(bloc.state.wallets.firstWhere((w) => w.id == 'w_bca').balance, 100000);

      // Verify WalletDetailTransactionTile labels and settled rows display
      final fmt = NumberFormat.currency(locale: 'id_ID', symbol: 'Rp ', decimalDigits: 0);
      final parentTx = bloc.state.transactions.firstWhere((t) => t.amount == 58000);
      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: Column(children: [
            WalletDetailTransactionTile(tx: parentTx, walletId: 'w_mandiri', currencyFormatter: fmt, linkedReceivables: bloc.state.receivables),
            ...buildSettledReceivableRows(
              bloc.state.receivables.where((r) => r.isSettled).toList(), fmt, AppLocalizationsId(),
              txById: {for (final t in bloc.state.transactions) t.id: t},
              walletById: {for (final w in bloc.state.wallets) w.id: w},
            ),
          ]),
        ),
      ));
      await tester.pumpAndSettle();
      expect(find.textContaining('Split · 1/2 lunas'), findsOneWidget);
      expect(find.textContaining('Lunas → Mandiri'), findsOneWidget);
    });
  });
}
