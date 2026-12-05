import '../../data/database/app_database.dart';
import 'smart_transaction_parser.dart';

export 'gemini_voice_ai_provider.dart';

/// Pluggable Tier-2 AI parser interface (On-device LLM or Cloud LLM fallback).
abstract class SmartVoiceAiProvider {
  Future<SmartTransactionDraft?> parseTransaction({
    required String rawText,
    required SmartInputSource source,
    required List<WalletEntry> wallets,
    required List<CategoryEntry> categories,
    String? preferredWalletId,
  });
}

/// Hybrid 2-Tier Orchestrator: fast on-device Tier 1 + optional Tier 2 AI fallback.
class HybridSmartTransactionParser {
  static SmartVoiceAiProvider? configuredAiProvider;
  static const double confidenceThreshold = 0.75;

  static Future<SmartTransactionDraft> parseAsync({
    required String rawText,
    required SmartInputSource source,
    required List<WalletEntry> wallets,
    required List<CategoryEntry> categories,
    String? preferredWalletId,
    SmartVoiceAiProvider? aiProvider,
    bool forceAi = false,
  }) async {
    final tier1 = SmartTransactionParser.parse(
      rawText: rawText,
      source: source,
      wallets: wallets,
      categories: categories,
      preferredWalletId: preferredWalletId,
    );

    final provider = aiProvider ?? configuredAiProvider;
    if (provider == null || (!forceAi && tier1.confidence >= confidenceThreshold)) {
      return tier1;
    }

    final aiDraft = await provider.parseTransaction(
      rawText: rawText,
      source: source,
      wallets: wallets,
      categories: categories,
      preferredWalletId: preferredWalletId,
    );
    if (aiDraft == null || !aiDraft.hasMeaningfulData) return tier1;

    return SmartTransactionDraft(
      amount: aiDraft.amount ?? tier1.amount,
      type: aiDraft.type,
      walletId: aiDraft.walletId ?? tier1.walletId,
      destinationWalletId: aiDraft.destinationWalletId ?? tier1.destinationWalletId,
      categoryId: aiDraft.categoryId ?? tier1.categoryId,
      notes: aiDraft.notes ?? tier1.notes,
      rawText: tier1.rawText,
      source: source,
      confidence: aiDraft.confidence,
      usedAiFallback: true,
    );
  }
}
