import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:fibonanci_app/core/smart_input/ai_model_discovery_service.dart';
import 'package:fibonanci_app/core/smart_input/ai_provider_catalog.dart';
import 'package:fibonanci_app/core/smart_input/gemini_rest_client.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  tearDown(() => AiModelDiscoveryService.resetForTest());

  group('AiModelDiscoveryService.resolveModelsUri', () {
    test('derives canonical /models URIs for every built-in provider and custom endpoint shape', () {
      expect(
        AiModelDiscoveryService.resolveModelsUri(AiProviderCatalog.byId('gemini')).toString(),
        'https://generativelanguage.googleapis.com/v1beta/models?pageSize=100',
      );
      expect(
        AiModelDiscoveryService.resolveModelsUri(AiProviderCatalog.byId('xai')).toString(),
        'https://api.x.ai/v1/models',
      );
      expect(
        AiModelDiscoveryService.resolveModelsUri(AiProviderCatalog.byId('openai')).toString(),
        'https://api.openai.com/v1/models',
      );
      expect(
        AiModelDiscoveryService.resolveModelsUri(AiProviderCatalog.byId('openrouter')).toString(),
        'https://openrouter.ai/api/v1/models',
      );
      expect(
        AiModelDiscoveryService.resolveModelsUri(AiProviderCatalog.byId('groq')).toString(),
        'https://api.groq.com/openai/v1/models',
      );
      expect(
        AiModelDiscoveryService.resolveModelsUri(AiProviderCatalog.byId('deepseek')).toString(),
        'https://api.deepseek.com/v1/models',
      );

      final custom = AiProviderCatalog.byId('custom');
      expect(
        AiModelDiscoveryService.resolveModelsUri(custom, customEndpoint: 'https://proxy.example.com/v1/chat/completions?foo=1').toString(),
        'https://proxy.example.com/v1/models',
      );
      expect(
        AiModelDiscoveryService.resolveModelsUri(custom, customEndpoint: 'https://proxy.example.com/v1/').toString(),
        'https://proxy.example.com/v1/models',
      );
      expect(
        AiModelDiscoveryService.resolveModelsUri(custom, customEndpoint: 'https://proxy.example.com/openai/v1/responses').toString(),
        'https://proxy.example.com/openai/v1/models',
      );
      expect(
        AiModelDiscoveryService.resolveModelsUri(custom, customEndpoint: 'https://proxy.example.com').toString(),
        'https://proxy.example.com/v1/models',
      );
    });

    test('rejects insecure HTTP, localhost, IP literals, userinfo, and null bytes on custom endpoint', () {
      final custom = AiProviderCatalog.byId('custom');
      for (final bad in [
        '',
        'http://api.example.com/v1/chat/completions',
        'https://localhost/v1/chat/completions',
        'https://127.0.0.1/v1/chat/completions',
        'https://169.254.169.254/latest/meta-data',
        'https://[::1]/v1/chat/completions',
        'https://user:pass@api.example.com/v1/chat/completions',
        'https://api.example.com/v1\x00/chat',
      ]) {
        expect(AiModelDiscoveryService.resolveModelsUri(custom, customEndpoint: bad), isNull, reason: 'Must reject: $bad');
      }
    });
  });

  group('AiModelDiscoveryService HTTP transport & adversarial security', () {
    late HttpServer server;
    late Uri baseUri;
    FutureOr<void> Function(HttpRequest req)? handler;

    setUp(() async {
      server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      baseUri = Uri.parse('http://127.0.0.1:${server.port}/models');
      server.listen((req) async {
        final h = handler;
        if (h != null) {
          await h(req);
        } else {
          req.response.statusCode = 404;
          await req.response.close();
        }
      });
    });

    tearDown(() async {
      handler = null;
      await server.close(force: true);
    });

    test('Gemini uses x-goog-api-key header only, filters generateContent, strips models/, and pins default first', () async {
      String? seenHeader;
      String? seenQuery;
      handler = (req) async {
        seenHeader = req.headers.value('x-goog-api-key');
        seenQuery = req.uri.query;
        req.response.headers.contentType = ContentType.json;
        req.response.write(jsonEncode({
          'models': [
            {'name': 'models/text-embedding-004', 'displayName': 'Embedding', 'supportedGenerationMethods': ['embedContent']},
            {'name': 'models/gemini-2.5-pro', 'displayName': 'Gemini 2.5 Pro\u202E\x07', 'supportedGenerationMethods': ['generateContent']},
            {'name': 'models/gemini-2.5-flash', 'displayName': 'Gemini 2.5 Flash', 'supportedGenerationMethods': ['generateContent', 'countTokens']},
            {'name': 'models/bad/../traversal', 'displayName': 'Bad', 'supportedGenerationMethods': ['generateContent']},
            {'name': 'models/gemini-2.5-flash', 'displayName': 'Duplicate', 'supportedGenerationMethods': ['generateContent']},
          ],
        }));
        await req.response.close();
      };

      final models = await AiModelDiscoveryService.fetchModels(
        providerId: 'gemini',
        apiKey: 'AIzaSecretHeaderOnlyKey',
        endpointOverride: baseUri,
      );

      expect(seenHeader, 'AIzaSecretHeaderOnlyKey');
      expect(seenQuery, isEmpty);
      expect(models.map((m) => m.id).toList(), ['gemini-2.5-flash', 'gemini-2.5-pro']);
      expect(models[0].displayName, 'Gemini 2.5 Flash');
      expect(models[1].displayName, 'Gemini 2.5 Pro'); // Bidi & control chars stripped.
    });

    test('OpenAI-compatible uses Bearer header, filters non-chat models, deduplicates, and pins default', () async {
      String? seenAuth;
      handler = (req) async {
        seenAuth = req.headers.value('authorization');
        req.response.headers.contentType = ContentType.json;
        req.response.write(jsonEncode({
          'object': 'list',
          'data': [
            {'id': 'whisper-1'},
            {'id': 'tts-1-hd'},
            {'id': 'text-embedding-3-large'},
            {'id': 'dall-e-3'},
            {'id': 'grok-4.1-fast', 'name': 'Grok 4.1 Fast'},
            {'id': 'grok-3-mini'},
            {'id': 'grok-3-mini'},
            {'id': 'bad model id with spaces'},
          ],
        }));
        await req.response.close();
      };

      final models = await AiModelDiscoveryService.fetchModels(
        providerId: 'xai',
        apiKey: 'xai-secret-token',
        endpointOverride: baseUri,
      );

      expect(seenAuth, 'Bearer xai-secret-token');
      expect(models.map((m) => m.id).toList(), ['grok-4.1-fast', 'grok-3-mini']);
      expect(models[0].displayName, 'Grok 4.1 Fast');
    });

    test('blocks SSRF on custom endpoints resolving to private or loopback IPs', () async {
      await expectLater(
        AiModelDiscoveryService.fetchModels(
          providerId: 'custom',
          apiKey: 'sk-test',
          customEndpoint: 'https://internal.corp.example/v1/chat/completions',
          hostResolver: (_) async => [InternetAddress('10.0.0.5')],
        ),
        throwsA(isA<AiProviderException>().having((e) => e.code, 'code', 'invalid_endpoint')),
      );
      await expectLater(
        AiModelDiscoveryService.fetchModels(
          providerId: 'custom',
          apiKey: 'sk-test',
          customEndpoint: 'https://rebind.example/v1/chat/completions',
          hostResolver: (_) async => [InternetAddress('127.0.0.1')],
        ),
        throwsA(isA<AiProviderException>().having((e) => e.code, 'code', 'invalid_endpoint')),
      );
    });

    test('blocks HTTP redirects and maps 401/403/404 without leaking API key', () async {
      const secretKey = 'sk-super-secret-99999';

      // 302 redirect must NOT be followed.
      handler = (req) async {
        req.response.statusCode = 302;
        req.response.headers.set('location', 'http://127.0.0.1:${server.port}/steal');
        await req.response.close();
      };
      await expectLater(
        AiModelDiscoveryService.fetchModels(providerId: 'openai', apiKey: secretKey, endpointOverride: baseUri),
        throwsA(isA<AiProviderException>()
            .having((e) => e.code, 'code', 'http_error')
            .having((e) => e.statusCode, 'statusCode', 302)
            .having((e) => e.toString(), 'secret-free', isNot(contains(secretKey)))),
      );

      // 401 auth rejection.
      handler = (req) async {
        req.response.statusCode = 401;
        req.response.write('Invalid key: $secretKey');
        await req.response.close();
      };
      await expectLater(
        AiModelDiscoveryService.fetchModels(providerId: 'openai', apiKey: secretKey, endpointOverride: baseUri),
        throwsA(isA<AiProviderException>()
            .having((e) => e.code, 'code', 'auth_error')
            .having((e) => e.statusCode, 'statusCode', 401)
            .having((e) => e.toString(), 'secret-free', isNot(contains(secretKey)))),
      );

      // 404 unsupported endpoint.
      handler = (req) async {
        req.response.statusCode = 404;
        await req.response.close();
      };
      await expectLater(
        AiModelDiscoveryService.fetchModels(providerId: 'custom', apiKey: secretKey, endpointOverride: baseUri),
        throwsA(isA<AiProviderException>().having((e) => e.code, 'code', 'models_unsupported')),
      );
    });

    test('rejects malformed JSON, non-object roots, empty lists, oversized payloads, and timeouts with zero fallbacks', () async {
      // Malformed JSON
      handler = (req) async { req.response.write('{not valid'); await req.response.close(); };
      await expectLater(
        AiModelDiscoveryService.fetchModels(providerId: 'openai', apiKey: 'sk-1', endpointOverride: baseUri),
        throwsA(isA<AiProviderException>().having((e) => e.code, 'code', 'invalid_json')),
      );

      // Non-object root
      handler = (req) async { req.response.write('[]'); await req.response.close(); };
      await expectLater(
        AiModelDiscoveryService.fetchModels(providerId: 'gemini', apiKey: 'AIza1', endpointOverride: baseUri),
        throwsA(isA<AiProviderException>().having((e) => e.code, 'code', 'invalid_response')),
      );

      // Empty model list -> zero fabricated fallback!
      handler = (req) async { req.response.write('{"data":[]}'); await req.response.close(); };
      await expectLater(
        AiModelDiscoveryService.fetchModels(providerId: 'openai', apiKey: 'sk-1', endpointOverride: baseUri),
        throwsA(isA<AiProviderException>().having((e) => e.code, 'code', 'empty_models')),
      );

      // Oversized payload > 2 MB
      handler = (req) async {
        req.response.write('{"data":[{"id":"a","pad":"${'x' * (AiModelDiscoveryService.maxResponseBytes + 1024)}"}]}');
        await req.response.close();
      };
      await expectLater(
        AiModelDiscoveryService.fetchModels(providerId: 'openai', apiKey: 'sk-1', endpointOverride: baseUri),
        throwsA(isA<AiProviderException>().having((e) => e.code, 'code', 'response_too_large')),
      );

      // Timeout
      handler = (req) async {
        await Future<void>.delayed(const Duration(milliseconds: 250));
        req.response.write('{"data":[{"id":"gpt-4o"}]}');
        await req.response.close();
      };
      await expectLater(
        AiModelDiscoveryService.fetchModels(
          providerId: 'openai',
          apiKey: 'sk-1',
          timeout: const Duration(milliseconds: 40),
          endpointOverride: baseUri,
        ),
        throwsA(isA<AiProviderException>().having((e) => e.code, 'code', 'timeout')),
      );
    });

    test('Groq /models filters out speech, transcription, guard/safeguard, and inactive models', () {
      final parsed = AiModelDiscoveryParser.parseOpenAiModels(
        {
          'data': [
            {'id': 'whisper-large-v3', 'active': true, 'output_modalities': ['transcription']},
            {'id': 'canopylabs/orpheus-v1-english', 'active': true, 'output_modalities': ['speech']},
            {'id': 'canopylabs/orpheus-arabic-saudi', 'active': true, 'output_modalities': ['speech']},
            {'id': 'meta-llama/llama-prompt-guard-2-86m', 'active': true, 'output_modalities': ['text']},
            {'id': 'openai/gpt-oss-safeguard-20b', 'active': true, 'output_modalities': ['text']},
            {'id': 'legacy-disabled-chat', 'active': false, 'output_modalities': ['text']},
            {'id': 'openai/gpt-oss-120b', 'active': true, 'output_modalities': ['text']},
            {'id': 'openai/gpt-oss-20b', 'active': true, 'output_modalities': ['text']},
            {'id': 'qwen/qwen3.8-27b', 'active': true, 'output_modalities': ['text']},
            {'id': 'allam-2-7b', 'active': true, 'output_modalities': ['text']},
          ],
        },
        defaultModel: 'openai/gpt-oss-120b',
      );
      expect(
        parsed.map((m) => m.id).toList(),
        ['openai/gpt-oss-120b', 'allam-2-7b', 'openai/gpt-oss-20b', 'qwen/qwen3.8-27b'],
      );
    });

    test('detectProviderFromApiKey matches unambiguous prefixes and returns null on ambiguous keys', () {
      expect(AiProviderCatalog.detectProviderFromApiKey('gsk_12345678'), 'groq');
      expect(AiProviderCatalog.detectProviderFromApiKey('  xai-12345678  '), 'xai');
      expect(AiProviderCatalog.detectProviderFromApiKey('sk-or-v1-12345678'), 'openrouter');
      expect(AiProviderCatalog.detectProviderFromApiKey('AIzaSyABCDEF1234'), 'gemini');
      expect(AiProviderCatalog.detectProviderFromApiKey('sk-proj-12345678'), 'openai');
      expect(AiProviderCatalog.detectProviderFromApiKey('sk-1234567890'), isNull);
      expect(AiProviderCatalog.detectProviderFromApiKey('gsk_'), isNull);
      expect(AiProviderCatalog.detectProviderFromApiKey(''), isNull);
    });
  });
}
