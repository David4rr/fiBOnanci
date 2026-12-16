import 'dart:async';
import 'dart:developer' as dev;
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../storage/voice_ai_settings_storage.dart';
import 'gemini_rest_client.dart';

export 'gemini_rest_client.dart' show AiProviderException;

/// Streams financial consultation responses from the active Tier-2 AI backend
/// (on-device Local LLM via EventChannel or Gemini Flash REST API).
class FinancialAiAdvisorProvider {
  static const _logName = 'fibonanci.smart_input.advisor';
  static const EventChannel _streamChannel = EventChannel('com.fibonanci.app/local_llm_stream');
  static final RegExp _specialTokenRx = RegExp(r'<\|[^|]*\|>');
  static const int defaultMaxTokens = 1024;
  static const Duration defaultTimeout = Duration(seconds: 20);

  @visibleForTesting
  static Stream<String> Function(String prompt)? testStreamOverride;

  static Stream<String> askStream(
    String userText, {
    String systemInstruction = '',
    String localRules = '',
    String contextSnapshot = '',
    String localeCode = 'id',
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
      throw StateError('Tier-2 AI is not active');
    }
    if (userText.trim().isEmpty) {
      throw const AiProviderException('empty_prompt', 'Advisor prompt cannot be empty.');
    }
    if (VoiceAiSettingsStorage.mode == 'local') {
      final cleanUser = userText.replaceAll(_specialTokenRx, ' ').trim();
      final cleanSnap = contextSnapshot.replaceAll(_specialTokenRx, ' ').trim();
      final sysSource = (localRules.trim().isNotEmpty && cleanSnap.isNotEmpty) ? localRules : systemInstruction;
      final sys = sysSource.replaceAll(_specialTokenRx, ' ').trim();
      final userBlock = cleanSnap.isEmpty
          ? cleanUser
          : (localeCode == 'en'
              ? 'Current Financial Snapshot (use these exact figures directly):\n$cleanSnap\n\nUser question:\n$cleanUser'
              : 'Ringkasan Keuangan pengguna saat ini (gunakan langsung angka ini):\n$cleanSnap\n\nPertanyaan pengguna:\n$cleanUser');
      final prompt = sys.isEmpty
          ? '<|im_start|>user\n$userBlock<|im_end|>\n<|im_start|>assistant\n'
          : '<|im_start|>system\n$sys<|im_end|>\n<|im_start|>user\n$userBlock<|im_end|>\n<|im_start|>assistant\n';
      yield* _streamLocalLlm(
        modelPath: VoiceAiSettingsStorage.localModelPath,
        prompt: prompt,
      );
      return;
    }
    yield await GeminiRestClient.generateContent(
      apiKey: VoiceAiSettingsStorage.apiKey,
      model: 'gemini-2.5-flash',
      systemInstruction: systemInstruction,
      userText: userText,
      timeout: timeout,
      temperature: 0.3,
      maxOutputTokens: defaultMaxTokens,
      client: client,
    );
  }

  static Stream<String> _streamLocalLlm({
    required String modelPath,
    required String prompt,
  }) async* {
    if (modelPath.trim().isEmpty) {
      throw const AiProviderException('invalid_model', 'Local LLM model path is missing.');
    }
    try {
      final stream = _streamChannel.receiveBroadcastStream({
        'modelPath': modelPath,
        'prompt': prompt,
        'maxTokens': defaultMaxTokens,
      });
      await for (final event in stream) {
        if (event is String && event.isNotEmpty) {
          final cleaned = event.replaceAll(_specialTokenRx, '');
          if (cleaned.isNotEmpty) yield cleaned;
        }
      }
    } on PlatformException catch (e, st) {
      dev.log('Local LLM stream failed: ${e.code}', name: _logName, error: e, stackTrace: st);
      throw AiProviderException(e.code, e.message?.isNotEmpty == true ? e.message! : 'Local LLM inference failed.');
    } on MissingPluginException {
      throw const AiProviderException('plugin_unavailable', 'Local LLM runtime is unavailable.');
    }
  }
}
