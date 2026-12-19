import '../../data/database/app_database.dart';

export 'split_bill_checkout.dart';

/// Input value object describing one friend's share of a split expense.
class SplitShareDraft {
  final String debtorName;
  final double amount;
  final bool isPaidDirect;

  const SplitShareDraft({
    required this.debtorName,
    required this.amount,
    this.isPaidDirect = false,
  });

  SplitShareDraft copyWith({String? debtorName, double? amount, bool? isPaidDirect}) => SplitShareDraft(
        debtorName: debtorName ?? this.debtorName,
        amount: amount ?? this.amount,
        isPaidDirect: isPaidDirect ?? this.isPaidDirect,
      );
}

/// Pure Dart calculations, validation, and reminder helpers for Split Bill & Receivables.
class SplitBillService {
  static const String reimbursementSource = 'reimbursement';
  static const String reimbursementRefPrefix = 'reimburse_';
  static const String barterSource = 'barter_settlement';
  static const String barterRefPrefix = 'barter_';
  static const String defaultReimbursementCategoryId = '11111111-1111-4111-8111-111111111101';
  static const double maxSplitAmount = 1e13;
  static const int maxDebtorNameRunes = 64;

  /// Returns true when a transaction represents a split-bill payback that must
  /// never be counted as earned income or salary in analytics.
  static bool isReimbursementTransaction(TransactionEntry tx) {
    if (tx.source == reimbursementSource) return true;
    final ref = tx.externalRef;
    return ref != null && ref.startsWith(reimbursementRefPrefix);
  }

  /// Returns true when a transaction settled a receivable by barter/offset
  /// (e.g. friend paid for your meal instead of transferring cash back).
  static bool isBarterSettlementTransaction(TransactionEntry tx) {
    if (tx.source == barterSource) return true;
    final ref = tx.externalRef;
    return ref != null && ref.startsWith(barterRefPrefix);
  }

  /// Splits [totalAmount] across [debtorCount] friends using integer floor units.
  /// When [includeSelf] is true, the payer absorbs any rounding remainder so friend
  /// shares never exceed the bill. When false (100% talangan), remainder is added
  /// deterministically (+1) to the first debtors so shares sum exactly to total.
  static List<double> splitEqually({
    required double totalAmount,
    required int debtorCount,
    bool includeSelf = true,
  }) {
    if (!totalAmount.isFinite || totalAmount <= 0 || totalAmount > maxSplitAmount || debtorCount <= 0) {
      return const [];
    }
    final totalUnits = totalAmount.floor();
    if (totalUnits <= 0) return List<double>.filled(debtorCount, 0.0);
    final divisor = includeSelf ? debtorCount + 1 : debtorCount;
    final base = totalUnits ~/ divisor;
    final remainder = includeSelf ? 0 : (totalUnits - base * debtorCount);
    return List<double>.generate(
      debtorCount,
      (i) => (base + (i < remainder ? 1 : 0)).toDouble(),
    );
  }

  /// Validates split shares against [totalAmount]. Throws [ArgumentError] on
  /// empty names, non-positive/non-finite numbers, or overflow past [totalAmount].
  static List<SplitShareDraft> validateShares({
    required double totalAmount,
    required List<SplitShareDraft> shares,
  }) {
    if (!totalAmount.isFinite || totalAmount <= 0 || totalAmount > maxSplitAmount) {
      throw ArgumentError('Total transaksi split bill tidak valid.');
    }
    if (shares.isEmpty) {
      throw ArgumentError('Minimal satu teman patungan harus ditambahkan.');
    }
    final sanitized = <SplitShareDraft>[];
    var sumMinor = 0;
    for (final s in shares) {
      final name = s.debtorName.trim();
      if (name.isEmpty) {
        throw ArgumentError('Nama teman patungan tidak boleh kosong.');
      }
      if (name.runes.length > maxDebtorNameRunes) {
        throw ArgumentError('Nama teman patungan maksimal $maxDebtorNameRunes karakter.');
      }
      if (!s.amount.isFinite || s.amount <= 0 || s.amount > maxSplitAmount) {
        throw ArgumentError('Nominal patungan untuk $name tidak valid.');
      }
      sanitized.add(SplitShareDraft(debtorName: name, amount: s.amount));
      sumMinor += (s.amount * 100).round();
    }
    if (sumMinor > (totalAmount * 100).round()) {
      throw ArgumentError('Total patungan melebihi nominal transaksi.');
    }
    return sanitized;
  }

  /// Sums all non-deleted receivables (both pending and settled) per parent txId
  /// so the payer's true personal expense stays accurate before and after payback.
  static Map<String, double> totalsByTransaction(List<ReceivableEntry> receivables) {
    if (receivables.isEmpty) return const {};
    final map = <String, double>{};
    for (final r in receivables) {
      if (r.isDeleted || !r.amount.isFinite || r.amount <= 0) continue;
      map[r.transactionId] = (map[r.transactionId] ?? 0.0) + r.amount;
    }
    return map;
  }

  /// Returns the payer's true personal share for an expense transaction.
  static double effectiveExpenseAmount(
    TransactionEntry tx,
    Map<String, double> receivableTotalsByTx,
  ) {
    if (tx.isDeleted || tx.type != 'expense' || !tx.amount.isFinite || tx.amount <= 0) {
      return 0.0;
    }
    final splitOut = receivableTotalsByTx[tx.id] ?? 0.0;
    if (splitOut <= 0 || !splitOut.isFinite) return tx.amount;
    return (tx.amount - splitOut).clamp(0.0, tx.amount);
  }

  /// Sums total unsettled, non-deleted receivables (Piutang Belum Lunas).
  static double totalPendingReceivables(List<ReceivableEntry> receivables) {
    double sum = 0.0;
    for (final r in receivables) {
      if (!r.isDeleted && !r.isSettled && r.amount.isFinite && r.amount > 0) {
        sum += r.amount;
      }
    }
    return sum;
  }

  /// Builds a concise, polite reminder message ready to copy or share on WhatsApp.
  static String buildWhatsAppReminder({
    required String debtorName,
    required String formattedAmount,
    String? description,
    String localeCode = 'id',
  }) {
    final name = debtorName.trim();
    final desc = (description ?? '').trim();
    final descPart = desc.isNotEmpty ? ' $desc' : '';
    if (localeCode.startsWith('en')) {
      return 'Hi $name, reminder for our split bill$descPart of $formattedAmount 🙏';
    }
    return 'Halo $name, reminder patungan$descPart sebesar $formattedAmount ya 🙏';
  }

  /// Constructs a `wa.me` deep-link URI encoding [message].
  static Uri buildWhatsAppUri(String message) =>
      Uri.parse('https://wa.me/?text=${Uri.encodeComponent(message)}');
}
