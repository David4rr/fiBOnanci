import 'dart:developer' as dev;
import 'package:flutter/services.dart';

import '../../data/database/app_database.dart';
import 'hybrid_smart_transaction_parser.dart';
import 'smart_transaction_draft.dart';
import 'voice_ai_json_validator.dart';

/// On-device Local LLM Tier-2 provider backed by Android MediaPipe `tasks-genai`.
class LocalLlmVoiceAiProvider implements SmartVoiceAiProvider {
  static const _logName = 'fibonanci.smart_input.local_llm';
  static const MethodChannel _channel = MethodChannel('com.fibonanci.app/local_llm');
  final String modelPath;

  const LocalLlmVoiceAiProvider({required this.modelPath});

  @override
  Future<SmartTransactionDraft?> parseTransaction({
    required String rawText,
    required SmartInputSource source,
    required List<WalletEntry> wallets,
    required List<CategoryEntry> categories,
    String? preferredWalletId,
  }) async {
    if (modelPath.trim().isEmpty || rawText.trim().isEmpty) return null;
    try {
      final prompt = VoiceAiJsonValidator.buildPrompt(
        rawText: rawText,
        wallets: wallets,
        categories: categories,
      );
      final response = await _channel.invokeMethod<String>('generateResponse', {
        'modelPath': modelPath,
        'prompt': prompt,
      });
      if (response == null || response.trim().isEmpty) return null;
      return VoiceAiJsonValidator.parseAndValidate(
        response,
        rawText: rawText,
        source: source,
        wallets: wallets,
        categories: categories,
      );
    } on PlatformException catch (e, st) {
      dev.log('Local LLM invoke failed: ${e.code}', name: _logName, error: e, stackTrace: st);
      throw AiProviderException(e.code, 'Local LLM inference failed.');
    } on MissingPluginException {
      throw const AiProviderException('plugin_unavailable', 'Local LLM runtime is unavailable.');
    }
  }
}
