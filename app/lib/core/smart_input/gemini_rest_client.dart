import 'dart:async';
import 'dart:convert';
import 'dart:developer' as dev;
import 'dart:io';
import 'dart:typed_data';

/// Sanitized, secret-free error surfaced by Tier-2 AI providers.
class AiProviderException implements Exception {
  final String code;
  final String message;
  final int? statusCode;

  const AiProviderException(this.code, this.message, {this.statusCode});

  @override
  String toString() => 'AiProviderException($code): $message';
}

/// Shared hardened Gemini REST transport (header auth, redirect block, single deadline, byte cap).
class GeminiRestClient {
  GeminiRestClient._();

  static const _logName = 'fibonanci.smart_input.gemini';
  static const int maxResponseBytes = 256 * 1024;
  static final RegExp _modelRx = RegExp(r'^[a-zA-Z0-9._-]+$');

  static String validateModel(String model) {
    final cleanModel = model.trim();
    if (!_modelRx.hasMatch(cleanModel)) {
      throw ArgumentError.value(model, 'model', 'Invalid Gemini model identifier.');
    }
    return cleanModel;
  }

  static Future<String> generateContent({
    required String apiKey,
    required String model,
    required String userText,
    required String systemInstruction,
    required Duration timeout,
    required double temperature,
    String? responseMimeType,
    int? maxOutputTokens,
    HttpClient? client,
  }) async {
    final cleanKey = apiKey.trim();
    if (cleanKey.isEmpty) {
      throw const AiProviderException('missing_api_key', 'Gemini API key is required.');
    }
    final cleanModel = validateModel(model);
    if (userText.trim().isEmpty) {
      throw const AiProviderException('empty_prompt', 'Prompt cannot be empty.');
    }

    final stopwatch = Stopwatch()..start();
    Duration remaining() {
      final left = timeout - stopwatch.elapsed;
      if (left <= Duration.zero) {
        throw const AiProviderException('timeout', 'AI request exceeded timeout budget.');
      }
      return left;
    }

    final ownsClient = client == null;
    final httpClient = client ?? (HttpClient()..connectionTimeout = timeout);
    try {
      final uri = Uri.https(
        'generativelanguage.googleapis.com',
        '/v1beta/models/$cleanModel:generateContent',
      );
      final req = await httpClient.postUrl(uri).timeout(remaining());
      req.followRedirects = false;
      req.maxRedirects = 0;
      req.headers.contentType = ContentType.json;
      req.headers.set('x-goog-api-key', cleanKey);

      final genConfig = <String, Object>{
        'temperature': temperature,
        'responseMimeType': ?responseMimeType,
        'maxOutputTokens': ?maxOutputTokens,
      };
      final body = <String, Object>{
        if (systemInstruction.trim().isNotEmpty)
          'systemInstruction': {
            'parts': [
              {'text': systemInstruction},
            ],
          },
        'contents': [
          {
            'role': 'user',
            'parts': [
              {'text': userText},
            ],
          },
        ],
        'generationConfig': genConfig,
      };
      req.add(utf8.encode(jsonEncode(body)));

      final res = await req.close().timeout(remaining());
      if (res.statusCode < 200 || res.statusCode >= 300) {
        dev.log('Gemini HTTP error: ${res.statusCode}', name: _logName);
        throw AiProviderException(
          'http_error',
          'AI provider returned HTTP ${res.statusCode}.',
          statusCode: res.statusCode,
        );
      }

      final rawBody = await _readBoundedUtf8(res, remaining, maxResponseBytes);
      return extractCandidateText(jsonDecode(rawBody));
    } on AiProviderException {
      rethrow;
    } on TimeoutException {
      dev.log('Gemini request timed out', name: _logName);
      throw const AiProviderException('timeout', 'AI request timed out.');
    } on FormatException catch (e) {
      dev.log('Gemini JSON decode error: ${e.runtimeType}', name: _logName);
      throw const AiProviderException('invalid_json', 'AI provider returned malformed JSON.');
    } on IOException catch (e) {
      dev.log('Gemini transport error: ${e.runtimeType}', name: _logName);
      throw const AiProviderException('network_error', 'Failed to reach AI provider.');
    } finally {
      if (ownsClient) httpClient.close(force: true);
    }
  }

  static Future<String> _readBoundedUtf8(
    Stream<List<int>> stream,
    Duration Function() remaining,
    int maxBytes,
  ) async {
    final builder = BytesBuilder(copy: false);
    await for (final chunk in stream.timeout(remaining())) {
      if (builder.length + chunk.length > maxBytes) {
        throw const AiProviderException('response_too_large', 'AI response exceeded size limit.');
      }
      builder.add(chunk);
    }
    return utf8.decode(builder.takeBytes());
  }

  static String extractCandidateText(Object? decoded) {
    if (decoded is! Map) {
      throw const AiProviderException('invalid_response', 'AI response root must be a JSON object.');
    }
    final candidates = decoded['candidates'];
    if (candidates is! List || candidates.isEmpty || candidates.first is! Map) {
      throw const AiProviderException('empty_candidates', 'AI response returned no candidates.');
    }
    final content = (candidates.first as Map)['content'];
    if (content is! Map) {
      throw const AiProviderException('invalid_response', 'AI candidate missing content.');
    }
    final parts = content['parts'];
    if (parts is! List || parts.isEmpty || parts.first is! Map) {
      throw const AiProviderException('invalid_response', 'AI candidate missing parts.');
    }
    final text = (parts.first as Map)['text'];
    if (text is! String || text.trim().isEmpty) {
      throw const AiProviderException('empty_text', 'AI candidate returned empty text.');
    }
    return text.trim();
  }
}
