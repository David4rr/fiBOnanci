import 'dart:async';
import 'dart:convert';
import 'dart:developer' as dev;
import 'dart:io';

import 'ai_provider_catalog.dart';
import 'gemini_rest_client.dart';

/// Hardened OpenAI-compatible Chat Completions REST client (xAI Grok, OpenAI,
/// OpenRouter, Groq, DeepSeek, or SSRF-validated custom HTTPS endpoints).
class OpenAiCompatibleClient {
  OpenAiCompatibleClient._();

  static const _logName = 'fibonanci.smart_input.openai';
  static const int maxResponseBytes = GeminiRestClient.maxResponseBytes;

  static Future<String> chatCompletion({
    required String endpointUrl,
    required String apiKey,
    required String model,
    required String userText,
    required String systemInstruction,
    required Duration timeout,
    required double temperature,
    bool jsonMode = false,
    bool validatePublicDns = false,
    Future<List<InternetAddress>> Function(String host)? hostResolver,
    int? maxOutputTokens,
    HttpClient? client,
  }) async {
    final cleanKey = apiKey.trim();
    if (cleanKey.isEmpty) {
      throw const AiProviderException('missing_api_key', 'API key is required.');
    }
    final String cleanModel;
    try {
      cleanModel = AiProviderCatalog.validateModel(model);
    } on ArgumentError {
      throw const AiProviderException('invalid_model', 'AI model identifier is invalid.');
    }
    if (userText.trim().isEmpty) {
      throw const AiProviderException('empty_prompt', 'Prompt cannot be empty.');
    }

    final uri = AiProviderCatalog.validateCustomEndpointSyntax(endpointUrl);
    if (uri == null) {
      throw const AiProviderException('invalid_endpoint', 'Endpoint must be a valid public HTTPS URL.');
    }
    if (validatePublicDns && !await AiProviderCatalog.isPublicEndpoint(uri, hostResolver: hostResolver)) {
      throw const AiProviderException('invalid_endpoint', 'Endpoint must resolve to a public IP address.');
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
      final req = await httpClient.postUrl(uri).timeout(remaining());
      req.followRedirects = false;
      req.maxRedirects = 0;
      req.headers.contentType = ContentType.json;
      req.headers.set('authorization', 'Bearer $cleanKey');

      final body = <String, Object>{
        'model': cleanModel,
        'messages': [
          if (systemInstruction.trim().isNotEmpty)
            {'role': 'system', 'content': systemInstruction},
          {'role': 'user', 'content': userText},
        ],
        'temperature': temperature,
        'max_tokens': ?maxOutputTokens,
        if (jsonMode) 'response_format': {'type': 'json_object'},
      };
      req.add(utf8.encode(jsonEncode(body)));

      final res = await req.close().timeout(remaining());
      if (res.statusCode < 200 || res.statusCode >= 300) {
        dev.log('OpenAI-compatible HTTP error: ${res.statusCode}', name: _logName);
        throw AiProviderException(
          'http_error',
          'AI provider returned HTTP ${res.statusCode}.',
          statusCode: res.statusCode,
        );
      }

      final rawBody = await GeminiRestClient.readBoundedUtf8(res, remaining, maxResponseBytes);
      return extractMessageText(jsonDecode(rawBody));
    } on AiProviderException {
      rethrow;
    } on TimeoutException {
      dev.log('OpenAI-compatible request timed out', name: _logName);
      throw const AiProviderException('timeout', 'AI request timed out.');
    } on FormatException catch (e) {
      dev.log('OpenAI-compatible JSON decode error: ${e.runtimeType}', name: _logName);
      throw const AiProviderException('invalid_json', 'AI provider returned malformed JSON.');
    } on IOException catch (e) {
      dev.log('OpenAI-compatible transport error: ${e.runtimeType}', name: _logName);
      throw const AiProviderException('network_error', 'Failed to reach AI provider.');
    } finally {
      if (ownsClient) httpClient.close(force: true);
    }
  }

  static String extractMessageText(Object? decoded) {
    if (decoded is! Map) {
      throw const AiProviderException('invalid_response', 'AI response root must be a JSON object.');
    }
    final choices = decoded['choices'];
    if (choices is! List || choices.isEmpty || choices.first is! Map) {
      throw const AiProviderException('empty_choices', 'AI response returned no choices.');
    }
    final message = (choices.first as Map)['message'];
    if (message is! Map) {
      throw const AiProviderException('invalid_response', 'AI choice missing message.');
    }
    final content = message['content'];
    if (content is String) {
      final trimmed = content.trim();
      if (trimmed.isEmpty) throw const AiProviderException('empty_text', 'AI response returned empty text.');
      return trimmed;
    }
    if (content is List) {
      final buf = StringBuffer();
      for (final part in content) {
        if (part is Map && part['text'] is String) buf.write(part['text'] as String);
      }
      final joined = buf.toString().trim();
      if (joined.isNotEmpty) return joined;
    }
    throw const AiProviderException('empty_text', 'AI choice returned empty text.');
  }
}
