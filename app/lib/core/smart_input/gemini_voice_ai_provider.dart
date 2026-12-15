import 'dart:async';
import 'dart:io';

import '../../data/database/app_database.dart';
import 'gemini_rest_client.dart';
import 'hybrid_smart_transaction_parser.dart';
import 'smart_transaction_draft.dart';
import 'voice_ai_json_validator.dart';

export 'gemini_rest_client.dart' show AiProviderException;

/// Optional Gemini Flash REST Tier-2 provider backed by shared [GeminiRestClient].
class GeminiVoiceAiProvider implements SmartVoiceAiProvider {
  static const int maxResponseBytes = GeminiRestClient.maxResponseBytes;

  final String apiKey;
  final String model;
  final Duration timeout;
  final HttpClient? client;

  GeminiVoiceAiProvider({
    required this.apiKey,
    this.model = 'gemini-2.5-flash',
    this.timeout = const Duration(seconds: 4),
    this.client,
  }) {
    GeminiRestClient.validateModel(model);
  }

  @override
  Future<SmartTransactionDraft?> parseTransaction({
    required String rawText,
    required SmartInputSource source,
    required List<WalletEntry> wallets,
    required List<CategoryEntry> categories,
    String? preferredWalletId,
  }) async {
    if (apiKey.trim().isEmpty || rawText.trim().isEmpty) return null;
    final text = await GeminiRestClient.generateContent(
      apiKey: apiKey,
      model: model,
      systemInstruction: VoiceAiJsonValidator.buildSystemInstruction(
        wallets: wallets,
        categories: categories,
      ),
      userText: VoiceAiJsonValidator.buildUserPayload(rawText),
      timeout: timeout,
      temperature: 0.0,
      responseMimeType: 'application/json',
      client: client,
    );
    return VoiceAiJsonValidator.parseAndValidate(
      text,
      rawText: rawText,
      source: source,
      wallets: wallets,
      categories: categories,
    );
  }
}
