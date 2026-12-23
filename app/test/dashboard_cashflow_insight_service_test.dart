import 'package:fibonanci_app/data/database/app_database.dart';
import 'package:fibonanci_app/domain/services/dashboard_cashflow_insight_service.dart';
import 'package:fibonanci_app/domain/services/split_bill_service.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final ref = DateTime(2026, 12, 22, 12, 0);
  final prev = DateTime(2026, 11, 15, 12, 0);

  WalletEntry wallet(String id, String type) => WalletEntry(
        id: id, profileId: 'p1', name: id, type: type, balance: 100000, currency: 'IDR',
        colorHex: '#26D9D9', iconName: 'bank', createdAt: ref, updatedAt: ref, isSynced: false, isDeleted: false,
      );

  CategoryEntry cat(String id, String name, {String type = 'expense'}) => CategoryEntry(
        id: id, name: name, type: type, iconName: 'utensils', colorHex: '#EF4444',
        createdAt: ref, updatedAt: ref, isSynced: false, isDeleted: false,
      );

  TransactionEntry tx(
    String id, String type, double amount, {
    String walletId = 'w_bank', String catId = 'c1', DateTime? date,
    String source = 'manual', String? refTag, bool isDeleted = false,
  }) =>
      TransactionEntry(
        id: id, profileId: 'p1', walletId: walletId, categoryId: catId, amount: amount, type: type,
        transactionDate: date ?? ref, source: source, externalRef: refTag,
        createdAt: ref, updatedAt: ref, isSynced: false, isDeleted: isDeleted,
      );

  final cats = [
    cat('c1', 'Makanan & Minuman'), cat('c2', 'Kopi & Kafe'), cat('c3', 'Transportasi'),
    cat('c4', 'Belanja & Kebutuhan'), cat('c5', 'Tagihan & Utilitas'),
    cat('11111111-1111-4111-8111-111111111111', 'Transfer Antar Rekening'),
  ];

  test('computes real month-over-month delta, goal progress, and compares thisMonth vs lastMonth on radar', () {
    final wallets = [wallet('w_bank', 'bank'), wallet('w_ewallet', 'ewallet')];
    final txs = [
      tx('i_prev', 'income', 1000000, date: prev),
      tx('i_now', 'income', 1240000, date: ref),
      tx('i_reimb', 'income', 500000, date: ref, source: SplitBillService.reimbursementSource, refTag: 'reimburse_r1'),
      tx('e_prev', 'expense', 300000, catId: 'c1', date: prev),
      tx('e_now', 'expense', 150000, catId: 'c2', date: ref),
      tx('e_split', 'expense', 100000, catId: 'c1', date: ref),
      tx('e_nan', 'expense', double.nan, catId: 'c3', date: ref),
      tx('e_neg', 'income', -9999, date: ref),
      tx('e_del', 'income', 999999, date: ref, isDeleted: true),
      tx('e_pocket', 'expense', 500000, catId: 'c4', date: ref, refTag: 'pocket_in_p1'),
    ];
    final recs = [
      ReceivableEntry(
        id: 'r1', profileId: 'p1', transactionId: 'e_split', debtorName: 'Budi', amount: 40000,
        isSettled: false, createdAt: ref, updatedAt: ref, isSynced: false, isDeleted: false,
      ),
    ];

    final res = DashboardCashflowInsightService.compute(
      earning: 1240000, spending: 210000, filteredTransactions: txs, allTransactions: txs,
      wallets: wallets, categories: cats, receivables: recs,
      isFiltering: false, monthlyIncomeTarget: 5000000, referenceDate: ref,
    );

    expect(res.monthEarning, 1240000);
    expect(res.prevMonthEarning, 1000000);
    expect(res.earningDeltaPercent, closeTo(24.0, 0.01));
    expect(res.earningGoalProgress, closeTo(1240000 / 5000000, 0.001));
    expect(res.hasRadarData, isTrue);
    expect(res.radarAxes.length, 5);
    expect(res.radarSeries.map((s) => s.kind), [RadarSeriesKind.thisMonth, RadarSeriesKind.lastMonth]);
    // Split bill deducts Budi's 40k share from c1 expense -> 60k
    final c1Idx = res.radarAxes.indexWhere((a) => a.categoryId == 'c1');
    expect(res.radarSeries.first.values[c1Idx], 60000);
  });

  test('falls back to wallet-type comparison (Bank vs E-Wallet) when no previous month spend exists', () {
    final wallets = [wallet('w_bank', 'bank'), wallet('w_ewallet', 'ewallet')];
    final txs = [
      tx('e1', 'expense', 80000, walletId: 'w_bank', catId: 'c1'),
      tx('e2', 'expense', 40000, walletId: 'w_ewallet', catId: 'c2'),
    ];
    final res = DashboardCashflowInsightService.compute(
      earning: 0, spending: 120000, filteredTransactions: txs, allTransactions: txs,
      wallets: wallets, categories: cats, receivables: const [],
      isFiltering: false, referenceDate: ref,
    );
    expect(res.earningDeltaPercent, isNull);
    expect(res.hasIncomeGoal, isFalse);
    expect(res.radarSeries.map((s) => s.kind), [RadarSeriesKind.walletBank, RadarSeriesKind.walletEwallet]);
    expect(res.hasRadarData, isTrue);
  });

  test('handles empty, zero, non-finite inputs gracefully without NaN or Infinity', () {
    final res = DashboardCashflowInsightService.compute(
      earning: double.nan, spending: double.infinity, filteredTransactions: const [], allTransactions: const [],
      wallets: const [], categories: cats, receivables: const [],
      isFiltering: false, monthlyIncomeTarget: -100, referenceDate: ref,
    );
    expect(res.earning, 0);
    expect(res.spending, 0);
    expect(res.earningGoalProgress, 0);
    expect(res.hasIncomeGoal, isFalse);
    expect(res.hasRadarData, isFalse);
  });
}
