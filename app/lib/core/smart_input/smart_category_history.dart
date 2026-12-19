import '../../data/database/app_database.dart';
import '../../domain/services/pocket_ledger_matcher.dart';
import '../../domain/services/split_bill_service.dart';

/// Pure, zero-AI offline category scorer that learns from the user's own past
/// transactions so custom categories improve automatically after first use.
class SmartCategoryHistoryLearner {
  SmartCategoryHistoryLearner._();

  static final RegExp _splitRx = RegExp(r'[^\p{L}\p{N}]+', unicode: true);
  static final RegExp _digitsRx = RegExp(r'^\d+$');
  static final Map<String, RegExp> _wordRxCache = {};

  static const Set<String> stopwords = {
    'yang', 'dan', 'dari', 'untuk', 'buat', 'dengan', 'atau', 'tapi', 'juga', 'aja', 'saja',
    'pakai', 'pake', 'lewat', 'via', 'the', 'and', 'for', 'with', 'non', 'dll', 'nya',
    'beli', 'bayar', 'pembayaran', 'transaksi', 'transfer', 'trf', 'qris', 'debit', 'kredit',
    'masuk', 'keluar', 'saldo', 'uang', 'pelunasan', 'impas', 'bank', 'rekening', 'akun',
    'pengeluaran', 'pemasukan', 'terima', 'dapat', 'dapet', 'menerima', 'mendapat', 'catatan',
    'bca', 'bni', 'bri', 'mandiri', 'seabank', 'jago', 'ovo', 'gopay', 'dana', 'shopeepay',
    'linkaja', 'blu', 'bsi', 'cimb', 'tunai', 'cash', 'ribu', 'juta', 'rupiah', 'perak', 'idr',
  };

  /// Matches [term] on alphanumeric word boundaries (prevents "rs" matching "kursus").
  static bool containsWord(String haystack, String term) {
    final clean = term.trim().toLowerCase();
    if (clean.isEmpty || clean.length > 128) return false;
    var rx = _wordRxCache[clean];
    if (rx == null) {
      if (_wordRxCache.length >= 512) _wordRxCache.clear();
      rx = RegExp('(?<![\\p{L}\\p{N}])${RegExp.escape(clean)}(?![\\p{L}\\p{N}])', unicode: true);
      _wordRxCache[clean] = rx;
    }
    return rx.hasMatch(haystack);
  }

  /// Extracts meaningful lowercase tokens (`length >= 3`, non-numeric, non-stopword).
  static Set<String> extractTokens(String raw) {
    final out = <String>{};
    for (final part in raw.toLowerCase().split(_splitRx)) {
      if (part.length < 3 || part.length > 64 || _digitsRx.hasMatch(part) || stopwords.contains(part)) continue;
      out.add(part);
    }
    return out;
  }

  /// Scores active [categories] using matching past transaction notes.
  /// Exact note phrase matches weigh `+24` (up to `+36` with repeats) so an explicit
  /// user correction beats stacked keyword clusters on the very next entry.
  static Map<String, int> score({
    required List<TransactionEntry> recentTransactions,
    required List<CategoryEntry> categories,
    required String type,
    required String fullContext,
  }) {
    if (recentTransactions.isEmpty || fullContext.trim().isEmpty) return const {};
    final activeIds = {for (final c in categories) if (!c.isDeleted && c.type == type) c.id};
    if (activeIds.isEmpty) return const {};
    final inputTokens = extractTokens(fullContext);
    if (inputTokens.isEmpty) return const {};

    final exactCounts = <String, int>{};
    final tokenHits = <String, Map<String, int>>{};
    for (final tx in recentTransactions) {
      if (tx.isDeleted || tx.type != type || !activeIds.contains(tx.categoryId)) continue;
      if (PocketLedgerMatcher.isPocketRef(tx.externalRef) ||
          SplitBillService.isReimbursementTransaction(tx) ||
          SplitBillService.isBarterSettlementTransaction(tx)) {
        continue;
      }
      final note = (tx.notes ?? '').trim().toLowerCase();
      if (note.isEmpty) continue;
      final noteTokens = extractTokens(note);
      if (noteTokens.isEmpty) continue;

      if (note.length >= 4 && containsWord(fullContext, note)) {
        exactCounts[tx.categoryId] = (exactCounts[tx.categoryId] ?? 0) + 1;
      }
      for (final tok in noteTokens) {
        if (!inputTokens.contains(tok)) continue;
        final perCat = tokenHits.putIfAbsent(tx.categoryId, () => <String, int>{});
        perCat[tok] = (perCat[tok] ?? 0) + 1;
      }
    }

    final scores = <String, int>{};
    for (final entry in exactCounts.entries) {
      final extra = (entry.value - 1).clamp(0, 3) * 4;
      scores[entry.key] = (scores[entry.key] ?? 0) + 24 + extra;
    }
    for (final entry in tokenHits.entries) {
      var tokScore = 0;
      for (final count in entry.value.values) {
        tokScore += 4 + (count - 1).clamp(0, 3);
      }
      scores[entry.key] = (scores[entry.key] ?? 0) + tokScore.clamp(0, 18);
    }
    return scores;
  }
}
