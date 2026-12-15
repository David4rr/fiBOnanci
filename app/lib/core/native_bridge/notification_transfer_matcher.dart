import 'package:drift/drift.dart';

import '../../data/database/app_database.dart';
import '../notification_parser/parsed_notification.dart';

/// Result returned when two opposite-direction auto-logged notifications
/// across different wallets in the same profile are merged into a transfer.
class MergedTransferResult {
  final String transactionId;
  final WalletEntry sourceWallet;
  final WalletEntry destinationWallet;
  final String categoryId;
  final String note;

  const MergedTransferResult({
    required this.transactionId,
    required this.sourceWallet,
    required this.destinationWallet,
    required this.categoryId,
    required this.note,
  });
}

/// Detects matching inter-wallet outflows and inflows arriving within 5 minutes
/// inside the same profile and converts the existing row atomically to a transfer.
class NotificationTransferMatcher {
  static const _transferCategoryId = '11111111-1111-4111-8111-111111111111';
  static const _window = Duration(minutes: 5);
  static const _excludedPrefixes = ['pocket_', 'reimburse_', 'cross_profile_', 'sub_'];

  static Future<MergedTransferResult?> tryMerge({
    required AppDatabase db,
    required WalletEntry targetWallet,
    required ParsedNotificationResult parsed,
    required DateTime effectiveTs,
  }) async {
    if (parsed.type != 'expense' && parsed.type != 'income') return null;
    final oppositeType = parsed.type == 'expense' ? 'income' : 'expense';
    final start = effectiveTs.subtract(_window);
    final end = effectiveTs.add(_window);

    final candidates = await (db.select(db.transactions)
          ..where((t) =>
              t.type.equals(oppositeType) &
              t.source.equals('notification_auto') &
              t.isDeleted.equals(false) &
              t.walletId.isNotValue(targetWallet.id) &
              t.transactionDate.isBiggerOrEqualValue(start) &
              t.transactionDate.isSmallerOrEqualValue(end)))
        .get();

    final matches = candidates.where((t) {
      if ((t.amount - parsed.amount).abs() >= 0.01) return false;
      if (t.profileId != targetWallet.profileId) return false;
      final ref = t.externalRef ?? '';
      return !_excludedPrefixes.any(ref.startsWith);
    }).toList();
    if (matches.isEmpty) return null;

    matches.sort((a, b) => a.transactionDate
        .difference(effectiveTs)
        .abs()
        .compareTo(b.transactionDate.difference(effectiveTs).abs()));
    final existing = matches.first;
    final otherWallet = await (db.select(db.wallets)
          ..where((w) => w.id.equals(existing.walletId) & w.isDeleted.equals(false)))
        .getSingleOrNull();
    if (otherWallet == null || otherWallet.profileId != targetWallet.profileId) {
      return null;
    }

    final sourceWallet = parsed.type == 'expense' ? targetWallet : otherWallet;
    final destWallet = parsed.type == 'income' ? targetWallet : otherWallet;
    final transferCat = await (db.select(db.categories)
          ..where((c) => c.id.equals(_transferCategoryId) & c.isDeleted.equals(false)))
        .getSingleOrNull();
    if (transferCat == null) return null;
    final catId = transferCat.id;
    final note = 'Transfer ${sourceWallet.name} → ${destWallet.name}';

    await db.updateTransactionWithWalletReassignment(
      txId: existing.id,
      newWalletId: sourceWallet.id,
      newAmount: existing.amount,
      newType: 'transfer',
      newCategoryId: catId,
      newDestinationWalletId: destWallet.id,
      newNotes: note,
    );

    return MergedTransferResult(
      transactionId: existing.id,
      sourceWallet: sourceWallet,
      destinationWallet: destWallet,
      categoryId: catId,
      note: note,
    );
  }
}
