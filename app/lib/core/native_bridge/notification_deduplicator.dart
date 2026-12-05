import 'package:drift/drift.dart';

import '../../data/database/app_database.dart';

/// Prevents duplicate auto-logged transactions across multiple notification
/// channels and concurrent bursts (e.g. Gojek + GoPay, or bank push + Gmail).
class NotificationDeduplicator {
  static final Expando<Future<void>> _queues = Expando<Future<void>>();
  static final Map<String, DateTime> _recentMemoryKeys = {};

  /// Serializes notification handling per database instance so simultaneous bursts cannot race.
  static Future<T> runSerialized<T>(AppDatabase db, Future<T> Function() action) {
    final prev = _queues[db] ?? Future<void>.value();
    final next = prev.then((_) => action(), onError: (_) => action());
    _queues[db] = next.then((_) {}, onError: (_) {});
    return next;
  }

  static Future<bool> isDuplicate({
    required AppDatabase db,
    required String walletId,
    required String type,
    required double amount,
    required DateTime effectiveTs,
    String? externalRef,
  }) async {
    final memKey = '${db.hashCode}|$walletId|$type|${amount.toStringAsFixed(0)}';
    final lastMem = _recentMemoryKeys[memKey];
    if (lastMem != null && effectiveTs.difference(lastMem).abs() <= const Duration(minutes: 3)) {
      return true;
    }

    if (externalRef != null) {
      final byRef = await (db.select(db.transactions)
            ..where((t) => t.externalRef.equals(externalRef) & t.isDeleted.equals(false)))
          .get();
      if (byRef.isNotEmpty) return true;
    }

    final windowStart = effectiveTs.subtract(const Duration(minutes: 3));
    final windowEnd = effectiveTs.add(const Duration(minutes: 3));
    final recent = await (db.select(db.transactions)
          ..where((t) =>
              t.walletId.equals(walletId) &
              t.type.equals(type) &
              t.source.equals('notification_auto') &
              t.isDeleted.equals(false) &
              t.transactionDate.isBiggerOrEqualValue(windowStart) &
              t.transactionDate.isSmallerOrEqualValue(windowEnd)))
        .get();

    if (recent.any((t) => (t.amount - amount).abs() < 0.01)) return true;

    _recentMemoryKeys[memKey] = effectiveTs;
    if (_recentMemoryKeys.length > 50) {
      _recentMemoryKeys.remove(_recentMemoryKeys.keys.first);
    }
    return false;
  }
}
