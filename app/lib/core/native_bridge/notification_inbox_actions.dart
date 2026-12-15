import 'dart:developer' as dev;
import 'package:drift/drift.dart' as drift;
import 'package:uuid/uuid.dart';

import '../../data/database/app_database.dart';
import '../notification_parser/notification_text_sanitizer.dart';
import 'notification_deduplicator.dart';

/// Database persistence handlers for confirming/rejecting inbox notification cards.
class NotificationInboxActions {
  NotificationInboxActions._();

  static const _logName = 'fibonanci.notification.inbox';

  static Future<bool> confirm(Map<String, dynamic> item, AppDatabase db) async {
    if (item['isDraft'] == true) return _commitDraft(item, db);
    final txId = item['transactionId'] as String?;
    if (txId != null && txId.isNotEmpty) {
      final tx = await (db.select(db.transactions)..where((t) => t.id.equals(txId))).getSingleOrNull();
      if (tx != null && tx.isDeleted) await db.restoreTransactionWithBalanceMutation(txId);
    }
    return true;
  }

  static Future<bool> _commitDraft(Map<String, dynamic> item, AppDatabase db) async {
    final walletId = item['walletId'] as String?;
    final rawAmt = item['amount'];
    final amount = rawAmt is num ? rawAmt.toDouble() : 0.0;
    final type = item['type'] as String?;
    final rawCatId = item['categoryId'] as String?;
    if (walletId == null || walletId.isEmpty) return false;
    if (!amount.isFinite || amount <= 0 || amount > NotificationTextSanitizer.maxValidAmount) return false;
    if (type == null || (type != 'income' && type != 'expense')) return false;
    if (rawCatId == null || rawCatId.trim().isEmpty) {
      dev.log('Rejected draft confirmation: missing categoryId', name: _logName);
      return false;
    }

    final wallet = await (db.select(db.wallets)..where((w) => w.id.equals(walletId) & w.isDeleted.equals(false))).getSingleOrNull();
    if (wallet == null) return false;
    final resolvedCat = await (db.select(db.categories)
          ..where((c) => c.id.equals(rawCatId.trim()) & c.type.equals(type) & c.isDeleted.equals(false)))
        .getSingleOrNull();
    if (resolvedCat == null) {
      dev.log('Rejected draft confirmation: invalid or inactive categoryId', name: _logName);
      return false;
    }

    final now = DateTime.now().toUtc();
    final rawTs = item['timestamp'];
    final txDate = (rawTs is num && rawTs.isFinite && rawTs > 0)
        ? DateTime.fromMillisecondsSinceEpoch(rawTs.toInt()).toUtc()
        : now;
    await db.logTransactionWithBalanceMutation(
      tx: TransactionsCompanion(
        id: drift.Value(const Uuid().v4()),
        walletId: drift.Value(walletId),
        categoryId: drift.Value(resolvedCat.id),
        amount: drift.Value(amount),
        type: drift.Value(type),
        notes: drift.Value(NotificationTextSanitizer.stripControlChars((item['counterparty'] as String?) ?? '')),
        source: const drift.Value('notification_auto'),
        externalRef: drift.Value(item['externalRef'] as String?),
        transactionDate: drift.Value(txDate),
        createdAt: drift.Value(now),
        updatedAt: drift.Value(now),
      ),
    );
    return true;
  }

  static Future<void> reject(Map<String, dynamic> item, AppDatabase db) async {
    if (item['isDraft'] == true) return;
    final txId = item['transactionId'] as String?;
    if (txId == null || txId.isEmpty) return;
    try {
      final priorBal = item['balanceBeforeSnapshot'];
      final rejectedTx = await db.transaction(() async {
        final tx = await (db.select(db.transactions)..where((t) => t.id.equals(txId))).getSingleOrNull();
        await db.deleteTransactionWithBalanceReversal(txId);
        if (tx == null) return null;
        if (priorBal is num && priorBal.isFinite && priorBal >= 0) {
          final newer = await (db.select(db.transactions)
                ..where((t) =>
                    t.walletId.equals(tx.walletId) &
                    t.isDeleted.equals(false) &
                    t.transactionDate.isBiggerThanValue(tx.transactionDate)))
              .get();
          if (newer.isEmpty) await db.updateWalletBalance(tx.walletId, priorBal.toDouble());
        }
        return tx;
      });
      if (rejectedTx != null) {
        NotificationDeduplicator.forgetKey(
          db: db,
          walletId: rejectedTx.walletId,
          type: rejectedTx.type,
          amount: rejectedTx.amount,
        );
      }
    } on Object catch (e, st) {
      dev.log('rejectNotification failed (${e.runtimeType})', name: _logName, error: e, stackTrace: st);
    }
  }
}
