import 'package:flutter/foundation.dart';

import 'ai_provider_catalog.dart';
import 'gemini_rest_client.dart';

/// A chat-capable AI model discovered live from a cloud provider's models API.
@immutable
class AiDiscoveredModel {
  final String id;
  final String? displayName;

  const AiDiscoveredModel({required this.id, this.displayName});

  String get label => (displayName != null && displayName!.isNotEmpty) ? displayName! : id;

  @override
  bool operator ==(Object other) =>
      identical(this, other) || (other is AiDiscoveredModel && other.id == id && other.displayName == displayName);

  @override
  int get hashCode => Object.hash(id, displayName);
}

/// Pure URI resolution and payload parsing for cloud AI model discovery.
class AiModelDiscoveryParser {
  AiModelDiscoveryParser._();

  static final RegExp _ctrlCharsRx = RegExp(r'[\x00-\x1F\x7F\u202A-\u202E\u2066-\u2069]');
  static final RegExp _trailingSlashRx = RegExp(r'/+$');
  static final RegExp _geminiIdRx = RegExp(r'^[a-zA-Z0-9._-]+$');
  static final RegExp _nonChatRx = RegExp(
    r'(?:^|[-_/.:])(?:embedding|text-embedding|whisper|tts|orpheus|speech|audio|realtime|transcribe|prompt[-_]?guard|safeguard|guard|dall-e|moderation|imagen|veo|sora|lyria|rerank|babbage|davinci|aqa)(?:$|[-_/.:\d])',
    caseSensitive: false,
  );

  /// Resolves the provider's `/models` endpoint URI (`null` if custom URL syntax is invalid).
  static Uri? resolveModelsUri(AiProviderPreset preset, {String customEndpoint = ''}) {
    if (preset.protocol == AiProviderProtocol.gemini) {
      return Uri.https('generativelanguage.googleapis.com', '/v1beta/models', const {'pageSize': '100'});
    }
    final raw = preset.requiresCustomEndpoint ? customEndpoint : preset.endpointUrl;
    final uri = AiProviderCatalog.validateCustomEndpointSyntax(raw);
    if (uri == null) return null;
    final cleanPath = uri.path.replaceFirst(_trailingSlashRx, '');
    final String modelsPath;
    if (cleanPath.endsWith('/chat/completions')) {
      modelsPath = '${cleanPath.substring(0, cleanPath.length - '/chat/completions'.length)}/models';
    } else if (cleanPath.endsWith('/completions')) {
      modelsPath = '${cleanPath.substring(0, cleanPath.length - '/completions'.length)}/models';
    } else if (cleanPath.endsWith('/responses')) {
      modelsPath = '${cleanPath.substring(0, cleanPath.length - '/responses'.length)}/models';
    } else if (cleanPath.endsWith('/models')) {
      modelsPath = cleanPath;
    } else if (cleanPath.isEmpty) {
      modelsPath = '/v1/models';
    } else {
      modelsPath = '$cleanPath/models';
    }
    return Uri(scheme: uri.scheme, host: uri.host, port: uri.hasPort ? uri.port : null, path: modelsPath);
  }

  static List<AiDiscoveredModel> parseGeminiModels(Object? decoded, {String defaultModel = ''}) {
    if (decoded is! Map || decoded['models'] is! List) {
      throw const AiProviderException('invalid_response', 'Provider response missing models list.');
    }
    final seen = <String>{};
    final out = <AiDiscoveredModel>[];
    for (final entry in decoded['models'] as List) {
      if (entry is! Map) continue;
      final methods = entry['supportedGenerationMethods'];
      if (methods is! List || !methods.contains('generateContent')) continue;
      final rawName = entry['name'];
      if (rawName is! String) continue;
      final trimmed = rawName.trim();
      final id = trimmed.startsWith('models/') ? trimmed.substring(7) : trimmed;
      if (!_geminiIdRx.hasMatch(id) || !AiProviderCatalog.isValidModel(id) || !seen.add(id)) continue;
      out.add(AiDiscoveredModel(id: id, displayName: _sanitizeDisplayName(entry['displayName'], id)));
    }
    return _sortModels(out, defaultModel);
  }

  static List<AiDiscoveredModel> parseOpenAiModels(Object? decoded, {String defaultModel = ''}) {
    if (decoded is! Map || decoded['data'] is! List) {
      throw const AiProviderException('invalid_response', 'Provider response missing data list.');
    }
    final seen = <String>{};
    final all = <AiDiscoveredModel>[];
    for (final entry in decoded['data'] as List) {
      if (entry is! Map) continue;
      if (entry['active'] == false) continue;
      final outMods = entry['output_modalities'];
      if (outMods is List && !outMods.contains('text')) continue;
      final rawId = entry['id'];
      if (rawId is! String) continue;
      final id = rawId.trim();
      if (!AiProviderCatalog.isValidModel(id) || !seen.add(id)) continue;
      all.add(AiDiscoveredModel(id: id, displayName: _sanitizeDisplayName(entry['name'], id)));
    }
    final chatOnly = all.where((m) => !_nonChatRx.hasMatch(m.id)).toList();
    return _sortModels(chatOnly.isNotEmpty ? chatOnly : all, defaultModel);
  }

  static String? _sanitizeDisplayName(Object? raw, String id) {
    if (raw is! String) return null;
    final clean = raw.replaceAll(_ctrlCharsRx, '').trim();
    if (clean.isEmpty || clean == id) return null;
    final runes = clean.runes;
    return runes.length > 80 ? String.fromCharCodes(runes.take(80)) : clean;
  }

  static List<AiDiscoveredModel> _sortModels(List<AiDiscoveredModel> items, String defaultModel) {
    items.sort((a, b) {
      if (defaultModel.isNotEmpty) {
        if (a.id == defaultModel && b.id != defaultModel) return -1;
        if (b.id == defaultModel && a.id != defaultModel) return 1;
      }
      return a.id.toLowerCase().compareTo(b.id.toLowerCase());
    });
    return items;
  }
}
