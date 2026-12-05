import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../smart_input/hybrid_smart_transaction_parser.dart';
import '../smart_input/local_llm_voice_ai_provider.dart';

/// Persists Tier-2 Voice AI settings (Local LLM model path or Gemini Flash API Key).
class VoiceAiSettingsStorage {
  static bool _enabled = false;
  static String _mode = 'local'; // 'local' | 'api'
  static String _apiKey = '';
  static String _localModelPath = '';
  static bool _loaded = false;
  static File? _customFile;

  @visibleForTesting
  static void resetForTest({File? customFile}) {
    _customFile = customFile;
    _loaded = false;
    _enabled = false;
    _mode = 'local';
    _apiKey = '';
    _localModelPath = '';
    HybridSmartTransactionParser.configuredAiProvider = null;
  }

  static bool get isEnabled => _enabled;
  static String get mode => _mode;
  static String get apiKey => _apiKey;
  static String get localModelPath => _localModelPath;

  static bool get isActive {
    if (!_enabled) return false;
    if (_mode == 'local') {
      return _localModelPath.trim().isNotEmpty && File(_localModelPath).existsSync();
    }
    return _apiKey.trim().isNotEmpty;
  }

  static Future<File?> _resolveFile() async {
    if (_customFile != null) return _customFile;
    if (kIsWeb || Platform.environment.containsKey('FLUTTER_TEST')) return null;
    try {
      final dir = await getApplicationDocumentsDirectory();
      return File(p.join(dir.path, 'voice_ai_settings.json'));
    } catch (_) {
      return null;
    }
  }

  static Future<void> load() async {
    if (_loaded && _customFile == null) return;
    try {
      final file = await _resolveFile();
      if (file != null && await file.exists()) {
        final raw = await file.readAsString();
        if (raw.trim().isNotEmpty) {
          final map = jsonDecode(raw) as Map<String, dynamic>;
          _enabled = map['enabled'] == true;
          _mode = map['mode'] == 'api' ? 'api' : 'local';
          _apiKey = (map['api_key'] ?? '').toString().trim();
          _localModelPath = (map['local_model_path'] ?? '').toString().trim();
        }
      }
      _syncProvider();
      _loaded = true;
    } catch (_) {}
  }

  static Future<void> save({
    required bool enabled,
    required String mode,
    String? apiKey,
    String? localModelPath,
  }) async {
    _enabled = enabled;
    _mode = mode == 'api' ? 'api' : 'local';
    if (apiKey != null) _apiKey = apiKey.trim();
    if (localModelPath != null) _localModelPath = localModelPath.trim();
    _syncProvider();
    try {
      final file = await _resolveFile();
      if (file == null) return;
      await file.writeAsString(
        jsonEncode({
          'enabled': _enabled,
          'mode': _mode,
          'api_key': _apiKey,
          'local_model_path': _localModelPath,
        }),
        flush: true,
      );
    } catch (_) {}
  }

  static void _syncProvider() {
    if (!isActive) {
      HybridSmartTransactionParser.configuredAiProvider = null;
      return;
    }
    HybridSmartTransactionParser.configuredAiProvider = _mode == 'local'
        ? LocalLlmVoiceAiProvider(modelPath: _localModelPath)
        : GeminiVoiceAiProvider(apiKey: _apiKey);
  }
}
