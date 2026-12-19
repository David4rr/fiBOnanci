import '../../data/database/app_database.dart';
import 'category_keywords.dart';
import 'smart_category_history.dart';

export 'smart_category_history.dart' show SmartCategoryHistoryLearner;

/// Centralized deterministic Indonesian category matching engine with word-boundary
/// safety and offline history-based learning for custom categories.
class SmartCategoryMatcher {
  static const String _transferCategoryId = '11111111-1111-4111-8111-111111111111';
  static final RegExp _lineSplitRx = RegExp(r'[\r\n]+');
  static final RegExp _wordSplitRx = RegExp(r'[\s&/,\-]+');

  static CategoryEntry? matchCategory({
    required List<CategoryEntry> categories,
    required String type,
    required String text,
    String? title,
    String? counterparty,
    List<TransactionEntry> recentTransactions = const [],
    bool allowFallback = true,
  }) {
    final matching = categories
        .where((c) => c.type == type && !c.isDeleted && c.id != _transferCategoryId)
        .toList();
    if (matching.isEmpty) return null;
    if (matching.length == 1 && allowFallback) return matching.first;

    final lowText = text.toLowerCase();
    final lowTitle = (title ?? '').toLowerCase();
    final lowCounterparty = (counterparty ?? '').toLowerCase();
    final headerLines = lowText.split(_lineSplitRx).map((l) => l.trim()).take(2).join(' ');
    final headerContext = '$lowCounterparty $lowTitle $headerLines';
    final fullContext = '$lowCounterparty $lowTitle $lowText';

    final historyScores = SmartCategoryHistoryLearner.score(
      recentTransactions: recentTransactions,
      categories: matching,
      type: type,
      fullContext: fullContext,
    );

    CategoryEntry? bestCat;
    int bestScore = 0;

    for (final c in matching) {
      final cName = c.name.toLowerCase();
      final cIcon = c.iconName.toLowerCase();
      int score = historyScores[c.id] ?? 0;

      // 1. Direct Category Name Match (word-boundary safe, min word length 3 excl. stopwords)
      if (SmartCategoryHistoryLearner.containsWord(fullContext, cName)) {
        score += 12;
      } else {
        final words = cName
            .split(_wordSplitRx)
            .where((w) => w.length >= 3 && !SmartCategoryHistoryLearner.stopwords.contains(w));
        for (final w in words) {
          if (SmartCategoryHistoryLearner.containsWord(headerContext, w)) {
            score += 8;
          } else if (SmartCategoryHistoryLearner.containsWord(fullContext, w)) {
            score += 5;
          }
        }
      }

      // 2. Category Rule Keywords (+5 header, +2 body)
      for (final entry in CategoryKeywords.categoryRules.entries) {
        final clusterKey = entry.key;
        if (cName.contains(clusterKey) || cIcon == clusterKey) {
          for (final kw in entry.value) {
            if (SmartCategoryHistoryLearner.containsWord(headerContext, kw)) {
              score += 5;
            } else if (SmartCategoryHistoryLearner.containsWord(fullContext, kw)) {
              score += 2;
            }
          }
        }
      }

      // 3. Category Icon Specific Keywords (+6 header, +3 body)
      final iconKws = CategoryKeywords.iconKeywords[cIcon];
      if (iconKws != null) {
        for (final kw in iconKws) {
          if (SmartCategoryHistoryLearner.containsWord(headerContext, kw)) {
            score += 6;
          } else if (SmartCategoryHistoryLearner.containsWord(fullContext, kw)) {
            score += 3;
          }
        }
      }

      if (score > bestScore) {
        bestScore = score;
        bestCat = c;
      }
    }

    if (bestScore > 0) return bestCat;
    return allowFallback ? matching.first : null;
  }
}
