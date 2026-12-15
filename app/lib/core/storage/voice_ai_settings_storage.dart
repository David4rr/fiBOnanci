import 'dart:developer' as dev;
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../native_bridge/security_bridge.dart';
import '../smart_input/hybrid_smart_transaction_parser.dart';
import '../smart_input/local_llm_voice_ai_provider.dart';
import 'atomic_json_file.dart';

/// Persists Tier-2 Voice AI settings with encrypted API-key storage and validated model paths.
class VoiceAiSettingsStorage {
  static const _logName = 'fibonanci.storage.voice_ai';
  static const _fileName = 'voice_ai_settings.json';
  static const Set<String> validModes = {'local', 'api'};

  static bool _enabled = false;
  static String _mode = 'local';
  static String _apiKey = '';
  static String _localModelPath = '';
  static bool _localModelExists = false;
  static bool _loaded = false;
  static Future<void>? _inFlightLoad;
  static String? _lastError;
  static File? _customFile;
  static Future<String> Function(String)? _encryptOverride;
  static Future<String> Function(String)? _decryptOverride;
  static Directory? _allowedModelDirOverride;

  @visibleForTesting
  static void resetForTest({
    File? customFile,
    Future<String> Function(String)? encryptOverride,
    Future<String> Function(String)? decryptOverride,
    Directory? allowedModelDirOverride,
  }) {
    _customFile = customFile;
    _encryptOverride = encryptOverride;
    _decryptOverride = decryptOverride;
    _allowedModelDirOverride = allowedModelDirOverride;
    _loaded = false;
    _inFlightLoad = null;
    _lastError = null;
    _enabled = false;
    _mode = 'local';
    _apiKey = '';
    _localModelPath = '';
    _localModelExists = false;
    HybridSmartTransactionParser.setConfiguredAiProvider(null);
  }

  static bool get isEnabled => _enabled;
  static String get mode => _mode;
  static String get apiKey => _apiKey;
  static String get localModelPath => _localModelPath;
  static bool get localModelExists => _localModelExists;
  static String? get lastError => _lastError;
  static bool get isActive =>
      _enabled && (_mode == 'local' ? _localModelPath.isNotEmpty && _localModelExists : _apiKey.isNotEmpty);

  static Future<String> _encrypt(String text) => (_encryptOverride ?? SecurityBridge.encryptSecret)(text);
  static Future<String> _decrypt(String payload) => (_decryptOverride ?? SecurityBridge.decryptSecret)(payload);

  static Future<Directory?> _resolveAllowedModelDir() async {
    if (_allowedModelDirOverride != null) return _allowedModelDirOverride;
    if (AtomicJsonFile.isDiskIoDisabled) return null;
    return Directory(p.join((await getApplicationDocumentsDirectory()).path, 'llm_models'));
  }

  static Future<({String path, bool exists})> _validateModelPath(String rawPath) async {
    final trimmed = rawPath.trim();
    if (trimmed.isEmpty) return (path: '', exists: false);
    if (trimmed.contains('\x00') || !p.isAbsolute(trimmed)) {
      throw ArgumentError('Local model path must be an absolute path without null bytes.');
    }
    final type = await FileSystemEntity.type(trimmed, followLinks: false);
    if (type == FileSystemEntityType.link) throw ArgumentError('Symbolic link model paths are not permitted.');
    final exists = type == FileSystemEntityType.file;
    final allowedDir = await _resolveAllowedModelDir();
    final file = File(trimmed);
    if (allowedDir == null) return (path: p.normalize(file.absolute.path), exists: exists);
    final canonBase = await allowedDir.exists()
        ? await allowedDir.resolveSymbolicLinks()
        : p.normalize(allowedDir.absolute.path);
    final candidate = exists ? await file.resolveSymbolicLinks() : p.normalize(file.absolute.path);
    if (!p.isWithin(canonBase, candidate)) {
      throw ArgumentError('Local model path must reside inside the app models directory.');
    }
    return (path: candidate, exists: exists);
  }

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

  static Future<void> _loadInternal() async {
    try {
      final file = await AtomicJsonFile.resolveAppDocFile(_fileName, customFile: _customFile);
      final map = file == null ? null : await AtomicJsonFile.readJsonMap(file);
      if (file != null && map != null) {
        final rawEnabled = map['enabled'];
        final rawMode = map['mode'];
        if (rawEnabled != null && rawEnabled is! bool) throw const FormatException('Invalid enabled flag.');
        if (rawMode is! String || !validModes.contains(rawMode)) throw const FormatException('Invalid Voice AI mode.');
        final keyResult = await _readAndFlagKey(map);
        final rawModel = map['local_model_path'];
        if (rawModel != null && rawModel is! String) throw const FormatException('Invalid local_model_path entry.');
        final modelCheck = await _validateModelPath(rawModel as String? ?? '');
        if (keyResult.migrate) {
          await _writePayload(file, rawEnabled == true, rawMode, keyResult.key, modelCheck.path);
        }
        _applyState(rawEnabled == true, rawMode, keyResult.key, modelCheck.path, modelCheck.exists);
      } else {
        _syncProvider();
      }
      _lastError = null;
      _loaded = true;
    } on Object catch (e, st) {
      _enabled = false;
      _apiKey = '';
      _localModelExists = false;
      _lastError = e.runtimeType.toString();
      _syncProvider();
      dev.log('Voice AI settings load failed: ${e.runtimeType}', name: _logName, error: e, stackTrace: st);
    }
  }

  static Future<({String key, bool migrate})> _readAndFlagKey(Map<String, dynamic> map) async {
    final rawEnc = map['api_key_enc'];
    final rawLegacy = map['api_key'];
    if (rawEnc is String && rawEnc.isNotEmpty) {
      return (key: (await _decrypt(rawEnc)).trim(), migrate: rawLegacy != null);
    }
    if (rawLegacy is String && rawLegacy.trim().isNotEmpty) {
      return (key: rawLegacy.trim(), migrate: true);
    }
    if (rawEnc != null && rawEnc != '') throw const FormatException('Invalid encrypted API key entry.');
    return (key: '', migrate: false);
  }

  static Future<void> _writePayload(File file, bool enabled, String mode, String key, String modelPath) async {
    final payload = <String, dynamic>{
      'enabled': enabled,
      'mode': mode,
      'local_model_path': modelPath,
      if (key.isNotEmpty) 'api_key_enc': await _encrypt(key),
    };
    await AtomicJsonFile.writeJsonAtomic(file, payload);
  }

  static Future<void> save({
    required bool enabled,
    required String mode,
    String? apiKey,
    String? localModelPath,
  }) async {
    if (!validModes.contains(mode)) throw ArgumentError.value(mode, 'mode', 'Expected "local" or "api".');
    final nextKey = apiKey != null ? apiKey.trim() : _apiKey;
    final modelCheck = await _validateModelPath(localModelPath ?? _localModelPath);
    final file = await AtomicJsonFile.resolveAppDocFile(_fileName, customFile: _customFile);
    if (file != null) await _writePayload(file, enabled, mode, nextKey, modelCheck.path);
    _applyState(enabled, mode, nextKey, modelCheck.path, modelCheck.exists);
    _lastError = null;
    _loaded = true;
  }

  static void _applyState(bool enabled, String mode, String key, String modelPath, bool exists) {
    _enabled = enabled;
    _mode = mode;
    _apiKey = key;
    _localModelPath = modelPath;
    _localModelExists = exists;
    _syncProvider();
  }

  static void _syncProvider() {
    HybridSmartTransactionParser.setConfiguredAiProvider(
      !isActive
          ? null
          : (_mode == 'local' ? LocalLlmVoiceAiProvider(modelPath: _localModelPath) : GeminiVoiceAiProvider(apiKey: _apiKey)),
    );
  }
}
