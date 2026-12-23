import 'dart:async';
import 'dart:convert';
import 'dart:developer' as dev;
import 'dart:io';

import 'package:flutter/foundation.dart';

import 'ai_model_discovery_parser.dart';
import 'ai_provider_catalog.dart';
import 'gemini_rest_client.dart';

export 'ai_model_discovery_parser.dart' show AiDiscoveredModel, AiModelDiscoveryParser;

typedef AiModelsFetcher = Future<List<AiDiscoveredModel>> Function({
  required String providerId,
  required String apiKey,
  String customEndpoint,
});

/// Hardened cloud AI model discovery client (Gemini `/v1beta/models` + OpenAI-compatible `/models`).
/// Enforces header-only auth, redirect blocking, custom-endpoint DNS SSRF checks, single deadline,
/// bounded 2 MB response reads, and zero fabricated fallback lists.
class AiModelDiscoveryService {
  AiModelDiscoveryService._();

  static const _logName = 'fibonanci.smart_input.model_discovery';
  static const int maxResponseBytes = 2 * 1024 * 1024;
  static const Duration defaultTimeout = Duration(seconds: 15);

  static AiModelsFetcher? _testFetcher;

  @visibleForTesting
  static void setFetcherForTest(AiModelsFetcher? fetcher) => _testFetcher = fetcher;

  @visibleForTesting
  static void resetForTest() => _testFetcher = null;

  static Uri? resolveModelsUri(AiProviderPreset preset, {String customEndpoint = ''}) =>
      AiModelDiscoveryParser.resolveModelsUri(preset, customEndpoint: customEndpoint);

  static Future<List<AiDiscoveredModel>> fetchModels({
    required String providerId,
    required String apiKey,
    String customEndpoint = '',
    Duration timeout = defaultTimeout,
    HttpClient? client,
    Future<List<InternetAddress>> Function(String host)? hostResolver,
    @visibleForTesting Uri? endpointOverride,
  }) async {
    final cleanKey = apiKey.trim();
    if (cleanKey.isEmpty) {
      throw const AiProviderException('missing_api_key', 'API key is required.');
    }
    final fetcher = _testFetcher;
    if (fetcher != null && client == null && endpointOverride == null) {
      return fetcher(providerId: providerId, apiKey: cleanKey, customEndpoint: customEndpoint.trim());
    }

    final AiProviderPreset preset;
    try {
      preset = AiProviderCatalog.byId(providerId);
    } on ArgumentError {
      throw const AiProviderException('invalid_provider', 'Unsupported AI provider.');
    }

    final uri = endpointOverride ?? resolveModelsUri(preset, customEndpoint: customEndpoint);
    if (uri == null) {
      throw const AiProviderException('invalid_endpoint', 'Endpoint must be a valid public HTTPS URL.');
    }
    if (endpointOverride == null &&
        preset.requiresCustomEndpoint &&
        !await AiProviderCatalog.isPublicEndpoint(uri, hostResolver: hostResolver)) {
      throw const AiProviderException('invalid_endpoint', 'Endpoint must resolve to a public IP address.');
    }

    final stopwatch = Stopwatch()..start();
    Duration remaining() {
      final left = timeout - stopwatch.elapsed;
      if (left <= Duration.zero) {
        throw const AiProviderException('timeout', 'Model discovery request exceeded timeout budget.');
      }
      return left;
    }

    final ownsClient = client == null;
    final httpClient = client ?? (HttpClient()..connectionTimeout = timeout);
    try {
      final req = await httpClient.getUrl(uri).timeout(remaining());
      req.followRedirects = false;
      req.maxRedirects = 0;
      req.headers.set('accept', 'application/json');
      if (preset.protocol == AiProviderProtocol.gemini) {
        req.headers.set('x-goog-api-key', cleanKey);
      } else {
        req.headers.set('authorization', 'Bearer $cleanKey');
      }

      final res = await req.close().timeout(remaining());
      if (res.statusCode < 200 || res.statusCode >= 300) {
        unawaited(res.drain<void>().catchError((_) {}));
        if (res.statusCode == 401 || res.statusCode == 403) {
          dev.log('Model discovery auth rejected (${preset.id}): HTTP ${res.statusCode}', name: _logName);
          throw AiProviderException('auth_error', 'API key rejected (HTTP ${res.statusCode}).', statusCode: res.statusCode);
        }
        if (res.statusCode == 404 || res.statusCode == 405) {
          dev.log('Model discovery unsupported (${preset.id}): HTTP ${res.statusCode}', name: _logName);
          throw AiProviderException('models_unsupported', 'Models endpoint unavailable (HTTP ${res.statusCode}).', statusCode: res.statusCode);
        }
        dev.log('Model discovery HTTP error (${preset.id}): ${res.statusCode}', name: _logName);
        throw AiProviderException('http_error', 'AI provider returned HTTP ${res.statusCode}.', statusCode: res.statusCode);
      }

      final rawBody = await GeminiRestClient.readBoundedUtf8(res, remaining, maxResponseBytes);
      final decoded = jsonDecode(rawBody);
      final models = preset.protocol == AiProviderProtocol.gemini
          ? AiModelDiscoveryParser.parseGeminiModels(decoded, defaultModel: preset.defaultModel)
          : AiModelDiscoveryParser.parseOpenAiModels(decoded, defaultModel: preset.defaultModel);
      if (models.isEmpty) {
        throw const AiProviderException('empty_models', 'No compatible chat models were returned.');
      }
      return List<AiDiscoveredModel>.unmodifiable(models);
    } on AiProviderException {
      rethrow;
    } on TimeoutException {
      dev.log('Model discovery timed out (${preset.id})', name: _logName);
      throw const AiProviderException('timeout', 'Model discovery request timed out.');
    } on FormatException catch (e) {
      dev.log('Model discovery JSON decode error: ${e.runtimeType}', name: _logName);
      throw const AiProviderException('invalid_json', 'AI provider returned malformed JSON.');
    } on IOException catch (e) {
      dev.log('Model discovery transport error: ${e.runtimeType}', name: _logName);
      throw const AiProviderException('network_error', 'Failed to reach AI provider.');
    } finally {
      if (ownsClient) httpClient.close(force: true);
    }
  }
}
