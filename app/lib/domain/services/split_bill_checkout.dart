import '../../data/database/app_database.dart';
import 'split_bill_service.dart';

/// Machine-readable validation error codes for split-bill checkout math.
enum SplitCheckoutError {
  invalidBillTotal,
  emptyShares,
  emptyDebtorName,
  debtorNameTooLong,
  invalidShareAmount,
  sharesExceedBillTotal,
  invalidWalletDebit,
  walletDebitZero,
  walletDebitBelowOwed,
}

/// Pure result describing wallet impact, true expense, receivables, and variance.
class SplitCheckoutSummary {
  final double billTotal, directPaidTotal, owedTotal, expectedWalletDebit;
  final double actualWalletDebit, debitVariance, myShare, shortfall;
  final List<SplitShareDraft> directPaidShares, owedShares;
  final String? errorDebtorName;
  final SplitCheckoutError? error;

  const SplitCheckoutSummary({
    required this.billTotal, required this.directPaidTotal, required this.directPaidShares,
    required this.owedShares, required this.owedTotal, required this.expectedWalletDebit,
    required this.actualWalletDebit, required this.debitVariance, required this.myShare,
    this.shortfall = 0.0, this.errorDebtorName, this.error,
  });

  bool get isValid => error == null;
  bool get hasDirectPaid => directPaidShares.isNotEmpty;
  bool get hasVariance => debitVariance.abs() >= 0.01;
}

/// Resolved destination metadata for a settled receivable (never guesses missing data).
class SettledDestinationInfo {
  final bool isBarter, isWalletDeleted, isTxMissing;
  final String? walletName;

  const SettledDestinationInfo({
    this.isBarter = false, this.walletName, this.isWalletDeleted = false, this.isTxMissing = false,
  });
}

/// Pure checkout evaluator, note formatter, and settlement resolver for Split Bill.
class SplitCheckoutCalculator {
  static int _toMinor(double amount) => (amount * 100).round();

  static SplitCheckoutSummary _err(
    double billTotal, SplitCheckoutError error, {
    double directTotal = 0.0, List<SplitShareDraft> direct = const [], List<SplitShareDraft> owed = const [],
    double owedTotal = 0.0, double expectedDebit = 0.0, double actualDebit = 0.0,
    double variance = 0.0, double myShare = 0.0, double shortfall = 0.0, String? debtorName,
  }) =>
      SplitCheckoutSummary(
        billTotal: billTotal, directPaidTotal: directTotal, directPaidShares: direct,
        owedShares: owed, owedTotal: owedTotal, expectedWalletDebit: expectedDebit,
        actualWalletDebit: actualDebit, debitVariance: variance, myShare: myShare,
        shortfall: shortfall, errorDebtorName: debtorName, error: error,
      );

  /// Evaluates a split-bill checkout where some friends may have paid directly
  /// (`isPaidDirect: true`) and the payer may pay slightly less or more than
  /// `billTotal - directPaidTotal` via [actualWalletDebitOverride].
  static SplitCheckoutSummary evaluate({
    required double billTotal,
    required List<SplitShareDraft> shares,
    double? actualWalletDebitOverride,
  }) {
    if (!billTotal.isFinite || billTotal <= 0 || billTotal > SplitBillService.maxSplitAmount) {
      return _err(billTotal, SplitCheckoutError.invalidBillTotal);
    }
    if (shares.isEmpty) return _err(billTotal, SplitCheckoutError.emptyShares);

    final direct = <SplitShareDraft>[];
    final owed = <SplitShareDraft>[];
    var directMinor = 0;
    var owedMinor = 0;
    for (final s in shares) {
      final name = s.debtorName.trim();
      if (name.isEmpty) return _err(billTotal, SplitCheckoutError.emptyDebtorName);
      if (name.runes.length > SplitBillService.maxDebtorNameRunes) {
        return _err(billTotal, SplitCheckoutError.debtorNameTooLong, debtorName: name);
      }
      if (!s.amount.isFinite || s.amount <= 0 || s.amount > SplitBillService.maxSplitAmount) {
        return _err(billTotal, SplitCheckoutError.invalidShareAmount, debtorName: name);
      }
      final clean = SplitShareDraft(debtorName: name, amount: s.amount, isPaidDirect: s.isPaidDirect);
      final amtMinor = _toMinor(clean.amount);
      if (clean.isPaidDirect) {
        direct.add(clean);
        directMinor += amtMinor;
      } else {
        owed.add(clean);
        owedMinor += amtMinor;
      }
    }

    final billMinor = _toMinor(billTotal);
    final directTotal = directMinor / 100.0;
    final owedTotal = owedMinor / 100.0;
    final expectedMinor = billMinor - directMinor;
    final expectedDebit = expectedMinor / 100.0;
    if (directMinor + owedMinor > billMinor) {
      return _err(
        billTotal, SplitCheckoutError.sharesExceedBillTotal,
        directTotal: directTotal, direct: direct, owed: owed, owedTotal: owedTotal,
        expectedDebit: expectedDebit, actualDebit: actualWalletDebitOverride ?? expectedDebit,
        myShare: expectedDebit - owedTotal, shortfall: ((directMinor + owedMinor) - billMinor) / 100.0,
      );
    }

    final rawActual = actualWalletDebitOverride ?? expectedDebit;
    if (!rawActual.isFinite || rawActual < 0 || rawActual > SplitBillService.maxSplitAmount) {
      return _err(billTotal, SplitCheckoutError.invalidWalletDebit,
          directTotal: directTotal, direct: direct, owed: owed, owedTotal: owedTotal,
          expectedDebit: expectedDebit, actualDebit: rawActual);
    }
    final actualMinor = _toMinor(rawActual);
    if (actualMinor == 0) {
      return _err(billTotal, SplitCheckoutError.walletDebitZero,
          directTotal: directTotal, direct: direct, owed: owed, owedTotal: owedTotal,
          expectedDebit: expectedDebit, variance: -expectedDebit);
    }

    final actualDebit = actualMinor / 100.0;
    final variance = (actualMinor - expectedMinor) / 100.0;
    final myShare = (actualMinor - owedMinor) / 100.0;
    if (actualMinor < owedMinor) {
      return _err(billTotal, SplitCheckoutError.walletDebitBelowOwed,
          directTotal: directTotal, direct: direct, owed: owed, owedTotal: owedTotal,
          expectedDebit: expectedDebit, actualDebit: actualDebit, variance: variance,
          myShare: myShare, shortfall: (owedMinor - actualMinor) / 100.0);
    }
    return SplitCheckoutSummary(
      billTotal: billTotal, directPaidTotal: directTotal, directPaidShares: direct, owedShares: owed,
      owedTotal: owedTotal, expectedWalletDebit: expectedDebit, actualWalletDebit: actualDebit,
      debitVariance: variance, myShare: myShare,
    );
  }

  /// Appends concise receipt/direct-paid/variance metadata to the parent tx note.
  static String? appendCheckoutNote({
    String? userNote, required SplitCheckoutSummary summary,
    required String Function(double) formatAmount, required bool isEn,
  }) {
    final base = (userNote ?? '').trim();
    if (!summary.hasDirectPaid && !summary.hasVariance) return base.isNotEmpty ? base : null;
    final parts = <String>['${isEn ? 'Bill' : 'Tagihan'} ${formatAmount(summary.billTotal)}'];
    if (summary.hasDirectPaid) {
      final list = summary.directPaidShares.map((s) => '${s.debtorName} ${formatAmount(s.amount)}').join(', ');
      parts.add('${isEn ? 'Direct' : 'Langsung'}: $list');
    }
    if (summary.hasVariance) {
      parts.add('${isEn ? 'Diff' : 'Selisih'} ${summary.debitVariance > 0 ? '+' : '-'}${formatAmount(summary.debitVariance.abs())}');
    }
    final suffix = '(${parts.join(' · ')})';
    return base.isNotEmpty ? '$base $suffix' : suffix;
  }

  /// Resolves which wallet received a settled reimbursement (or whether it was barter/offset).
  static SettledDestinationInfo resolveSettlement({
    required ReceivableEntry receivable,
    required Map<String, TransactionEntry> txById,
    required Map<String, WalletEntry> walletById,
  }) {
    final sTxId = receivable.settlementTransactionId;
    final sTx = (sTxId == null || sTxId.isEmpty) ? null : txById[sTxId];
    if (sTx == null) return const SettledDestinationInfo(isTxMissing: true);
    if (SplitBillService.isBarterSettlementTransaction(sTx)) return const SettledDestinationInfo(isBarter: true);
    final wallet = walletById[sTx.walletId];
    if (wallet == null || wallet.isDeleted) return const SettledDestinationInfo(isWalletDeleted: true);
    return SettledDestinationInfo(walletName: wallet.name);
  }
}
