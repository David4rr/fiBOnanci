import '../../data/database/app_database.dart';
import 'indonesian_amount_parser.dart';
import 'smart_category_matcher.dart';
import 'smart_input_rules.dart';
import 'smart_note_extractor.dart';
import 'smart_transaction_draft.dart';
import 'smart_wallet_matcher.dart';

export 'indonesian_amount_parser.dart';
export 'smart_category_matcher.dart';
export 'smart_input_rules.dart';
export 'smart_note_extractor.dart';
export 'smart_transaction_draft.dart';
export 'smart_wallet_matcher.dart';

class _WalletMatchResult {
  final String? sourceWalletId;
  final String? destinationWalletId;
  final List<String> matchedTokens;
  final bool isExplicit;

  const _WalletMatchResult({
    this.sourceWalletId,
    this.destinationWalletId,
    this.matchedTokens = const [],
    this.isExplicit = false,
  });
}

/// Deterministic on-device NLP & OCR parser (Tier 1) converting Voice transcripts
/// or Receipt/Proof OCR text into a pre-filled [SmartTransactionDraft].
class SmartTransactionParser {
  static SmartTransactionDraft parse({
    required String rawText,
    required SmartInputSource source,
    required List<WalletEntry> wallets,
    required List<CategoryEntry> categories,
    String? preferredWalletId,
  }) {
    final cleaned = rawText.trim();
    if (cleaned.isEmpty) {
      return SmartTransactionDraft(rawText: rawText, source: source, confidence: 0.0);
    }

    final (parsingText, _) = source == SmartInputSource.voice
        ? SmartNoteExtractor.splitExplicitNote(cleaned)
        : (cleaned, null);

    final amount = source == SmartInputSource.voice
        ? (IndonesianAmountParser.parseVoiceOrInlineAmount(parsingText) ??
            IndonesianAmountParser.parseVoiceOrInlineAmount(cleaned))
        : IndonesianAmountParser.parseReceiptAmount(cleaned);
    final type = SmartInputRules.detectTransactionType(parsingText);
    final walletMatch = _matchWallets(parsingText, type, wallets, preferredWalletId);
    final categoryId = type == 'transfer'
        ? '11111111-1111-4111-8111-111111111111'
        : SmartCategoryMatcher.matchCategory(categories: categories, type: type, text: cleaned)?.id;
    final matchedWallet = wallets.where((w) => w.id == walletMatch.sourceWalletId).firstOrNull;
    final matchedDest = wallets.where((w) => w.id == walletMatch.destinationWalletId).firstOrNull;
    final notes = SmartNoteExtractor.extractCleanNotes(
      text: cleaned,
      source: source,
      matchedWalletName: matchedWallet?.name,
      matchedDestinationWalletName: matchedDest?.name,
      matchedWalletTokens: walletMatch.matchedTokens,
    );

    final confidence = _calculateConfidence(
      amount: amount,
      isWalletExplicit: walletMatch.isExplicit || wallets.length <= 1,
      notes: notes,
      type: type,
    );

    return SmartTransactionDraft(
      amount: amount,
      type: type,
      walletId: walletMatch.sourceWalletId,
      destinationWalletId: walletMatch.destinationWalletId,
      categoryId: categoryId,
      notes: notes,
      rawText: cleaned,
      source: source,
      confidence: confidence,
    );
  }

  static double _calculateConfidence({
    required double? amount,
    required bool isWalletExplicit,
    required String? notes,
    required String type,
  }) {
    double score = 0.0;
    if (amount != null && amount > 0) score += 0.45;
    score += isWalletExplicit ? 0.35 : 0.15;
    if (type == 'transfer' || (notes != null && notes.trim().isNotEmpty)) {
      score += 0.20;
    } else if (isWalletExplicit && amount != null && amount > 0) {
      score += 0.20;
    }
    return score.clamp(0.0, 1.0);
  }

  static _WalletMatchResult _matchWallets(
    String text,
    String type,
    List<WalletEntry> wallets,
    String? preferredWalletId,
  ) {
    if (wallets.isEmpty) return const _WalletMatchResult();
    final low = text.toLowerCase();

    if (type == 'transfer') {
      final hints = SmartInputRules.matchTransferWallets(low);
      if (hints.$1 != null && hints.$2 != null) {
        final fromMatch = SmartWalletMatcher.findBestWallet(hints.$1!, wallets);
        final toMatch = SmartWalletMatcher.findBestWallet(
          hints.$2!,
          wallets,
          excludeId: fromMatch.wallet?.id,
        );
        final srcId = fromMatch.wallet?.id ??
            ((preferredWalletId != null && wallets.any((w) => w.id == preferredWalletId))
                ? preferredWalletId
                : (wallets.length == 1 ? wallets.first.id : null));
        final dstId = toMatch.wallet?.id ??
            (srcId != null && wallets.length == 2
                ? wallets.where((w) => w.id != srcId).map((w) => w.id).firstOrNull
                : null);
        return _WalletMatchResult(
          sourceWalletId: srcId,
          destinationWalletId: dstId,
          matchedTokens: [...fromMatch.matchedTokens, ...toMatch.matchedTokens],
          isExplicit: fromMatch.isExplicit && toMatch.isExplicit,
        );
      }
    }

    final matched = SmartWalletMatcher.findBestWallet(low, wallets);
    final primaryId = matched.wallet?.id ??
        (preferredWalletId != null && wallets.any((w) => w.id == preferredWalletId)
            ? preferredWalletId
            : (wallets.length == 1 ? wallets.first.id : null));
    final secondaryId = (type == 'transfer' && primaryId != null && wallets.length == 2)
        ? wallets.where((w) => w.id != primaryId).map((w) => w.id).firstOrNull
        : null;
    return _WalletMatchResult(
      sourceWalletId: primaryId,
      destinationWalletId: secondaryId,
      matchedTokens: matched.matchedTokens,
      isExplicit: matched.isExplicit,
    );
  }
}
