import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';

import '../storage/voice_ai_settings_storage.dart';
import 'ai_provider_catalog.dart';
import 'gemini_rest_client.dart';
import 'openai_compatible_client.dart';

export 'ai_provider_catalog.dart' show AiProviderCatalog, AiProviderPreset, AiProviderProtocol;
export 'gemini_rest_client.dart' show AiProviderException;

/// Queries the active cloud AI API provider (Google Gemini or OpenAI-compatible
/// APIs such as Grok/xAI, OpenAI, OpenRouter, Groq, DeepSeek, or custom HTTPS).
class FinancialAiAdvisorProvider {
  static const int defaultMaxTokens = 1024;
  static const Duration defaultTimeout = Duration(seconds: 25);

  @visibleForTesting
  static Stream<String> Function(String prompt)? testStreamOverride;

  static Stream<String> askStream(
    String userText, {
    String systemInstruction = '',
    HttpClient? client,
    Duration timeout = defaultTimeout,
  }) async* {
    final override = testStreamOverride;
    if (override != null) {
      final combined = systemInstruction.trim().isEmpty ? userText : '$systemInstruction\n\n$userText';
      yield* override(combined);
      return;
    }
    if (!VoiceAiSettingsStorage.isActive) {
      throw StateError('Ask AI is not configured or active.');
    }
    if (userText.trim().isEmpty) {
      throw const AiProviderException('empty_prompt', 'Advisor prompt cannot be empty.');
    }

    final preset = VoiceAiSettingsStorage.activePreset;
    final model = VoiceAiSettingsStorage.effectiveModel;
    final apiKey = VoiceAiSettingsStorage.apiKey;

    if (preset.protocol == AiProviderProtocol.gemini) {
      yield await GeminiRestClient.generateContent(
        apiKey: apiKey,
        model: model,
        systemInstruction: systemInstruction,
        userText: userText,
        timeout: timeout,
        temperature: 0.3,
        maxOutputTokens: defaultMaxTokens,
        client: client,
      );
      return;
    }

    final endpoint = preset.requiresCustomEndpoint
        ? VoiceAiSettingsStorage.customEndpoint
        : preset.endpointUrl;
    yield await OpenAiCompatibleClient.chatCompletion(
      endpointUrl: endpoint,
      apiKey: apiKey,
      model: model,
      systemInstruction: systemInstruction,
      userText: userText,
      timeout: timeout,
      temperature: 0.3,
      maxOutputTokens: defaultMaxTokens,
      validatePublicDns: preset.requiresCustomEndpoint,
      client: client,
    );
  }
}
