import 'package:intl/intl.dart';
import '../../data/database/app_database.dart';
import 'pocket_ledger_matcher.dart';

/// Value object representing stock-like historical balance trajectory for Kantong Tabungan.
class PocketStockTrendResult {
  final List<double> values;
  final List<String> labels;
  final double initialBalance;
  final double currentBalance;
  final double delta;
  /// `null` when [initialBalance] is zero and [currentBalance] is positive (avoids synthetic `100.0%`).
  final double? percentChange;
  final bool isUpward;

  const PocketStockTrendResult({
    required this.values,
    required this.labels,
    required this.initialBalance,
    required this.currentBalance,
    required this.delta,
    required this.percentChange,
    required this.isUpward,
  });
}

/// Service computing stock-like trend curves for Kantong Tabungan balances.
class PocketTrendService {
  static const Set<String> validFilters = {'1M', '1B', '1T', 'Semua'};

  static DateFormat _buildFormatter(String pattern) {
    try {
      return DateFormat(pattern, 'id_ID');
    } on Exception {
      return DateFormat(pattern);
    }
  }

  /// Computes historical stock-like balance trajectory for Kantong Tabungan.
  static PocketStockTrendResult computePocketTrendSeries({
    required double currentTotal,
    required List<TransactionEntry> transactions,
    required String filter, // '1M', '1B', '1T', 'Semua'
    DateTime? referenceDate,
  }) {
    if (!validFilters.contains(filter)) {
      throw ArgumentError.value(filter, 'filter', 'Filter tren kantong tidak valid.');
    }
    final now = (referenceDate ?? DateTime.now()).toLocal();
    final safeCurrent = (currentTotal.isFinite && currentTotal > 0) ? currentTotal : 0.0;
    final endOfToday = DateTime(now.year, now.month, now.day, 23, 59, 59, 999);

    final pocketTxs = transactions.where((t) {
      if (!PocketLedgerMatcher.isPocketTransaction(t)) return false;
      if (!t.amount.isFinite || t.amount <= 0) return false;
      return !t.transactionDate.toLocal().isAfter(endOfToday);
    }).toList();

    final sampleDates = <DateTime>[];
    final labels = <String>[];
    final int numPoints;

    switch (filter) {
      case '1M':
        numPoints = 7;
        final fmt = _buildFormatter('E');
        for (int i = numPoints - 1; i >= 0; i--) {
          final d = DateTime(now.year, now.month, now.day - i, 23, 59, 59, 999);
          sampleDates.add(d);
          labels.add(fmt.format(d));
        }
      case '1B':
        numPoints = 30;
        final fmt = _buildFormatter('d MMM');
        for (int i = numPoints - 1; i >= 0; i--) {
          sampleDates.add(DateTime(now.year, now.month, now.day - i, 23, 59, 59, 999));
        }
        for (int i = 0; i < numPoints; i++) {
          labels.add((i == 0 || i == 7 || i == 14 || i == 21 || i == 29) ? fmt.format(sampleDates[i]) : '');
        }
      case '1T':
        numPoints = 12;
        final fmt = _buildFormatter('MMM');
        for (int i = numPoints - 1; i >= 0; i--) {
          final d = i == 0 ? endOfToday : DateTime(now.year, now.month - i + 1, 0, 23, 59, 59, 999);
          sampleDates.add(d);
          labels.add(fmt.format(d));
        }
      default: // 'Semua' (validated above)
        numPoints = 14;
        var earliest = DateTime(now.year, now.month, now.day - 90);
        if (pocketTxs.isNotEmpty) {
          final firstTx = pocketTxs.map((t) => t.transactionDate.toLocal()).reduce((a, b) => a.isBefore(b) ? a : b);
          if (firstTx.isBefore(earliest)) earliest = DateTime(firstTx.year, firstTx.month, firstTx.day);
        }
        final startMs = earliest.millisecondsSinceEpoch;
        final totalSpan = endOfToday.millisecondsSinceEpoch - startMs;
        final fmt = _buildFormatter('d/M/yy');
        for (int i = 0; i < numPoints; i++) {
          final d = i == numPoints - 1
              ? endOfToday
              : DateTime.fromMillisecondsSinceEpoch((startMs + (totalSpan * (i / (numPoints - 1)))).round());
          sampleDates.add(d);
          labels.add((i == 0 || i == numPoints ~/ 2 || i == numPoints - 1) ? fmt.format(d) : '');
        }
    }

    final values = List<double>.filled(numPoints, safeCurrent);
    if (pocketTxs.isNotEmpty) {
      for (int i = numPoints - 2; i >= 0; i--) {
        final after = sampleDates[i];
        final next = sampleDates[i + 1];
        double netDelta = 0.0;
        for (final tx in pocketTxs) {
          final txDate = tx.transactionDate.toLocal();
          if (txDate.isAfter(after) && !txDate.isAfter(next)) {
            netDelta += PocketLedgerMatcher.isDeposit(tx) ? tx.amount : -tx.amount;
          }
        }
        values[i] = (values[i + 1] - netDelta).clamp(0.0, double.infinity);
      }
    }

    final initial = values.first;
    final current = values.last;
    final delta = current - initial;
    final double? percentChange = initial > 0 ? (delta / initial) * 100 : (current > 0 ? null : 0.0);

    return PocketStockTrendResult(
      values: values,
      labels: labels,
      initialBalance: initial,
      currentBalance: current,
      delta: delta,
      percentChange: percentChange,
      isUpward: delta >= 0,
    );
  }
}
