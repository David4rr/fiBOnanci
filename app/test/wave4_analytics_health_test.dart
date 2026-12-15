import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'package:fibonanci_app/data/database/app_database.dart';
import 'package:fibonanci_app/domain/services/cashflow_analytics_service.dart';
import 'package:fibonanci_app/domain/services/cashflow_calendar_service.dart';
import 'package:fibonanci_app/domain/services/financial_health_pillar_builder.dart';
import 'package:fibonanci_app/domain/services/financial_health_service.dart';
import 'package:fibonanci_app/domain/services/financial_report_service.dart';
import 'package:fibonanci_app/domain/services/safe_to_spend_service.dart';
import 'package:fibonanci_app/presentation/modals/report/category_donut_chart.dart';
import 'package:fibonanci_app/presentation/modals/report/category_donut_painter.dart';

void main() {
  setUpAll(() async {
    await initializeDateFormatting('id_ID', null);
  });

  final ref = DateTime(2026, 12, 10, 12, 0);

  WalletEntry wallet(String id, String name, double balance, {bool deleted = false}) => WalletEntry(
        id: id,
        name: name,
        type: 'bank',
        currency: 'IDR',
        balance: balance,
        colorHex: '#0066AE',
        iconName: 'bank',
        createdAt: ref,
        updatedAt: ref,
        isSynced: false,
        isDeleted: deleted,
      );

  PocketEntry pocket(String id, String type, double current, {bool deleted = false}) => PocketEntry(
        id: id,
        name: id,
        type: type,
        colorHex: '#7DF24E',
        iconName: 'flag',
        currentAmount: current,
        autoSweepSurplus: false,
        reminderEnabled: true,
        createdAt: ref,
        updatedAt: ref,
        isSynced: false,
        isDeleted: deleted,
      );

  SubscriptionEntry sub(String id, String walletId, double cost, {String status = 'active', bool deleted = false}) =>
      SubscriptionEntry(
        id: id,
        walletId: walletId,
        categoryId: 'c1',
        title: id,
        cost: cost,
        billingCycle: 'monthly',
        dueDay: 15,
        nextDueDate: DateTime(2026, 12, 15),
        autoDeduct: false,
        status: status,
        isInstallment: false,
        paidCycles: 0,
        createdAt: ref,
        updatedAt: ref,
        isSynced: false,
        isDeleted: deleted,
      );

  TransactionEntry tx(
    String id, {
    String walletId = 'w1',
    String? destId,
    String categoryId = 'c1',
    double amount = 100000,
    String type = 'expense',
    DateTime? date,
    String? notes,
    String? externalRef,
    String source = 'manual',
    bool deleted = false,
  }) =>
      TransactionEntry(
        id: id,
        walletId: walletId,
        destinationWalletId: destId,
        categoryId: categoryId,
        amount: amount,
        type: type,
        notes: notes,
        externalRef: externalRef,
        transactionDate: date ?? ref,
        source: source,
        createdAt: ref,
        updatedAt: ref,
        isSynced: false,
        isDeleted: deleted,
      );

  group('Wave 4 — CashflowAnalyticsService', () {
    test('computeWeeklySpending excludes global transfers, deleted, negative, pocket, reimbursements, and applies split shares', () {
      final txs = [
        tx('split_exp', amount: 100000, type: 'expense'),
        tx('internal_xfer', amount: 500000, type: 'transfer', destId: 'w2'),
        tx('deleted_exp', amount: 300000, type: 'expense', deleted: true),
        tx('neg_exp', amount: -200000, type: 'expense'),
        tx('nan_exp', amount: double.nan, type: 'expense'),
        tx('pocket_in', amount: 150000, type: 'transfer', externalRef: 'pocket_in_p1'),
        tx('salary', amount: 800000, type: 'income'),
        tx('reimb', amount: 60000, type: 'income', source: 'reimbursement', externalRef: 'reimburse_r1'),
      ];
      final recs = [
        ReceivableEntry(
          id: 'r1',
          transactionId: 'split_exp',
          debtorName: 'Budi',
          amount: 60000,
          isSettled: false,
          createdAt: ref,
          updatedAt: ref,
          isSynced: false,
          isDeleted: false,
        ),
      ];

      final globalExp = CashflowAnalyticsService.computeWeeklySpending(txs, referenceDate: ref, receivables: recs);
      final globalInc = CashflowAnalyticsService.computeWeeklySpending(txs, referenceDate: ref, type: 'income', receivables: recs);
      expect(globalExp.reduce((a, b) => a + b), 40000.0);
      expect(globalInc.reduce((a, b) => a + b), 800000.0);
    });

    test('compute30DaySeries skips deleted, self-transfers, tomorrow fold, and handles pocket_out as wallet inflow', () {
      final txs = [
        tx('del', amount: 90000, type: 'expense', deleted: true),
        tx('self', amount: 250000, type: 'transfer', destId: 'w1'),
        tx('tomorrow', amount: 75000, type: 'expense', date: DateTime(2026, 12, 11, 9, 0)),
        tx('pk_out', amount: 120000, type: 'transfer', externalRef: 'pocket_out_p1'),
        tx('today', amount: 50000, type: 'expense'),
      ];
      final expSeries = CashflowAnalyticsService.compute30DaySeries(txs, type: 'expense', walletId: 'w1', referenceDate: ref);
      final incSeries = CashflowAnalyticsService.compute30DaySeries(txs, type: 'income', walletId: 'w1', referenceDate: ref);
      expect(expSeries[29], 50000.0);
      expect(incSeries[29], 120000.0);
    });

    test('filterTransactions drops deleted rows and does not substitute wallets.first for missing walletId', () {
      final wallets = [wallet('w1', 'BCA Utama', 1000000)];
      final txs = [
        tx('deleted', walletId: 'w1', notes: 'Kopi', deleted: true),
        tx('orphan', walletId: 'w_missing', notes: 'Mie'),
      ];
      expect(CashflowAnalyticsService.filterTransactions(transactions: txs, wallets: wallets, query: 'kopi'), isEmpty);
      expect(CashflowAnalyticsService.filterTransactions(transactions: txs, wallets: wallets, query: 'bca'), isEmpty);
    });
  });

  group('Wave 4 — Calendar, Safe-to-Spend & FinancialReportService', () {
    test('CashflowCalendarService excludes pocket/transfer from streak/count, ignores future month totals, marks overPace on zero pace', () {
      final txs = [
        tx('early_xfer', amount: 500000, type: 'transfer', destId: 'w2', date: DateTime(2026, 12, 1)),
        tx('pocket_in', amount: 200000, type: 'transfer', externalRef: 'pocket_in_p1', date: DateTime(2026, 12, 2)),
        tx('today_exp', amount: 40000, type: 'expense', date: DateTime(2026, 12, 10)),
        tx('future_inc', amount: 999000, type: 'income', date: DateTime(2026, 12, 20)),
      ];
      final report = CashflowCalendarService.calculate(
        transactions: txs,
        year: 2026,
        month: 12,
        dailySafePace: 0.0,
        referenceDate: ref,
      );
      expect(report.dailySummaries[1]!.status, DayActivityStatus.neutral);
      expect(report.dailySummaries[1]!.transactionCount, 0);
      expect(report.dailySummaries[10]!.status, DayActivityStatus.overPace);
      expect(report.dailySummaries[10]!.isHematDay, isFalse);
      expect(report.monthTotalIncome, 0.0);
      expect(report.monthTotalExpense, 40000.0);
      expect(report.currentStreak, 0);
    });

    test('SafeToSpendService intersects stale deleted selectedWalletIds and excludes deleted-wallet subscriptions', () {
      final wallets = [
        wallet('w_spend', 'Operational', 1000000),
        wallet('w_vault', 'Savings Vault', 9000000),
        wallet('w_deleted', 'Old Bank', 500000, deleted: true),
      ];
      final subs = [
        sub('s_ok', 'w_spend', 200000),
        sub('s_vault', 'w_vault', 300000),
        sub('s_deleted', 'w_deleted', 400000),
      ];
      final metrics = SafeToSpendService.calculate(
        wallets: wallets,
        subscriptions: subs,
        selectedWalletIds: {'w_spend', 'w_deleted'},
        referenceDate: ref,
      );
      expect(metrics.isAllWallets, isFalse);
      expect(metrics.operationalBalance, 1000000.0);
      expect(metrics.pendingBills, 200000.0);

      final allMetrics = SafeToSpendService.calculate(wallets: wallets, subscriptions: subs, referenceDate: ref);
      expect(allMetrics.pendingBills, 500000.0); // excludes s_deleted
    });

    test('FinancialReportService captures final microsecond, uses elapsed days, bounds 3M, counts net tx, reconciles deleted wallet', () {
      final wallets = [
        wallet('w1', 'BCA', 1000000),
        wallet('w_old', 'Closed Bank', 500000, deleted: true),
      ];
      final range = FinancialReportService.resolveGranularityRange(ReportGranularity.month, 0, ref);
      final lastMicro = range.end;
      final txs = [
        tx('old_w_exp', walletId: 'w_old', amount: 100000, type: 'expense', date: DateTime(2026, 12, 5)),
        tx('full_split', walletId: 'w1', amount: 50000, type: 'expense', date: DateTime(2026, 12, 6)),
        tx('future_tx', walletId: 'w1', amount: 400000, type: 'expense', date: DateTime(2027, 1, 5)),
        tx('edge_micro', walletId: 'w1', amount: 100000, type: 'expense', date: lastMicro),
      ];
      final recs = [
        ReceivableEntry(
          id: 'r_full',
          transactionId: 'full_split',
          debtorName: 'Ani',
          amount: 50000,
          isSettled: false,
          createdAt: ref,
          updatedAt: ref,
          isSynced: false,
          isDeleted: false,
        ),
      ];

      final report = FinancialReportService.generate(
        wallets: wallets,
        pockets: const [],
        categories: const [],
        transactions: txs,
        subscriptions: const [],
        receivables: recs,
        granularity: ReportGranularity.month,
        periodOffset: 0,
        referenceDate: ref,
      );
      expect(report.totalExpense, 200000.0); // old_w_exp + edge_micro
      expect(report.totalTxCount, 2); // excludes 100% talangan full_split
      expect(report.dailyAverageExpense, closeTo(20000.0, 0.01)); // 10 elapsed days in Dec
      expect(report.savingsRatePercent, isNull); // zero income
      expect(report.walletBreakdown.fold<double>(0.0, (s, w) => s + w.expense), 200000.0);

      final threeM = FinancialReportService.generate(
        wallets: wallets,
        pockets: const [],
        categories: const [],
        transactions: txs,
        subscriptions: const [],
        receivables: recs,
        period: ReportPeriod.threeMonths,
        referenceDate: ref,
      );
      expect(threeM.totalExpense, 100000.0); // excludes future_tx and Dec 31 edge_micro
    });
  });

  group('Wave 4 — FinancialHealthService & CategoryDonutChart', () {
    test('FinancialHealthService returns 0 / insufficient data without synthetic 1M benchmark and filters inactive rows', () {
      final zeroSts = SafeToSpendService.calculate(wallets: const [], subscriptions: const [], referenceDate: ref);
      final report = FinancialHealthService.evaluate(
        wallets: [wallet('w_del', 'Del', 50000000, deleted: true)],
        pockets: [pocket('p_del', 'emergency', 20000000, deleted: true)],
        subscriptions: [
          sub('s_del', 'w1', 1000000, deleted: true),
          sub('s_paused', 'w1', 1000000, status: 'paused'),
        ],
        monthlyCashflow: const MonthlyCashflow(),
        safeToSpend: zeroSts,
        referenceDate: ref,
      );
      expect(report.overallScore, 0);
      expect(report.totalLiquidAssets, 0.0);
      expect(report.totalPocketsAmount, 0.0);
      expect(report.emergencyRunway.displayValue, '—');
      expect(report.emergencyRunway.targetNominal, 0.0);
      expect(report.fixedCommitment.displayValue, '—');
      expect(report.savingsMargin.displayValue, '—');
      expect(report.spendPacing.displayValue, '—');

      final commit = FinancialHealthPillarBuilder.buildCommitmentPillar(
        subscriptions: [sub('s_ok', 'w1', 3200000), sub('s_off', 'w1', 5000000, status: 'completed')],
        monthlyIncomeBenchmark: 10000000,
      );
      expect(commit.currentNominal, 3200000.0);
      expect(commit.isHealthy, isFalse); // aligned to 30% threshold
    });

    testWidgets('DonutRingPainter guards baseRadius/zero slices and CategoryDonutChart handles selectedIndex -1 & isIncome key', (tester) async {
      final slices = const [
        UnifiedDonutSlice(categoryId: 'cat_shared', name: 'Bonus', amount: 100, percentage: 50, txCount: 1, isIncome: true, color: Colors.green),
        UnifiedDonutSlice(categoryId: 'cat_shared', name: 'Food', amount: 100, percentage: 50, txCount: 1, isIncome: false, color: Colors.red),
        UnifiedDonutSlice(categoryId: 'cat_zero', name: 'Zero', amount: 0, percentage: 0, txCount: 0, isIncome: false, color: Colors.grey),
      ];
      expect(DonutRingPainter.computeSegments(slices, 200, 0), isEmpty);
      final segs = DonutRingPainter.computeSegments(slices, 200, 80);
      expect(segs.length, 3);
      expect(segs[0].sweepAngle, greaterThan(0));
      expect(segs[1].sweepAngle, greaterThan(0));
      expect(segs[2].sweepAngle, 0.0);

      final p1 = DonutRingPainter(slices: slices, totalSliceSum: 200, prevTotalSliceSum: 100, progress: 0.5, selectedIndex: null);
      final p2 = DonutRingPainter(slices: slices, totalSliceSum: 200, prevTotalSliceSum: 150, progress: 0.5, selectedIndex: null);
      expect(p1.shouldRepaint(p2), isTrue);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: CategoryDonutChart(
              slices: slices,
              centerTotal: 200,
              centerLabel: 'All',
              centerSublabel: '0%',
              selectedIndex: -1,
              onSelectIndex: (_) {},
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    });
  });
}
