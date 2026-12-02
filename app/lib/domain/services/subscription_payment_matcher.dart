import '../../data/database/app_database.dart';

/// Matches an existing unlinked auto-logged notification transaction to a
/// subscription payment so paying a bill does not create a duplicate expense.
class SubscriptionPaymentMatcher {
  static TransactionEntry? findMatchingAutoTx({
    required SubscriptionEntry sub,
    required double effectiveCost,
    required List<TransactionEntry> transactions,
    required DateTime now,
    bool requireTitleMatch = true,
  }) {
    final localNow = now.toLocal();
    final titleTokens = _tokens(sub.title);

    for (final t in transactions) {
      if (t.isDeleted || t.type != 'expense' || t.source != 'notification_auto') continue;
      if (t.walletId != sub.walletId) continue;
      if (t.externalRef != null && t.externalRef!.startsWith('sub_')) continue;
      if ((t.amount - effectiveCost).abs() >= 0.01) continue;

      final localTx = t.transactionDate.toLocal();
      if (localTx.year != localNow.year || localTx.month != localNow.month) continue;

      if (!requireTitleMatch) return t;
      final noteLow = (t.notes ?? '').toLowerCase();
      if (titleTokens.any(noteLow.contains)) return t;
    }
    return null;
  }

  static List<String> _tokens(String title) {
    final clean = title.toLowerCase().replaceAll(RegExp(r'[^a-z0-9\s]'), ' ').trim();
    if (clean.isEmpty) return const [];
    final parts = clean.split(RegExp(r'\s+')).where((w) => w.length >= 3).toList();
    return parts.isNotEmpty ? parts : [clean];
  }
}
