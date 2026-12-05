import 'dart:convert';
import 'dart:io';

import '../../data/database/app_database.dart';
import 'hybrid_smart_transaction_parser.dart';
import 'smart_transaction_draft.dart';
import 'voice_ai_json_validator.dart';

/// Optional Gemini Flash REST Tier-2 provider with strict contract validation.
class GeminiVoiceAiProvider implements SmartVoiceAiProvider {
  final String apiKey;
  final String model;
  final Duration timeout;

  const GeminiVoiceAiProvider({
    required this.apiKey,
    this.model = 'gemini-2.5-flash',
    this.timeout = const Duration(seconds: 4),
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

    final client = HttpClient()..connectionTimeout = timeout;
    try {
      final uri = Uri.parse(
        'https://generativelanguage.googleapis.com/v1beta/models/$model:generateContent?key=$apiKey',
      );
      final req = await client.postUrl(uri).timeout(timeout);
      req.headers.contentType = ContentType.json;

      final prompt = VoiceAiJsonValidator.buildPrompt(
        rawText: rawText,
        wallets: wallets,
        categories: categories,
      );

      req.write(jsonEncode({
        'contents': [
          {
            'parts': [
              {'text': prompt}
            ]
          }
        ],
        'generationConfig': {
          'responseMimeType': 'application/json',
          'temperature': 0.0,
        },
      }));

      final res = await req.close().timeout(timeout);
      if (res.statusCode < 200 || res.statusCode >= 300) return null;
      final body = await res.transform(utf8.decoder).join().timeout(timeout);
      final decoded = jsonDecode(body);
      final text = decoded['candidates']?[0]?['content']?['parts']?[0]?['text'];
      if (text is! String || text.trim().isEmpty) return null;

      return VoiceAiJsonValidator.parseAndValidate(
        text,
        rawText: rawText,
        source: source,
        wallets: wallets,
        categories: categories,
        preferredWalletId: preferredWalletId,
      );
    } catch (_) {
      return null;
    } finally {
      client.close(force: true);
    }
  }
}
