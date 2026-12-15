import '../../data/database/app_database.dart';

/// Matches an existing unlinked auto-logged notification transaction to a
/// subscription payment so paying a bill does not create a duplicate expense.
class SubscriptionPaymentMatcher {
  static final RegExp _nonWordRx = RegExp(r'[^\p{L}\p{N}\s]', unicode: true);
  static final RegExp _wsRx = RegExp(r'\s+');

  static TransactionEntry? findMatchingAutoTx({
    required SubscriptionEntry sub,
    required double effectiveCost,
    required List<TransactionEntry> transactions,
    required DateTime now,
    bool requireTitleMatch = true,
  }) {
    if (!effectiveCost.isFinite || effectiveCost <= 0) return null;
    final localNow = now.toLocal();
    final titleTokens = _tokens(sub.title);
    TransactionEntry? best;
    Duration? bestDiff;

    for (final t in transactions) {
      if (t.isDeleted || t.type != 'expense' || t.source != 'notification_auto') continue;
      if (t.walletId != sub.walletId || t.profileId != sub.profileId) continue;
      if (t.externalRef != null && t.externalRef!.startsWith('sub_')) continue;
      if (!t.amount.isFinite || (t.amount - effectiveCost).abs() >= 0.01) continue;

      final diff = now.difference(t.transactionDate).abs();
      final withinRollingWindow = diff <= const Duration(days: 3);
      if (sub.billingCycle == 'weekly') {
        if (!withinRollingWindow) continue;
      } else {
        final localTx = t.transactionDate.toLocal();
        final sameMonth = localTx.year == localNow.year && localTx.month == localNow.month;
        if (!sameMonth && !withinRollingWindow) continue;
      }

      if (requireTitleMatch) {
        if (titleTokens.isEmpty) continue;
        final noteWords = _words(t.notes ?? '');
        if (!titleTokens.any(noteWords.contains)) continue;
      }
      if (bestDiff == null || diff < bestDiff) {
        best = t;
        bestDiff = diff;
      }
    }
    return best;
  }

  static Set<String> _words(String text) {
    final clean = text.toLowerCase().replaceAll(_nonWordRx, ' ').trim();
    if (clean.isEmpty) return const {};
    return clean.split(_wsRx).toSet();
  }

  static List<String> _tokens(String title) {
    final clean = title.toLowerCase().replaceAll(_nonWordRx, ' ').trim();
    if (clean.isEmpty) return const [];
    final parts = clean.split(_wsRx).where((w) => w.length >= 3).toList();
    return parts.isNotEmpty ? parts : [clean];
  }
}
