import 'package:drift/drift.dart' hide isNotNull;
import 'package:drift/native.dart';
import 'package:fibonanci_app/bloc/finance/finance_bloc.dart';
import 'package:fibonanci_app/bloc/finance/finance_event.dart';
import 'package:fibonanci_app/bloc/finance/finance_state.dart';
import 'package:fibonanci_app/data/database/app_database.dart';
import 'package:fibonanci_app/data/repositories/finance_repository.dart';
import 'package:fibonanci_app/domain/services/split_bill_service.dart';
import 'package:fibonanci_app/presentation/modals/settle_receivable_sheet.dart';
import 'package:fibonanci_app/presentation/widgets/transaction_detail_modal.dart';
import 'package:fibonanci_app/presentation/widgets/transaction_split_section.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

void main() {
  setUpAll(() => initializeDateFormatting('id_ID', null));

  group('syncTransactionReceivables (Edit / Notification-to-Split)', () {
    late AppDatabase db;
    late String walletId, catId, txId;

    setUp(() async {
      db = AppDatabase(NativeDatabase.memory());
      final wallets = await db.select(db.wallets).get();
      final cats = await db.select(db.categories).get();
      walletId = wallets.first.id;
      catId = cats.firstWhere((c) => c.type == 'expense').id;
      final now = DateTime.now().toUtc();
      txId = 'notif_tx_1';
      await db.logTransactionWithBalanceMutation(
        tx: TransactionsCompanion(
          id: Value(txId),
          walletId: Value(walletId),
          profileId: const Value('default_profile_1'),
          categoryId: Value(catId),
          amount: const Value(100000),
          type: const Value('expense'),
          notes: const Value('QRIS Warung Kopi'),
          transactionDate: Value(now),
          source: const Value('notification'),
          createdAt: Value(now),
          updatedAt: Value(now),
        ),
      );
    });

    tearDown(() => db.close());

    test('converts notification expense into split bill and preserves settled shares on update', () async {
      final beforeBal = (await (db.select(db.wallets)..where((w) => w.id.equals(walletId))).getSingle()).balance;
      await db.syncTransactionReceivables(
        transactionId: txId,
        totalAmount: 100000,
        shares: const [
          SplitShareDraft(debtorName: 'Budi', amount: 35000),
          SplitShareDraft(debtorName: 'Ani', amount: 35000),
        ],
        note: 'QRIS Warung Kopi',
      );
      final afterBal = (await (db.select(db.wallets)..where((w) => w.id.equals(walletId))).getSingle()).balance;
      expect(afterBal, beforeBal);
      var active = await db.getActiveReceivables(profileId: 'default_profile_1');
      expect(active.length, 2);

      // Settle Budi (35k), then replace Ani with Sari (40k) against 100k total.
      final budi = active.firstWhere((r) => r.debtorName == 'Budi');
      await db.settleReceivableMutation(receivableId: budi.id, targetWalletId: walletId);
      await db.syncTransactionReceivables(
        transactionId: txId,
        totalAmount: 100000,
        shares: const [SplitShareDraft(debtorName: 'Sari', amount: 40000)],
        note: 'QRIS Warung Kopi',
      );
      active = await db.getActiveReceivables(profileId: 'default_profile_1');
      expect(active.map((r) => r.debtorName).toSet(), {'Budi', 'Sari'});
      expect(active.firstWhere((r) => r.debtorName == 'Budi').isSettled, isTrue);

      // Reject shrinking total below already-settled sum (35k).
      await expectLater(
        () => db.syncTransactionReceivables(transactionId: txId, totalAmount: 20000, shares: const []),
        throwsArgumentError,
      );

      // Clearing unsettled shares keeps already-settled Budi intact.
      await db.syncTransactionReceivables(transactionId: txId, totalAmount: 100000, shares: const []);
      active = await db.getActiveReceivables(profileId: 'default_profile_1');
      expect(active.single.debtorName, 'Budi');
    });
  });

  group('Split Bill UX & TransactionDetailModal integration', () {
    testWidgets('remove X button has >= 40x40 target, custom amounts stay bound, Sisa fills remainder, chips quick-add', (tester) async {
      final amountCtrl = TextEditingController(text: '100.000');
      addTearDown(amountCtrl.dispose);
      var debtors = const [
        SplitShareDraft(debtorName: 'Budi', amount: 30000),
        SplitShareDraft(debtorName: 'Ani', amount: 0),
      ];
      var equal = false;

      await tester.pumpWidget(StatefulBuilder(
        builder: (ctx, setState) => MaterialApp(
          home: Scaffold(
            body: TransactionSplitSection(
              enabled: true,
              isEqualSplit: equal,
              includeSelf: true,
              amountController: amountCtrl,
              debtors: debtors,
              recentDebtors: const ['Sari', 'Budi'],
              onToggleEnabled: (_) {},
              onModeChanged: (v) => setState(() => equal = v),
              onIncludeSelfChanged: (_) {},
              onAddDebtor: (name) => setState(() => debtors = [...debtors, SplitShareDraft(debtorName: name, amount: 0)]),
              onRemoveDebtor: (i) => setState(() => debtors = [...debtors]..removeAt(i)),
              onCustomAmountChanged: (i, a) => setState(() {
                final next = [...debtors];
                next[i] = next[i].copyWith(amount: a);
                debtors = next;
              }),
            ),
          ),
        ),
      ));

      final removeSize = tester.getSize(find.byKey(const Key('tx_split_remove_0')));
      expect(removeSize.width, greaterThanOrEqualTo(40));
      expect(removeSize.height, greaterThanOrEqualTo(40));

      // Budi is already added, so only Sari should appear in quick-add chips.
      expect(find.text('+ Sari'), findsOneWidget);
      expect(find.text('+ Budi'), findsNothing);
      await tester.tap(find.text('+ Sari'));
      await tester.pump();
      expect(debtors.length, 3);

      // Tap "Sisa" on Ani (index 1) -> fills 70.000 (100.000 - 30.000).
      await tester.tap(find.byKey(const Key('tx_split_fill_rem_1')));
      await tester.pump();
      expect(debtors[1].amount, 70000);

      // Removing Budi (index 0) must keep Ani's 70.000 on Ani (no controller drift).
      await tester.tap(find.byKey(const Key('tx_split_remove_0')));
      await tester.pump();
      expect(debtors.first.debtorName, 'Ani');
      expect(debtors.first.amount, 70000);
      final aniField = tester.widget<TextField>(find.byKey(const Key('tx_split_custom_amount_0')));
      expect(aniField.controller?.text, '70.000');
    });

    testWidgets('TransactionDetailModal lets user convert notification-parsed expense into split bill', (tester) async {
      final db = AppDatabase(NativeDatabase.memory());
      final repo = DriftFinanceRepository(db);
      final bloc = FinanceBloc(repository: repo)..add(const LoadFinanceData());
      addTearDown(() async {
        await bloc.close();
        await db.close();
      });

      final loaded = await bloc.stream.firstWhere((s) => s.status == FinanceStatus.success);
      final walletId = loaded.wallets.first.id;
      final catId = loaded.categories.firstWhere((c) => c.type == 'expense').id;
      final now = DateTime.now().toUtc();
      await db.logTransactionWithBalanceMutation(
        tx: TransactionsCompanion(
          id: const Value('notif_split_ui'),
          walletId: Value(walletId),
          profileId: const Value('default_profile_1'),
          categoryId: Value(catId),
          amount: const Value(80000),
          type: const Value('expense'),
          notes: const Value('Makan Siang'),
          transactionDate: Value(now),
          source: const Value('notification'),
          createdAt: Value(now),
          updatedAt: Value(now),
        ),
      );
      final tx = await (db.select(db.transactions)..where((t) => t.id.equals('notif_split_ui'))).getSingle();

      await tester.pumpWidget(MaterialApp(
        home: BlocProvider.value(
          value: bloc,
          child: Scaffold(body: TransactionDetailModal(transaction: tx)),
        ),
      ));
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.byKey(const Key('tx_split_bill_toggle')));
      await tester.tap(find.byKey(const Key('tx_split_bill_toggle')));
      await tester.pumpAndSettle();

      await tester.enterText(find.byKey(const Key('tx_split_debtor_input')), 'Raka');
      await tester.tap(find.byKey(const Key('tx_split_add_debtor_btn')));
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.text('Simpan Perubahan'));
      await tester.tap(find.text('Simpan Perubahan'));
      await tester.pumpAndSettle();

      final recs = await db.getActiveReceivables(profileId: 'default_profile_1');
      expect(recs.length, 1);
      expect(recs.single.debtorName, 'Raka');
      expect(recs.single.amount, 40000);
    });
  });

  group('Barter / Offset Settlement (Impas / Dibayarin)', () {
    test('leaves wallet balance untouched, counts true meal expense, blocks financial edit, and reverses cleanly', () async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      final repo = DriftFinanceRepository(db);
      final bloc = FinanceBloc(repository: repo)..add(const LoadFinanceData());
      addTearDown(bloc.close);

      final loaded = await bloc.stream.firstWhere((s) => s.status == FinanceStatus.success);
      final walletId = loaded.wallets.first.id;
      final startBal = loaded.wallets.first.balance;
      final catId = loaded.categories.firstWhere((c) => c.type == 'expense').id;

      // Day 1: User pays 100k via SeaBank (50k self + 50k Budi).
      await repo.addSplitTransaction(
        walletId: walletId,
        categoryId: catId,
        amount: 100000,
        shares: const [SplitShareDraft(debtorName: 'Budi', amount: 50000)],
        notes: 'Makan Siang',
      );
      await bloc.stream.firstWhere((s) => s.totalPendingReceivables == 50000);
      expect(bloc.state.wallets.firstWhere((w) => w.id == walletId).balance, startBal - 100000);
      expect(bloc.state.monthlyCashflow.expense, 50000);

      // Day 2: Budi treats user back (barter settlement).
      final rec = bloc.state.pendingReceivables.single;
      await db.settleReceivableBarterMutation(receivableId: rec.id, note: 'Dibayarin bakso');
      final settledState = await bloc.stream.firstWhere((s) => s.totalPendingReceivables == 0);
      expect(settledState.wallets.firstWhere((w) => w.id == walletId).balance, startBal - 100000);
      expect(settledState.monthlyCashflow.expense, 100000);
      expect(settledState.monthlyCashflow.income, 0);

      // Barter tx rejects financial mutations (amount/wallet/type).
      final barterTx = settledState.transactions.firstWhere(SplitBillService.isBarterSettlementTransaction);
      await expectLater(
        () => db.updateTransactionWithWalletReassignment(
          txId: barterTx.id,
          newWalletId: walletId,
          newAmount: 75000,
          newType: 'expense',
          newCategoryId: catId,
        ),
        throwsStateError,
      );

      // Deleting barter tx must NOT credit wallet balance, and reopens receivable.
      await db.deleteTransactionWithBalanceReversal(barterTx.id);
      final reopened = await bloc.stream.firstWhere((s) => s.totalPendingReceivables == 50000);
      expect(reopened.wallets.firstWhere((w) => w.id == walletId).balance, startBal - 100000);
      expect(reopened.monthlyCashflow.expense, 50000);

      // Re-settle via barter, then delete the receivable -> wallet balance still untouched.
      await db.settleReceivableBarterMutation(receivableId: rec.id);
      await bloc.stream.firstWhere((s) => s.totalPendingReceivables == 0);
      await db.softDeleteReceivable(rec.id);
      final afterDelRec = await bloc.stream.firstWhere((s) => s.receivables.isEmpty);
      expect(afterDelRec.wallets.firstWhere((w) => w.id == walletId).balance, startBal - 100000);
      expect(afterDelRec.monthlyCashflow.expense, 100000);
    });

    testWidgets('SettleReceivableSheet toggles to Impas / Dibayarin and settles via BLoC', (tester) async {
      final db = AppDatabase(NativeDatabase.memory());
      addTearDown(db.close);
      final repo = DriftFinanceRepository(db);
      final bloc = FinanceBloc(repository: repo)..add(const LoadFinanceData());
      addTearDown(bloc.close);

      final loaded = await bloc.stream.firstWhere((s) => s.status == FinanceStatus.success);
      final walletId = loaded.wallets.first.id;
      final startBal = loaded.wallets.first.balance;
      final catId = loaded.categories.firstWhere((c) => c.type == 'expense').id;
      await repo.addSplitTransaction(
        walletId: walletId,
        categoryId: catId,
        amount: 80000,
        shares: const [SplitShareDraft(debtorName: 'Sari', amount: 40000)],
        notes: 'Kopi',
      );
      final withRec = await bloc.stream.firstWhere((s) => s.pendingReceivables.isNotEmpty);
      final rec = withRec.pendingReceivables.single;

      await tester.pumpWidget(BlocProvider<FinanceBloc>.value(
        value: bloc,
        child: MaterialApp(
          home: Scaffold(body: SettleReceivableSheet(receivable: rec, wallets: withRec.wallets)),
        ),
      ));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('settle_mode_barter')));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const Key('settle_barter_note_field')), 'Dibayarin kopi balik');
      await tester.tap(find.byKey(const Key('confirm_settle_receivable_btn')));
      await tester.pumpAndSettle();

      expect(bloc.state.totalPendingReceivables, 0);
      expect(bloc.state.wallets.firstWhere((w) => w.id == walletId).balance, startBal - 80000);
      expect(bloc.state.monthlyCashflow.expense, 80000);
      expect(bloc.state.monthlyCashflow.income, 0);
      expect(
        bloc.state.transactions.any((t) => SplitBillService.isBarterSettlementTransaction(t) && (t.notes ?? '').contains('Dibayarin kopi balik')),
        isTrue,
      );
    });
  });
}
