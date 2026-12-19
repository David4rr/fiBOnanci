import 'dart:developer' as dev;
import 'dart:io';

import 'package:flutter/foundation.dart';

import '../native_bridge/security_bridge.dart';
import '../smart_input/ai_provider_catalog.dart';
import '../smart_input/cloud_voice_ai_provider.dart';
import '../smart_input/hybrid_smart_transaction_parser.dart';
import 'atomic_json_file.dart';

/// Persists cloud Tier-2 AI settings (provider, model, custom HTTPS endpoint,
/// and Keystore-encrypted API key). Seamlessly migrates legacy v1 files.
class VoiceAiSettingsStorage {
  static const _logName = 'fibonanci.storage.voice_ai';
  static const _fileName = 'voice_ai_settings.json';

  static bool _enabled = false;
  static String _provider = AiProviderCatalog.defaultProviderId;
  static String _model = '';
  static String _customEndpoint = '';
  static String _apiKey = '';
  static bool _loaded = false;
  static Future<void>? _inFlightLoad;
  static String? _lastError;
  static File? _customFile;
  static Future<String> Function(String)? _encryptOverride;
  static Future<String> Function(String)? _decryptOverride;

  @visibleForTesting
  static void resetForTest({
    File? customFile,
    Future<String> Function(String)? encryptOverride,
    Future<String> Function(String)? decryptOverride,
  }) {
    _customFile = customFile;
    _encryptOverride = encryptOverride;
    _decryptOverride = decryptOverride;
    _loaded = false;
    _inFlightLoad = null;
    _lastError = null;
    _enabled = false;
    _provider = AiProviderCatalog.defaultProviderId;
    _model = '';
    _customEndpoint = '';
    _apiKey = '';
    HybridSmartTransactionParser.setConfiguredAiProvider(null);
  }

  static bool get isEnabled => _enabled;
  static String get provider => _provider;
  static AiProviderPreset get activePreset => AiProviderCatalog.byId(_provider);
  static String get model => _model;
  static String get effectiveModel => _model.trim().isNotEmpty ? _model.trim() : activePreset.defaultModel;
  static String get customEndpoint => _customEndpoint;
  static String get effectiveEndpoint => activePreset.requiresCustomEndpoint ? _customEndpoint.trim() : activePreset.endpointUrl;
  static String get apiKey => _apiKey;
  static String? get lastError => _lastError;

  static bool get isConfigurationComplete =>
      _apiKey.trim().isNotEmpty &&
      AiProviderCatalog.isValidModel(effectiveModel) &&
      (!activePreset.requiresCustomEndpoint || AiProviderCatalog.validateCustomEndpointSyntax(_customEndpoint) != null);

  static bool get isActive => _enabled && isConfigurationComplete;

  static Future<String> _encrypt(String text) => (_encryptOverride ?? SecurityBridge.encryptSecret)(text);
  static Future<String> _decrypt(String payload) => (_decryptOverride ?? SecurityBridge.decryptSecret)(payload);

  static Future<void> load() {
    if (_loaded) return Future<void>.value();
    final active = _inFlightLoad;
    if (active != null) return active;
    final future = _loadInternal();
    _inFlightLoad = future;
    future.whenComplete(() {
      if (identical(_inFlightLoad, future)) _inFlightLoad = null;
    });
    return future;
  }

  static ({String provider, bool migrate, bool forceDisable}) _resolveProvider(Map<String, dynamic> map) {
    final rawProvider = map['provider'];
    if (rawProvider is String && rawProvider.isNotEmpty) {
      if (!AiProviderCatalog.validIds.contains(rawProvider)) throw const FormatException('Invalid AI provider.');
      return (provider: rawProvider, migrate: false, forceDisable: false);
    }
    final rawLegacyMode = map['mode'];
    if (rawLegacyMode is String) {
      if (rawLegacyMode != 'local' && rawLegacyMode != 'api') throw const FormatException('Invalid legacy mode.');
      return (provider: AiProviderCatalog.defaultProviderId, migrate: true, forceDisable: rawLegacyMode == 'local');
    }
    return (provider: AiProviderCatalog.defaultProviderId, migrate: false, forceDisable: false);
  }

  static Future<void> _loadInternal() async {
    try {
      final file = await AtomicJsonFile.resolveAppDocFile(_fileName, customFile: _customFile);
      final map = file == null ? null : await AtomicJsonFile.readJsonMap(file);
      if (file != null && map != null) {
        final rawEnabled = map['enabled'];
        if (rawEnabled != null && rawEnabled is! bool) throw const FormatException('Invalid enabled flag.');
        final resolved = _resolveProvider(map);
        final keyResult = await _readAndFlagKey(map);
        final rawModel = map['model'];
        if (rawModel != null && rawModel is! String) throw const FormatException('Invalid model entry.');
        final cleanModel = (rawModel as String? ?? '').trim();
        if (cleanModel.isNotEmpty && !AiProviderCatalog.isValidModel(cleanModel)) {
          throw const FormatException('Invalid stored AI model identifier.');
        }
        final rawEndpoint = map['custom_endpoint'];
        if (rawEndpoint != null && rawEndpoint is! String) throw const FormatException('Invalid custom_endpoint entry.');
        final cleanEndpoint = (rawEndpoint as String? ?? '').trim();
        if (resolved.provider == 'custom' && cleanEndpoint.isNotEmpty && AiProviderCatalog.validateCustomEndpointSyntax(cleanEndpoint) == null) {
          throw const FormatException('Invalid stored custom endpoint.');
        }
        final nextEnabled = resolved.forceDisable ? false : rawEnabled == true;
        if (resolved.migrate || keyResult.migrate) {
          await _writePayload(file, nextEnabled, resolved.provider, cleanModel, cleanEndpoint, keyResult.key);
        }
        _applyState(nextEnabled, resolved.provider, cleanModel, cleanEndpoint, keyResult.key);
      } else {
        _syncProvider();
      }
      _lastError = null;
      _loaded = true;
    } on Object catch (e, st) {
      _enabled = false;
      _apiKey = '';
      _lastError = e.runtimeType.toString();
      _syncProvider();
      dev.log('Voice AI settings load failed: ${e.runtimeType}', name: _logName, error: e, stackTrace: st);
    }
  }

  static Future<({String key, bool migrate})> _readAndFlagKey(Map<String, dynamic> map) async {
    final rawEnc = map['api_key_enc'];
    final rawLegacy = map['api_key'];
    if (rawEnc is String && rawEnc.isNotEmpty) return (key: (await _decrypt(rawEnc)).trim(), migrate: rawLegacy != null);
    if (rawLegacy is String && rawLegacy.trim().isNotEmpty) return (key: rawLegacy.trim(), migrate: true);
    if (rawEnc != null && rawEnc != '') throw const FormatException('Invalid encrypted API key entry.');
    return (key: '', migrate: false);
  }

  static Future<void> _writePayload(
    File file, bool enabled, String provider, String model, String customEndpoint, String key,
  ) async {
    await AtomicJsonFile.writeJsonAtomic(file, <String, dynamic>{
      'enabled': enabled,
      'provider': provider,
      if (model.isNotEmpty) 'model': model,
      if (customEndpoint.isNotEmpty) 'custom_endpoint': customEndpoint,
      if (key.isNotEmpty) 'api_key_enc': await _encrypt(key),
    });
  }

  static Future<void> save({
    required bool enabled,
    String? provider,
    String? model,
    String? apiKey,
    String? customEndpoint,
  }) async {
    final nextProvider = (provider ?? _provider).trim().toLowerCase();
    if (!AiProviderCatalog.validIds.contains(nextProvider)) {
      throw ArgumentError.value(provider, 'provider', 'Unsupported AI provider.');
    }
    final nextModel = (model ?? _model).trim();
    if (nextModel.isNotEmpty) AiProviderCatalog.validateModel(nextModel);
    final nextEndpoint = (customEndpoint ?? _customEndpoint).trim();
    if (nextProvider == 'custom' && nextEndpoint.isNotEmpty && AiProviderCatalog.validateCustomEndpointSyntax(nextEndpoint) == null) {
      throw ArgumentError.value(customEndpoint, 'customEndpoint', 'Custom endpoint must be a valid public HTTPS URL.');
    }
    final nextKey = apiKey != null ? apiKey.trim() : _apiKey;
    final file = await AtomicJsonFile.resolveAppDocFile(_fileName, customFile: _customFile);
    if (file != null) await _writePayload(file, enabled, nextProvider, nextModel, nextEndpoint, nextKey);
    _applyState(enabled, nextProvider, nextModel, nextEndpoint, nextKey);
    _lastError = null;
    _loaded = true;
  }

  static void _applyState(bool enabled, String provider, String model, String customEndpoint, String key) {
    _enabled = enabled;
    _provider = provider;
    _model = model;
    _customEndpoint = customEndpoint;
    _apiKey = key;
    _syncProvider();
  }

  static void _syncProvider() {
    HybridSmartTransactionParser.setConfiguredAiProvider(
      !isActive ? null : CloudVoiceAiProvider(providerId: _provider, apiKey: _apiKey, model: effectiveModel, customEndpoint: _customEndpoint),
    );
  }
}
