import 'package:flutter/foundation.dart';

import '../../data/database/app_database.dart';
import 'smart_transaction_parser.dart';

export 'gemini_voice_ai_provider.dart';

/// Pluggable Tier-2 AI parser interface (On-device LLM or Cloud LLM).
abstract class SmartVoiceAiProvider {
  Future<SmartTransactionDraft?> parseTransaction({
    required String rawText,
    required SmartInputSource source,
    required List<WalletEntry> wallets,
    required List<CategoryEntry> categories,
    String? preferredWalletId,
  });
}

/// Hybrid 2-Tier Router: uses Tier 2 AI directly when configured, or Tier 1 when off (zero fallback).
/// Typed provider failures (e.g. [AiProviderException]) propagate to callers instead of being masked.
class HybridSmartTransactionParser {
  static SmartVoiceAiProvider? _configuredAiProvider;

  static SmartVoiceAiProvider? get configuredAiProvider => _configuredAiProvider;

  static void setConfiguredAiProvider(SmartVoiceAiProvider? provider) {
    _configuredAiProvider = provider;
  }

  @visibleForTesting
  static set configuredAiProvider(SmartVoiceAiProvider? provider) {
    _configuredAiProvider = provider;
  }

  static Future<SmartTransactionDraft> parseAsync({
    required String rawText,
    required SmartInputSource source,
    required List<WalletEntry> wallets,
    required List<CategoryEntry> categories,
    String? preferredWalletId,
    SmartVoiceAiProvider? aiProvider,
    List<TransactionEntry> recentTransactions = const [],
  }) async {
    final trimmed = rawText.trim();
    if (trimmed.isEmpty) {
      return SmartTransactionDraft(rawText: '', source: source, confidence: 0.0);
    }

    final provider = aiProvider ?? _configuredAiProvider;
    if (provider == null) {
      return SmartTransactionParser.parse(
        rawText: trimmed,
        source: source,
        wallets: wallets,
        categories: categories,
        preferredWalletId: preferredWalletId,
        recentTransactions: recentTransactions,
      );
    }

    final aiDraft = await provider.parseTransaction(
      rawText: trimmed,
      source: source,
      wallets: wallets,
      categories: categories,
      preferredWalletId: preferredWalletId,
    );
    if (aiDraft == null || !aiDraft.hasMeaningfulData) {
      return SmartTransactionDraft(rawText: trimmed, source: source, confidence: 0.0);
    }

    final canApplyDefault = aiDraft.type != 'transfer' &&
        aiDraft.walletId == null &&
        preferredWalletId != null &&
        wallets.any((w) => !w.isDeleted && w.id == preferredWalletId);
    return SmartTransactionDraft(
      amount: aiDraft.amount,
      type: aiDraft.type,
      walletId: canApplyDefault ? preferredWalletId : aiDraft.walletId,
      destinationWalletId: aiDraft.destinationWalletId,
      categoryId: aiDraft.categoryId,
      notes: aiDraft.notes,
      rawText: trimmed,
      source: source,
      confidence: aiDraft.confidence,
      usedAiFallback: aiDraft.usedAiFallback,
      usedDefaultWallet: canApplyDefault || aiDraft.usedDefaultWallet,
    );
  }
}
