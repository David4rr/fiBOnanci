import 'dart:math' as math;

import '../../data/database/app_database.dart';
import 'pocket_ledger_matcher.dart';
import 'split_bill_service.dart';

/// Semantic label key for a spending radar series (localized in UI layer).
enum RadarSeriesKind { thisMonth, lastMonth, walletBank, walletEwallet, walletCash, current }

class RadarAxisMeta {
  final String categoryId, rawName;
  const RadarAxisMeta({required this.categoryId, required this.rawName});
}

class RadarSeriesData {
  final RadarSeriesKind kind;
  final List<double> values;
  const RadarSeriesData({required this.kind, required this.values});
  double get maxValue => values.fold<double>(0.0, (m, v) => v > m ? v : m);
}

class SpendingCategoryShare {
  final String categoryId, rawName;
  final double amount, share;
  const SpendingCategoryShare({required this.categoryId, required this.rawName, required this.amount, required this.share});
}

class DashboardCashflowInsight {
  final double earning, spending, monthEarning, prevMonthEarning, earningGoalProgress, radarMaxValue;
  final double? earningDeltaPercent, monthlyIncomeTarget;
  final List<RadarAxisMeta> radarAxes;
  final List<RadarSeriesData> radarSeries;
  final List<SpendingCategoryShare> topCategories;
  final bool hasRadarData;

  const DashboardCashflowInsight({
    required this.earning, required this.spending, required this.monthEarning, required this.prevMonthEarning,
    required this.earningDeltaPercent, required this.monthlyIncomeTarget, required this.earningGoalProgress,
    required this.radarAxes, required this.radarSeries, required this.radarMaxValue, required this.hasRadarData,
    this.topCategories = const [],
  });

  double get net => earning - spending;
  bool get hasIncomeGoal => monthlyIncomeTarget != null && monthlyIncomeTarget! > 0;
}

/// Pure domain calculator backing the Dashboard Earning / Spending carousel cards.
class DashboardCashflowInsightService {
  static const _transferSentinelId = '11111111-1111-4111-8111-111111111111';
  static const int _maxAxes = 5;

  static DashboardCashflowInsight compute({
    required double earning, required double spending,
    required List<TransactionEntry> filteredTransactions, required List<TransactionEntry> allTransactions,
    required List<WalletEntry> wallets, required List<CategoryEntry> categories,
    required List<ReceivableEntry> receivables, required bool isFiltering,
    String? walletFilter, double? monthlyIncomeTarget, DateTime? referenceDate,
  }) {
    final safeEarning = earning.isFinite && earning > 0 ? earning : 0.0;
    final safeSpending = spending.isFinite && spending > 0 ? spending : 0.0;
    final now = (referenceDate ?? DateTime.now()).toLocal();
    final prevMonth = DateTime(now.year, now.month - 1, 1);
    final recTotals = walletFilter == null ? SplitBillService.totalsByTransaction(receivables) : const <String, double>{};
    final walletTypeById = {for (final w in wallets) w.id: w.type.toLowerCase()};

    double monthEarning = 0.0, prevMonthEarning = 0.0;
    final activeExp = <String, double>{}, prevExp = <String, double>{};
    final expByTypeAndCat = <String, Map<String, double>>{};
    final typeTotals = <String, double>{};

    bool inWallet(TransactionEntry tx) =>
        walletFilter == null || tx.walletId == walletFilter || tx.destinationWalletId == walletFilter;

    double effExpense(TransactionEntry tx) => walletFilter != null
        ? (SplitBillService.isBarterSettlementTransaction(tx) ? 0.0 : tx.amount)
        : SplitBillService.effectiveExpenseAmount(tx, recTotals);

    void recordActive(TransactionEntry tx, double eff) {
      activeExp[tx.categoryId] = (activeExp[tx.categoryId] ?? 0.0) + eff;
      final wt = walletTypeById[tx.walletId];
      if (wt == 'bank' || wt == 'ewallet' || wt == 'cash') {
        typeTotals[wt!] = (typeTotals[wt] ?? 0.0) + eff;
        final bucket = expByTypeAndCat.putIfAbsent(wt, () => <String, double>{});
        bucket[tx.categoryId] = (bucket[tx.categoryId] ?? 0.0) + eff;
      }
    }

    for (final tx in allTransactions) {
      if (tx.isDeleted || !tx.amount.isFinite || tx.amount <= 0) continue;
      if (!inWallet(tx) || PocketLedgerMatcher.isPocketRef(tx.externalRef)) continue;
      final d = tx.transactionDate.toLocal();
      final isNow = d.year == now.year && d.month == now.month;
      final isPrev = d.year == prevMonth.year && d.month == prevMonth.month;
      if (tx.type == 'income' && !SplitBillService.isReimbursementTransaction(tx)) {
        if (isNow) monthEarning += tx.amount;
        if (isPrev) prevMonthEarning += tx.amount;
      } else if (tx.type == 'expense') {
        final eff = effExpense(tx);
        if (!eff.isFinite || eff <= 0) continue;
        if (isNow && !isFiltering) recordActive(tx, eff);
        if (isPrev) prevExp[tx.categoryId] = (prevExp[tx.categoryId] ?? 0.0) + eff;
      }
    }

    if (isFiltering) {
      for (final tx in filteredTransactions) {
        if (tx.isDeleted || tx.type != 'expense' || !tx.amount.isFinite || tx.amount <= 0) continue;
        if (!inWallet(tx) || PocketLedgerMatcher.isPocketRef(tx.externalRef)) continue;
        final eff = effExpense(tx);
        if (eff.isFinite && eff > 0) recordActive(tx, eff);
      }
    }

    final deltaPct = prevMonthEarning > 0
        ? (((monthEarning - prevMonthEarning) / prevMonthEarning) * 100.0).clamp(-999.0, 999.0)
        : null;
    final validTarget = (monthlyIncomeTarget != null && monthlyIncomeTarget.isFinite && monthlyIncomeTarget > 0)
        ? monthlyIncomeTarget
        : null;
    final todayTotal = safeEarning + safeSpending;
    final progress = validTarget != null
        ? (monthEarning / validTarget).clamp(0.0, 1.0)
        : (todayTotal > 0 ? (safeEarning / totalClampBase(todayTotal)).clamp(0.0, 1.0) : 0.0);

    final axes = _buildAxes(activeExp, prevExp, categories, isFiltering);
    final series = _buildSeries(axes, activeExp, prevExp, expByTypeAndCat, typeTotals, isFiltering);
    final maxVal = series.fold<double>(0.0, (m, s) => math.max(m, s.maxValue));
    final topCats = _buildTopCategories(activeExp, categories);

    return DashboardCashflowInsight(
      earning: safeEarning, spending: safeSpending, monthEarning: monthEarning, prevMonthEarning: prevMonthEarning,
      earningDeltaPercent: deltaPct, monthlyIncomeTarget: validTarget, earningGoalProgress: progress,
      radarAxes: axes, radarSeries: series, radarMaxValue: maxVal, hasRadarData: maxVal > 0 && axes.length >= 3,
      topCategories: topCats,
    );
  }

  static List<SpendingCategoryShare> _buildTopCategories(Map<String, double> activeExp, List<CategoryEntry> categories) {
    final catMap = {for (final c in categories) if (!c.isDeleted) c.id: c};
    final valid = activeExp.entries.where((e) => e.key != _transferSentinelId && e.value.isFinite && e.value > 0).toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final total = valid.fold<double>(0.0, (s, e) => s + e.value);
    if (total <= 0) return const [];
    return [for (final e in valid.take(3)) SpendingCategoryShare(categoryId: e.key, rawName: catMap[e.key]?.name ?? 'Lainnya', amount: e.value, share: (e.value / total).clamp(0.0, 1.0))];
  }

  static double totalClampBase(double v) => v.isFinite && v > 0 ? v : 1.0;

  static List<RadarAxisMeta> _buildAxes(Map<String, double> activeExp, Map<String, double> prevExp, List<CategoryEntry> categories, bool isFiltering) {
    final combined = <String, double>{...activeExp};
    if (!isFiltering) prevExp.forEach((id, v) => combined[id] = (combined[id] ?? 0.0) + v);
    final catMap = {for (final c in categories) if (!c.isDeleted) c.id: c};
    final ranked = combined.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
    final ids = <String>[for (final e in ranked) if (e.key != _transferSentinelId) e.key].take(_maxAxes).toList();
    for (final cat in categories) {
      if (ids.length >= _maxAxes) break;
      if (cat.isDeleted || cat.type != 'expense' || cat.id == _transferSentinelId || ids.contains(cat.id)) continue;
      ids.add(cat.id);
    }
    return [for (final id in ids) RadarAxisMeta(categoryId: id, rawName: catMap[id]?.name ?? 'Lainnya')];
  }

  static List<RadarSeriesData> _buildSeries(
    List<RadarAxisMeta> axes, Map<String, double> activeExp, Map<String, double> prevExp,
    Map<String, Map<String, double>> expByType, Map<String, double> typeTotals, bool isFiltering,
  ) {
    if (axes.isEmpty) return const [];
    if (!isFiltering && prevExp.values.any((v) => v > 0)) {
      return [
        RadarSeriesData(kind: RadarSeriesKind.thisMonth, values: [for (final a in axes) activeExp[a.categoryId] ?? 0.0]),
        RadarSeriesData(kind: RadarSeriesKind.lastMonth, values: [for (final a in axes) prevExp[a.categoryId] ?? 0.0]),
      ];
    }
    final types = typeTotals.entries.where((e) => e.value > 0).toList()..sort((a, b) => b.value.compareTo(a.value));
    if (types.length >= 2) {
      return [
        for (final t in types.take(2))
          RadarSeriesData(kind: _walletKind(t.key), values: [for (final a in axes) expByType[t.key]?[a.categoryId] ?? 0.0]),
      ];
    }
    return [
      RadarSeriesData(
        kind: types.length == 1 ? _walletKind(types.first.key) : RadarSeriesKind.current,
        values: [for (final a in axes) activeExp[a.categoryId] ?? 0.0],
      ),
    ];
  }

  static RadarSeriesKind _walletKind(String t) => switch (t) {
        'bank' => RadarSeriesKind.walletBank,
        'ewallet' => RadarSeriesKind.walletEwallet,
        'cash' => RadarSeriesKind.walletCash,
        _ => RadarSeriesKind.current,
      };
}
