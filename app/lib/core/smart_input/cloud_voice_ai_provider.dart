import 'dart:async';
import 'dart:io';

import '../../data/database/app_database.dart';
import 'ai_provider_catalog.dart';
import 'gemini_rest_client.dart';
import 'hybrid_smart_transaction_parser.dart';
import 'openai_compatible_client.dart';
import 'smart_transaction_draft.dart';
import 'voice_ai_json_validator.dart';

/// Multi-provider cloud Tier-2 parser supporting Google Gemini and OpenAI-compatible APIs.
class CloudVoiceAiProvider implements SmartVoiceAiProvider {
  final String providerId;
  final String apiKey;
  final String model;
  final String customEndpoint;
  final Duration timeout;
  final HttpClient? client;

  const CloudVoiceAiProvider({
    required this.providerId,
    required this.apiKey,
    this.model = '',
    this.customEndpoint = '',
    this.timeout = const Duration(seconds: 6),
    this.client,
  });

  @override
  Future<SmartTransactionDraft?> parseTransaction({
    required String rawText,
    required SmartInputSource source,
    required List<WalletEntry> wallets,
    required List<CategoryEntry> categories,
    String? preferredWalletId,
  }) async {
    if (apiKey.trim().isEmpty || rawText.trim().isEmpty) return null;
    final preset = AiProviderCatalog.byId(providerId);
    final resolvedModel = model.trim().isNotEmpty ? model.trim() : preset.defaultModel;
    final sys = VoiceAiJsonValidator.buildSystemInstruction(wallets: wallets, categories: categories);
    final user = VoiceAiJsonValidator.buildUserPayload(rawText);

    final String text;
    if (preset.protocol == AiProviderProtocol.gemini) {
      text = await GeminiRestClient.generateContent(
        apiKey: apiKey,
        model: resolvedModel,
        systemInstruction: sys,
        userText: user,
        timeout: timeout,
        temperature: 0.0,
        responseMimeType: 'application/json',
        client: client,
      );
    } else {
      final endpoint = preset.requiresCustomEndpoint ? customEndpoint : preset.endpointUrl;
      text = await OpenAiCompatibleClient.chatCompletion(
        endpointUrl: endpoint,
        apiKey: apiKey,
        model: resolvedModel,
        systemInstruction: sys,
        userText: user,
        timeout: timeout,
        temperature: 0.0,
        jsonMode: true,
        validatePublicDns: preset.requiresCustomEndpoint,
        client: client,
      );
    }
    return VoiceAiJsonValidator.parseAndValidate(
      text,
      rawText: rawText,
      source: source,
      wallets: wallets,
      categories: categories,
    );
  }
}
