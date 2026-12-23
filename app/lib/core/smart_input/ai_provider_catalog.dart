import 'dart:io';

/// Wire protocol used to call a cloud AI provider.
enum AiProviderProtocol { gemini, openAiCompatible }

/// Static metadata for a supported cloud AI API provider.
class AiProviderPreset {
  final String id;
  final String displayName;
  final AiProviderProtocol protocol;
  final String endpointUrl;
  final String defaultModel;
  final String keyHint;
  final bool requiresCustomEndpoint;

  const AiProviderPreset({
    required this.id,
    required this.displayName,
    required this.protocol,
    required this.endpointUrl,
    required this.defaultModel,
    required this.keyHint,
    this.requiresCustomEndpoint = false,
  });
}

/// Catalog of supported cloud AI providers plus strict model & endpoint validators.
class AiProviderCatalog {
  AiProviderCatalog._();

  static const String defaultProviderId = 'gemini';
  static final RegExp _modelRx = RegExp(r'^[a-zA-Z0-9._:/-]+$');
  static final RegExp _numericIpRx = RegExp(r'^\d+$|^0x[0-9a-f]+$', caseSensitive: false);
  static final RegExp _shortIpv4Rx = RegExp(r'^\d{1,3}(?:\.\d{1,3}){1,3}$');

  static const List<AiProviderPreset> presets = [
    AiProviderPreset(
      id: 'gemini',
      displayName: 'Google Gemini',
      protocol: AiProviderProtocol.gemini,
      endpointUrl: 'https://generativelanguage.googleapis.com',
      defaultModel: 'gemini-2.5-flash',
      keyHint: 'AIza...',
    ),
    AiProviderPreset(
      id: 'xai',
      displayName: 'Grok (xAI)',
      protocol: AiProviderProtocol.openAiCompatible,
      endpointUrl: 'https://api.x.ai/v1/chat/completions',
      defaultModel: 'grok-4.1-fast',
      keyHint: 'xai-...',
    ),
    AiProviderPreset(
      id: 'openai',
      displayName: 'OpenAI',
      protocol: AiProviderProtocol.openAiCompatible,
      endpointUrl: 'https://api.openai.com/v1/chat/completions',
      defaultModel: 'gpt-6-luna',
      keyHint: 'sk-...',
    ),
    AiProviderPreset(
      id: 'openrouter',
      displayName: 'OpenRouter',
      protocol: AiProviderProtocol.openAiCompatible,
      endpointUrl: 'https://openrouter.ai/api/v1/chat/completions',
      defaultModel: 'deepseek/deepseek-v4.1-flash-1214',
      keyHint: 'sk-or-...',
    ),
    AiProviderPreset(
      id: 'groq',
      displayName: 'Groq',
      protocol: AiProviderProtocol.openAiCompatible,
      endpointUrl: 'https://api.groq.com/openai/v1/chat/completions',
      defaultModel: 'openai/gpt-oss-120b',
      keyHint: 'gsk_...',
    ),
    AiProviderPreset(
      id: 'deepseek',
      displayName: 'DeepSeek',
      protocol: AiProviderProtocol.openAiCompatible,
      endpointUrl: 'https://api.deepseek.com/v1/chat/completions',
      defaultModel: 'deepseek-flash',
      keyHint: 'sk-...',
    ),
    AiProviderPreset(
      id: 'custom',
      displayName: 'Custom (OpenAI API)',
      protocol: AiProviderProtocol.openAiCompatible,
      endpointUrl: '',
      defaultModel: '',
      keyHint: 'sk-...',
      requiresCustomEndpoint: true,
    ),
  ];

  static final Set<String> validIds = Set.unmodifiable(presets.map((p) => p.id));

  static AiProviderPreset byId(String id) {
    final clean = id.trim().toLowerCase();
    for (final preset in presets) {
      if (preset.id == clean) return preset;
    }
    throw ArgumentError.value(id, 'provider', 'Unsupported AI provider.');
  }

  static bool isValidModel(String raw) {
    final clean = raw.trim();
    return clean.isNotEmpty && clean.length <= 128 && !clean.contains('..') && _modelRx.hasMatch(clean);
  }

  /// Detects a provider ID strictly from unambiguous API key prefixes.
  /// Returns `null` for plain `sk-` keys (ambiguous between OpenAI/DeepSeek) or unknown formats.
  static String? detectProviderFromApiKey(String rawKey) {
    final key = rawKey.trim();
    if (key.length < 8) return null;
    if (key.startsWith('gsk_')) return 'groq';
    if (key.startsWith('xai-')) return 'xai';
    if (key.startsWith('sk-or-')) return 'openrouter';
    if (key.startsWith('AIza')) return 'gemini';
    if (key.startsWith('sk-proj-')) return 'openai';
    return null;
  }

  static String validateModel(String raw) {
    final clean = raw.trim();
    if (!isValidModel(clean)) {
      throw ArgumentError.value(raw, 'model', 'Invalid AI model identifier.');
    }
    return clean;
  }

  /// Synchronously validates custom HTTPS endpoint syntax (blocks HTTP, userInfo, IP literals, local hosts).
  static Uri? validateCustomEndpointSyntax(String rawUrl) {
    final trimmed = rawUrl.trim();
    if (trimmed.isEmpty || trimmed.contains('\x00') || trimmed.length > 512) return null;
    final uri = Uri.tryParse(trimmed);
    if (uri == null || uri.scheme.toLowerCase() != 'https') return null;
    if (uri.userInfo.isNotEmpty || uri.hasFragment || uri.host.isEmpty) return null;
    final host = uri.host.toLowerCase().replaceAll(RegExp(r'\.+$'), '');
    if (host.isEmpty || host == 'localhost' || host.endsWith('.localhost') || host.endsWith('.local') || host.endsWith('.internal')) {
      return null;
    }
    if (host.contains(':') || _numericIpRx.hasMatch(host) || _shortIpv4Rx.hasMatch(host)) return null;
    if (InternetAddress.tryParse(host) != null) return null;
    return uri;
  }

  /// Resolves custom endpoint DNS and rejects private/loopback/link-local/CGNAT/multicast addresses.
  static Future<bool> isPublicEndpoint(
    Uri uri, {
    Future<List<InternetAddress>> Function(String host)? hostResolver,
  }) async {
    try {
      final resolver = hostResolver ?? InternetAddress.lookup;
      final addrs = await resolver(uri.host).timeout(const Duration(seconds: 4));
      if (addrs.isEmpty) return false;
      return addrs.every((a) => !_isNonPublicIp(a));
    } on Object {
      return false;
    }
  }

  static bool _isNonPublicIp(InternetAddress addr) {
    final raw = addr.rawAddress;
    if (addr.type == InternetAddressType.IPv4 && raw.length == 4) {
      final a = raw[0], b = raw[1];
      return a == 0 || a == 10 || a == 127 || (a == 100 && b >= 64 && b <= 127) ||
          (a == 169 && b == 254) || (a == 172 && b >= 16 && b <= 31) ||
          (a == 192 && b == 168) || a >= 224;
    }
    if (addr.type == InternetAddressType.IPv6 && raw.length == 16) {
      final isUnspecified = raw.every((x) => x == 0);
      final isLoopback = raw.take(15).every((x) => x == 0) && raw[15] == 1;
      final isUniqueLocal = (raw[0] & 0xfe) == 0xfc;
      final isLinkLocal = raw[0] == 0xfe && (raw[1] & 0xc0) == 0x80;
      final isMulticast = raw[0] == 0xff;
      final isV4Mapped = raw.take(10).every((x) => x == 0) && raw[10] == 0xff && raw[11] == 0xff;
      if (isV4Mapped) {
        final v4 = InternetAddress.fromRawAddress(raw.sublist(12, 16), type: InternetAddressType.IPv4);
        return _isNonPublicIp(v4);
      }
      return isUnspecified || isLoopback || isUniqueLocal || isLinkLocal || isMulticast;
    }
    return true;
  }
}
