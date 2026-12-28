import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:intl/intl.dart';
import 'package:fibonanci_app/data/database/app_database.dart';
import 'package:fibonanci_app/domain/services/daily_pace_calculator.dart';
import 'package:fibonanci_app/domain/services/safe_to_spend_service.dart';
import 'package:fibonanci_app/domain/services/split_bill_service.dart';
import 'package:fibonanci_app/presentation/widgets/dashboard_bento_grid.dart';
import 'package:fibonanci_app/presentation/modals/dashboard_modals.dart';

void main() {
  setUpAll(() {
    initializeDateFormatting('id_ID', null);
  });

  group('Dashboard Total Asset & Dynamic Daily Pace Smart Text Tests', () {
    final currencyFormatter = NumberFormat.currency(locale: 'id_ID', symbol: 'Rp ', decimalDigits: 0);

    final w1 = WalletEntry(
      id: 'w1',
      name: 'BCA Utama',
      type: 'bank',
      currency: 'IDR',
      balance: 5000000.0,
      colorHex: '#10B981',
      iconName: 'account_balance',
      createdAt: DateTime.now(),
      updatedAt: DateTime.now(),
      isSynced: true,
      isDeleted: false,
    );

    final w2 = WalletEntry(
      id: 'w2',
      name: 'Mandiri Tabungan',
      type: 'bank',
      currency: 'IDR',
      balance: 15000000.0,
      colorHex: '#3B82F6',
      iconName: 'account_balance',
      createdAt: DateTime.now(),
      updatedAt: DateTime.now(),
      isSynced: true,
      isDeleted: false,
    );

    final w3 = WalletEntry(
      id: 'w3',
      name: 'SeaBank Vault',
      type: 'bank',
      currency: 'IDR',
      balance: 30000000.0,
      colorHex: '#F59E0B',
      iconName: 'account_balance',
      createdAt: DateTime.now(),
      updatedAt: DateTime.now(),
      isSynced: true,
      isDeleted: false,
    );

    final List<WalletEntry> allWallets = [w1, w2, w3]; // Grand total assets = 50,000,000

    testWidgets('Card 2 preserves Total Asset (50M across 3 wallets) even when Safe-to-Spend is isolated to 1 wallet (5M)', (tester) async {
      // User selects only w1 (BCA = 5M) for Safe-to-Spend
      final metrics = SafeToSpendService.calculate(
        wallets: allWallets,
        subscriptions: const [],
        selectedWalletIds: {'w1'},
        referenceDate: DateTime(2026, 11, 1),
      );

      expect(metrics.totalRealBalance, equals(50000000.0)); // Grand total assets
      expect(metrics.operationalBalance, equals(5000000.0)); // Operational wallet only
      expect(metrics.safeToSpendMonthly, equals(5000000.0));
      expect(metrics.selectedWalletsCount, equals(1));
      expect(metrics.isAllWallets, isFalse);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: DashboardBentoGrid(
              metrics: metrics,
              wallets: allWallets,
              subscriptions: const [],
              currencyFormatter: currencyFormatter,
              onNavigateToWallets: () {},
              onNavigateToSubscriptions: () {},
              todayExpense: 0.0,
              referenceDate: DateTime(2026, 11, 1),
            ),
          ),
        ),
      );

      // V2 Hero Folder: Safe-to-Spend shows operational amount
      expect(find.text('Rp 5.000.000'), findsOneWidget);
      expect(find.text('Aman (1 akun)'), findsOneWidget);

      // V2 Wealth & Bills Band: preserves true Grand Total Assets (50M) and all 3 accounts
      expect(find.text('Rp 50.000.000'), findsOneWidget);
      expect(find.text('Total Kekayaan'), findsOneWidget);
      expect(find.text('3 rekening aktif'), findsOneWidget);

      // Daily quota intact row for 0 expenses on Day 1
      expect(find.text('Kuota hari ini utuh'), findsOneWidget);
    });

    testWidgets('Card 4 dynamically updates smart text when user has spent today', (tester) async {
      final metrics = SafeToSpendService.calculate(
        wallets: allWallets,
        subscriptions: const [],
        selectedWalletIds: null, // all wallets
        referenceDate: DateTime(2026, 11, 1),
      );

      // Scenario 1: User spent 500,000 today (under budget, spend ratio <= 0.4)
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: DashboardBentoGrid(
              metrics: metrics,
              wallets: allWallets,
              subscriptions: const [],
              currencyFormatter: currencyFormatter,
              onNavigateToWallets: () {},
              onNavigateToSubscriptions: () {},
              todayExpense: 500000.0,
              referenceDate: DateTime(2026, 11, 1),
            ),
          ),
        ),
      );

      expect(find.text('Sisa hari ini'), findsOneWidget);
      // Daily quota drops from Rp 1.666.667 by Rp 500.000 -> Rp 1.166.667
      expect(find.text('Rp 1.166.667'), findsOneWidget);

      // Tap daily quota region inside Hero Folder to open DailyPaceModal
      await tester.tap(find.byKey(const Key('dashboard_hero_daily_tap')));
      await tester.pumpAndSettle();

      // Verify smart contextual banner in modal & matching nominal
      expect(find.text('Belanja sangat terukur, mayoritas kuota harian terselamatkan.'), findsOneWidget);
      expect(find.text('Pengeluaran Hari Ini'), findsOneWidget);
      expect(find.text('Sisa Kuota Hari Ini'), findsOneWidget);
      expect(find.text('Rp 1.166.667'), findsNWidgets(2));
    });

    test('DailyPaceCalculator drops accurately without double-counting, handles split, barter, wallet filter & extremes', () {
      final now = DateTime(2026, 11, 1, 12, 0);
      final wOp = w1.copyWith(balance: 2960000);
      final mAfter40k = SafeToSpendService.calculate(wallets: [wOp], subscriptions: const [], referenceDate: now);
      final p40k = DailyPaceCalculator.calculate(metrics: mAfter40k, todayExpense: 40000, todayOperationalDebit: 40000);
      expect(p40k.dailyLimit, closeTo(100000, 0.01));
      expect(p40k.remainingQuota, closeTo(60000, 0.01));
      expect(p40k.displayAmount, closeTo(60000, 0.01));
      expect(p40k.isOverBudget, isFalse);

      // Exact quota hit -> Rp 0 and NOT over budget
      final mHit = SafeToSpendService.calculate(wallets: [w1.copyWith(balance: 2900000)], subscriptions: const [], referenceDate: now);
      final pHit = DailyPaceCalculator.calculate(metrics: mHit, todayExpense: 100000, todayOperationalDebit: 100000);
      expect(pHit.remainingQuota, closeTo(0, 0.01));
      expect(pHit.displayAmount, 0);
      expect(pHit.isOverBudget, isFalse);

      // Over quota -> Card 4 clamps at 0, remainingQuota stays negative for modal
      final mOver = SafeToSpendService.calculate(wallets: [w1.copyWith(balance: 2880000)], subscriptions: const [], referenceDate: now);
      final pOver = DailyPaceCalculator.calculate(metrics: mOver, todayExpense: 120000, todayOperationalDebit: 120000);
      expect(pOver.remainingQuota, closeTo(-20000, 0.01));
      expect(pOver.displayAmount, 0);
      expect(pOver.isOverBudget, isTrue);

      // Split bill, barter settlement, deleted row, pocket transfer, and excluded wallet
      TransactionEntry tx(String id, String wId, double amt, {String type = 'expense', String src = 'manual', String? ref, bool del = false}) =>
          TransactionEntry(
            id: id, walletId: wId, categoryId: 'c1', amount: amt, type: type,
            transactionDate: now, source: src, externalRef: ref,
            createdAt: now, updatedAt: now, isSynced: true, isDeleted: del,
          );
      final rec = ReceivableEntry(
        id: 'r1', transactionId: 't_split', debtorName: 'Budi', amount: 46400,
        isSettled: false, createdAt: now, updatedAt: now, isSynced: true, isDeleted: false,
      );
      final usage = DailyPaceCalculator.computeTodayUsage(
        todayTransactions: [
          tx('t_split', 'w1', 58000),
          tx('t_barter', 'w1', 11600, src: SplitBillService.barterSource, ref: '${SplitBillService.barterRefPrefix}r9'),
          tx('t_other_wallet', 'w2', 50000),
          tx('t_pocket', 'w1', 100000, type: 'transfer', ref: 'pocket_in_p1'),
          tx('t_del', 'w1', 25000, del: true),
          tx('t_nan', 'w1', double.nan),
        ],
        receivables: [rec],
        metrics: SafeToSpendService.calculate(wallets: [w1, w2], subscriptions: const [], selectedWalletIds: {'w1'}, referenceDate: now),
      );
      expect(usage.effectiveExpense, closeTo(23200, 0.01)); // 11.600 own split share + 11.600 barter
      expect(usage.operationalWalletDebit, closeTo(58000, 0.01)); // barter, w2, pocket, deleted, NaN excluded

      // Non-finite inputs never produce NaN/negative display
      final pBad = DailyPaceCalculator.calculate(metrics: mAfter40k, todayExpense: double.nan, todayOperationalDebit: double.infinity);
      expect(pBad.displayAmount.isFinite, isTrue);
      expect(pBad.todayExpense, 0);
    });

    testWidgets('DailyPaceModal shows encouraging empty-expense banner when todayExpense is 0', (tester) async {
      final metrics = SafeToSpendService.calculate(
        wallets: allWallets,
        subscriptions: const [],
        selectedWalletIds: {'w1'},
        referenceDate: DateTime(2026, 11, 1),
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (ctx) => ElevatedButton(
                onPressed: () => DailyPaceModal.show(ctx, metrics, todayExpense: 0.0, referenceDate: DateTime(2026, 11, 1)),
                child: const Text('Open Modal'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open Modal'));
      await tester.pumpAndSettle();

      expect(find.text('Pondasi awal bulan kokoh, alokasi harian utuh menjaga ritme awal.'), findsOneWidget);
      expect(find.text('Pengeluaran Hari Ini'), findsOneWidget);
      expect(find.text('Batas Aman Belanja / Hari'), findsOneWidget);
    });
  });
}
