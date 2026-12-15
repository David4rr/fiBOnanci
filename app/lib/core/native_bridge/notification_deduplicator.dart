import 'package:drift/drift.dart';

import '../../data/database/app_database.dart';

class _MemEntry {
  final DateTime ts;
  final String? counterparty;
  const _MemEntry(this.ts, this.counterparty);
}

/// Prevents duplicate auto-logged transactions across multiple notification
/// channels and concurrent bursts while keeping distinct same-amount merchants.
class NotificationDeduplicator {
  static final Expando<Future<void>> _queues = Expando<Future<void>>();
  static final Map<String, List<_MemEntry>> _recentMemoryKeys = {};
  static const _window = Duration(minutes: 3);
  static final _nonAlphaNumRx = RegExp(r'[^a-z0-9\s]');
  static final _wsRx = RegExp(r'\s+');
  static final _subPrefixRx = RegExp(r'^pembayaran\s+(tagihan|cicilan\s*\([^)]*\))\s*:\s*');
  static final _subDiscountRx = RegExp(r'\s*\(diskon/penyesuaian[^)]*\)\s*$');

  static const Set<String> _stopwords = {
    'transfer', 'masuk', 'keluar', 'pembayaran', 'bayar', 'qris', 'debit',
    'kredit', 'berhasil', 'sukses', 'transaksi', 'saldo', 'dana', 'uang',
    'dari', 'top', 'isi', 'pengisian', 'rekening', 'rek', 'bank', 'merchant',
    'virtual', 'account', 'payment', 'from', 'bca', 'mybca', 'mandiri',
    'livin', 'bri', 'brimo', 'bni', 'wondr', 'jago', 'seabank', 'blu',
    'gopay', 'gojek', 'ovo', 'shopeepay', 'linkaja', 'bsi', 'byond', 'cimb',
    'octo', 'jenius', 'permata', 'danamon', 'neobank', 'superbank', 'krom',
    'allo', 'flip', 'notifikasi', 'otomatis', 'trx', 'terima',
  };

  /// Serializes notification handling per database instance so simultaneous bursts cannot race.
  static Future<T> runSerialized<T>(AppDatabase db, Future<T> Function() action) {
    final prev = _queues[db] ?? Future<void>.value();
    final next = prev.then((_) => action(), onError: (_) => action());
    _queues[db] = next.then((_) {}, onError: (_) {});
    return next;
  }

  static String _key(AppDatabase db, String walletId, String type, double amount) =>
      '${db.hashCode}|$walletId|$type|${amount.toStringAsFixed(0)}';

  /// Evicts in-memory dedup state when a user explicitly rejects/deletes a notification tx.
  static void forgetKey({
    required AppDatabase db,
    required String walletId,
    required String type,
    required double amount,
  }) {
    _recentMemoryKeys.remove(_key(db, walletId, type, amount));
  }

  static void resetMemoryForTest() => _recentMemoryKeys.clear();

  static Future<bool> isDuplicate({
    required AppDatabase db,
    required String walletId,
    required String type,
    required double amount,
    required DateTime effectiveTs,
    String? externalRef,
    String? counterparty,
    String? rawText,
  }) async {
    final memKey = _key(db, walletId, type, amount);
    final entries = _recentMemoryKeys[memKey];
    if (entries != null &&
        entries.any((e) =>
            effectiveTs.difference(e.ts).abs() <= _window &&
            !_areDistinctCounterparties(e.counterparty, counterparty))) {
      return true;
    }

    if (externalRef != null) {
      final byRef = await (db.select(db.transactions)
            ..where((t) => t.externalRef.equals(externalRef) & t.isDeleted.equals(false)))
          .get();
      if (byRef.isNotEmpty) return true;
    }

    final windowStart = effectiveTs.subtract(_window);
    final windowEnd = effectiveTs.add(_window);
    final recent = await (db.select(db.transactions)
          ..where((t) =>
              t.walletId.equals(walletId) &
              t.type.equals(type) &
              t.source.equals('notification_auto') &
              t.isDeleted.equals(false) &
              t.transactionDate.isBiggerOrEqualValue(windowStart) &
              t.transactionDate.isSmallerOrEqualValue(windowEnd)))
        .get();

    if (recent.any((t) =>
        (t.amount - amount).abs() < 0.01 &&
        !_areDistinctCounterparties(t.notes, counterparty))) {
      return true;
    }

    if (type == 'expense' &&
        await _matchesPaidSubscription(
          db: db,
          walletId: walletId,
          amount: amount,
          effectiveTs: effectiveTs,
          counterparty: counterparty,
          rawText: rawText,
        )) {
      return true;
    }

    final bucket = _recentMemoryKeys.putIfAbsent(memKey, () => []);
    bucket.removeWhere((e) => effectiveTs.difference(e.ts).abs() > _window);
    bucket.add(_MemEntry(effectiveTs, counterparty));
    if (_recentMemoryKeys.length > 60) {
      _recentMemoryKeys.remove(_recentMemoryKeys.keys.first);
    }
    return false;
  }

  static bool _areDistinctCounterparties(String? a, String? b) {
    final tokensA = _meaningfulTokens(a);
    final tokensB = _meaningfulTokens(b);
    if (tokensA.isEmpty || tokensB.isEmpty) return false;
    for (final ta in tokensA) {
      for (final tb in tokensB) {
        if (ta == tb) return false;
        if (ta.length >= 4 && tb.length >= 4 && (ta.startsWith(tb) || tb.startsWith(ta))) {
          return false;
        }
      }
    }
    return true;
  }

  static Set<String> _meaningfulTokens(String? input) {
    if (input == null || input.trim().isEmpty) return const {};
    return input
        .toLowerCase()
        .replaceAll(_nonAlphaNumRx, ' ')
        .split(_wsRx)
        .where((w) => w.length >= 3 && !_stopwords.contains(w))
        .toSet();
  }

  static Future<bool> _matchesPaidSubscription({
    required AppDatabase db,
    required String walletId,
    required double amount,
    required DateTime effectiveTs,
    String? counterparty,
    String? rawText,
  }) async {
    final dayStart = effectiveTs.subtract(const Duration(hours: 24));
    final dayEnd = effectiveTs.add(const Duration(hours: 24));
    final subTxs = await (db.select(db.transactions)
          ..where((t) =>
              t.walletId.equals(walletId) &
              t.type.equals('expense') &
              t.source.equals('subscription_recurring') &
              t.isDeleted.equals(false) &
              t.transactionDate.isBiggerOrEqualValue(dayStart) &
              t.transactionDate.isSmallerOrEqualValue(dayEnd)))
        .get();

    final notifText = '${counterparty ?? ''} ${rawText ?? ''}'.toLowerCase();
    for (final t in subTxs) {
      if ((t.amount - amount).abs() >= 0.01) continue;
      if (effectiveTs.difference(t.transactionDate).abs() <= const Duration(minutes: 30)) return true;
      final tokens = _extractTitleTokens(t.notes ?? '');
      if (tokens.isNotEmpty && tokens.any(notifText.contains)) return true;
    }
    return false;
  }

  static List<String> _extractTitleTokens(String notes) {
    final cleaned = notes
        .toLowerCase()
        .replaceAll(_subPrefixRx, '')
        .replaceAll(_subDiscountRx, '')
        .replaceAll(_nonAlphaNumRx, ' ')
        .trim();
    if (cleaned.isEmpty) return const [];
    final parts = cleaned.split(_wsRx).where((w) => w.length >= 3).toList();
    return parts.isNotEmpty ? parts : [cleaned];
  }
}
