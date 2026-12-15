import 'dart:developer' as dev;
import 'package:flutter/services.dart';

import '../../data/database/app_database.dart';
import 'hybrid_smart_transaction_parser.dart';
import 'local_llm_prompt_codec.dart';
import 'smart_transaction_draft.dart';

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
      final prompt = LocalLlmPromptCodec.buildPrompt(
        rawText: rawText,
        wallets: wallets,
        categories: categories,
      );
      final response = await _channel.invokeMethod<String>('generateResponse', {
        'modelPath': modelPath,
        'prompt': prompt,
        'maxTokens': LocalLlmPromptCodec.recommendedMaxTokens,
      });
      if (response == null || response.trim().isEmpty) {
        throw const AiProviderException('empty_response', 'Model AI lokal tidak menghasilkan jawaban. Coba ulangi.');
      }
      final draft = LocalLlmPromptCodec.parseResponse(
        response,
        rawText: rawText,
        source: source,
        wallets: wallets,
        categories: categories,
      );
      if (draft == null) {
        throw const AiProviderException('invalid_ai_output', 'Jawaban AI lokal belum bisa dibaca. Coba ulangi kalimat lebih singkat atau matikan mode AI.');
      }
      return draft;
    } on AiProviderException {
      rethrow;
    } on PlatformException catch (e, st) {
      dev.log('Local LLM invoke failed: ${e.code}', name: _logName, error: e, stackTrace: st);
      throw AiProviderException(e.code, 'AI lokal gagal memproses suara (${e.code}). Coba restart aplikasi atau matikan mode AI.');
    } on MissingPluginException {
      throw const AiProviderException('plugin_unavailable', 'Runtime AI lokal tidak tersedia di perangkat ini.');
    }
  }
}
