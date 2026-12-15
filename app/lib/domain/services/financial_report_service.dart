import 'dart:math' as math;
import 'package:intl/intl.dart';
import '../../data/database/app_database.dart';
import 'cashflow_analytics_service.dart';
import 'financial_report_models.dart';
import 'pocket_ledger_matcher.dart';
import 'split_bill_service.dart';

export 'financial_report_models.dart';

class FinancialReportService {
  static DateFormat _buildFormatter(String pattern, String locale) {
    try {
      return DateFormat(pattern, locale);
    } on Exception {
      return DateFormat(pattern);
    }
  }

  static ReportDateRange resolveGranularityRange(ReportGranularity granularity, int offset, DateTime now) {
    final local = now.toLocal();
    switch (granularity) {
      case ReportGranularity.week:
        final start = DateTime(local.year, local.month, local.day - (local.weekday - 1) + (offset * 7));
        final end = DateTime(start.year, start.month, start.day + 6, 23, 59, 59, 999, 999);
        return ReportDateRange(start: start, end: end);
      case ReportGranularity.month:
        final start = DateTime(local.year, local.month + offset, 1);
        return ReportDateRange(start: start, end: DateTime(start.year, start.month + 1, 0, 23, 59, 59, 999, 999));
      case ReportGranularity.quarter:
        final currentQ = (local.month - 1) ~/ 3;
        final totalQ = local.year * 4 + currentQ + offset;
        final year = (totalQ / 4).floor();
        final startMonth = (totalQ - year * 4) * 3 + 1;
        final start = DateTime(year, startMonth, 1);
        final end = DateTime(year, startMonth + 3, 0, 23, 59, 59, 999, 999);
        return ReportDateRange(start: start, end: end);
    }
  }

  static String formatGranularityLabel(
    ReportGranularity granularity,
    int offset,
    DateTime now, {
    String localeCode = 'id',
  }) {
    final local = now.toLocal();
    final range = resolveGranularityRange(granularity, offset, local);
    final isEn = localeCode == 'en';
    final intlLocale = isEn ? 'en_US' : 'id_ID';
    switch (granularity) {
      case ReportGranularity.week:
        if (offset == 0) return isEn ? 'This Week' : 'Minggu Ini';
        if (offset == -1) return isEn ? 'Last Week' : 'Minggu Lalu';
        return _buildFormatter('d MMM', intlLocale).format(range.start);
      case ReportGranularity.month:
        final label = _buildFormatter('MMMM', intlLocale).format(range.start);
        return range.start.year == local.year ? label : '$label ${range.start.year}';
      case ReportGranularity.quarter:
        final q = ((range.start.month - 1) ~/ 3) + 1;
        return 'Q$q ${range.start.year}';
    }
  }

  static FinancialReportData generate({
    required List<WalletEntry> wallets,
    required List<PocketEntry> pockets,
    required List<CategoryEntry> categories,
    required List<TransactionEntry> transactions,
    required List<SubscriptionEntry> subscriptions,
    List<ReceivableEntry> receivables = const [],
    ReportPeriod period = ReportPeriod.thisMonth,
    ReportGranularity? granularity,
    int periodOffset = 0,
    DateTime? referenceDate,
  }) {
    final now = (referenceDate ?? DateTime.now()).toLocal();
    final endOfToday = DateTime(now.year, now.month, now.day, 23, 59, 59, 999, 999);
    final activeWallets = wallets.where((w) => !w.isDeleted && w.balance.isFinite).toList();
    final walletMap = {for (final w in wallets) w.id: w};
    final activePockets = pockets.where((p) => !p.isDeleted && p.currentAmount.isFinite && p.currentAmount >= 0).toList();
    final catMap = {for (final c in categories) c.id: c};

    final totalWalletBalance = activeWallets.fold<double>(0.0, (s, w) => s + w.balance);
    final totalPocketBalance = activePockets.fold<double>(0.0, (s, p) => s + p.currentAmount);
    final monthlyCommitted = subscriptions
        .where((s) => !s.isDeleted && s.status == 'active' && s.cost.isFinite && s.cost > 0)
        .fold<double>(0.0, (sum, s) => sum + s.cost);
    final customRange = granularity != null ? resolveGranularityRange(granularity, periodOffset, now) : null;

    final filteredTxs = transactions.where((tx) {
      if (tx.isDeleted || tx.type == 'transfer' || !tx.amount.isFinite || tx.amount <= 0) return false;
      if (PocketLedgerMatcher.isPocketRef(tx.externalRef) || SplitBillService.isReimbursementTransaction(tx)) return false;
      final d = tx.transactionDate.toLocal();
      if (customRange != null) return !d.isBefore(customRange.start) && !d.isAfter(customRange.end);
      switch (period) {
        case ReportPeriod.thisMonth:
          return d.year == now.year && d.month == now.month;
        case ReportPeriod.lastMonth:
          final prev = DateTime(now.year, now.month - 1, 1);
          return d.year == prev.year && d.month == prev.month;
        case ReportPeriod.threeMonths:
          final start = DateTime(now.year, now.month - 2, 1);
          return !d.isBefore(start) && !d.isAfter(endOfToday);
        case ReportPeriod.allTime:
          return true;
      }
    }).toList();

    double totalIncome = 0.0, totalExpense = 0.0;
    var countedTx = 0;
    final expCatSum = <String, double>{}, incCatSum = <String, double>{};
    final expCatCount = <String, int>{}, incCatCount = <String, int>{};
    final walletInc = <String, double>{}, walletExp = <String, double>{};
    final recTotals = SplitBillService.totalsByTransaction(receivables);

    for (final tx in filteredTxs) {
      if (tx.type == 'income') {
        countedTx++;
        totalIncome += tx.amount;
        incCatSum[tx.categoryId] = (incCatSum[tx.categoryId] ?? 0.0) + tx.amount;
        incCatCount[tx.categoryId] = (incCatCount[tx.categoryId] ?? 0) + 1;
        walletInc[tx.walletId] = (walletInc[tx.walletId] ?? 0.0) + tx.amount;
      } else if (tx.type == 'expense') {
        final eff = SplitBillService.effectiveExpenseAmount(tx, recTotals);
        if (!eff.isFinite || eff <= 0) continue;
        countedTx++;
        totalExpense += eff;
        expCatSum[tx.categoryId] = (expCatSum[tx.categoryId] ?? 0.0) + eff;
        expCatCount[tx.categoryId] = (expCatCount[tx.categoryId] ?? 0) + 1;
        walletExp[tx.walletId] = (walletExp[tx.walletId] ?? 0.0) + eff;
      }
    }

    final netCashflow = totalIncome - totalExpense;
    final double? savingsRatePercent = totalIncome > 0 ? (netCashflow / totalIncome) * 100.0 : null;
    final savingsRate = (savingsRatePercent ?? 0.0).clamp(-100.0, 100.0);

    final int daysCount;
    if (customRange != null) {
      final isInProgress = !now.isBefore(customRange.start) && now.isBefore(customRange.end);
      final effectiveEnd = isInProgress ? now : customRange.end;
      daysCount = math.max(1, CashflowAnalyticsService.calendarDayDiff(customRange.start, effectiveEnd) + 1);
    } else {
      daysCount = _resolveActiveDays(period, now, filteredTxs);
    }

    List<CategorySpendItem> buildCatList(Map<String, double> sums, Map<String, int> counts, double total) =>
        sums.entries.map((e) {
          final cat = catMap[e.key];
          return CategorySpendItem(
            categoryId: e.key, name: cat?.name ?? 'Tanpa Kategori', colorHex: cat?.colorHex ?? '#64748B',
            amount: e.value, percentage: total > 0 ? (e.value / total) * 100.0 : 0.0, txCount: counts[e.key] ?? 0,
          );
        }).toList()
          ..sort((a, b) => b.amount.compareTo(a.amount));

    final includedWalletIds = <String>{for (final w in activeWallets) w.id, ...walletInc.keys, ...walletExp.keys};
    final walletItems = includedWalletIds.map((id) {
      final w = walletMap[id];
      final isActive = w != null && !w.isDeleted;
      return WalletReportItem(
        walletId: id, name: w?.name ?? 'Rekening Dihapus', colorHex: w?.colorHex ?? '#64748B',
        balance: (isActive && w.balance.isFinite) ? w.balance : 0.0,
        income: walletInc[id] ?? 0.0, expense: walletExp[id] ?? 0.0,
      );
    }).toList()
      ..sort((a, b) => (b.expense + b.income).compareTo(a.expense + a.income));

    return FinancialReportData(
      period: period, totalIncome: totalIncome, totalExpense: totalExpense, netCashflow: netCashflow,
      savingsRate: savingsRate, savingsRatePercent: savingsRatePercent,
      dailyAverageExpense: totalExpense / daysCount, totalTxCount: countedTx,
      totalWalletBalance: totalWalletBalance, totalPocketBalance: totalPocketBalance,
      totalNetWorth: totalWalletBalance + totalPocketBalance, monthlyCommittedBills: monthlyCommitted,
      expenseByCategory: buildCatList(expCatSum, expCatCount, totalExpense),
      incomeByCategory: buildCatList(incCatSum, incCatCount, totalIncome),
      walletBreakdown: walletItems,
    );
  }

  static int _resolveActiveDays(ReportPeriod period, DateTime now, List<TransactionEntry> txs) {
    switch (period) {
      case ReportPeriod.thisMonth:
        return math.max(1, now.day);
      case ReportPeriod.lastMonth:
        return DateTime(now.year, now.month, 0).day;
      case ReportPeriod.threeMonths:
        return math.max(1, CashflowAnalyticsService.calendarDayDiff(DateTime(now.year, now.month - 2, 1), now) + 1);
      case ReportPeriod.allTime:
        if (txs.isEmpty) return 1;
        final earliest = txs.map((t) => t.transactionDate.toLocal()).reduce((a, b) => a.isBefore(b) ? a : b);
        return math.max(1, CashflowAnalyticsService.calendarDayDiff(earliest, now) + 1);
    }
  }
}
