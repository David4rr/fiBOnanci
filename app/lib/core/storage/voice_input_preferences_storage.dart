import 'dart:developer' as dev;
import 'dart:io';

import 'package:flutter/foundation.dart';

import 'atomic_json_file.dart';

/// Persistent per-profile preferences for Voice quick-input (explicit default wallet).
/// Never auto-guesses a fallback wallet; unset or missing IDs resolve to `null`.
class VoiceInputPreferencesStorage {
  static const _logName = 'fibonanci.storage.voice_prefs';
  static const _fileName = 'voice_input_preferences.json';

  static final Map<String, String> _defaultWallets = {};
  static bool _isLoaded = false;
  static Future<void>? _inFlightLoad;
  static String? _lastError;
  static File? _customStorageFile;

  static String? get lastError => _lastError;

  @visibleForTesting
  static void setStorageFile(File? file) {
    _customStorageFile = file;
    _isLoaded = false;
    _inFlightLoad = null;
    _lastError = null;
    _defaultWallets.clear();
  }

  @visibleForTesting
  static void resetForTest() => setStorageFile(null);

  static Future<void> load() {
    if (_isLoaded) return Future<void>.value();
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
      final file = await AtomicJsonFile.resolveAppDocFile(_fileName, customFile: _customStorageFile);
      final data = file == null ? null : await AtomicJsonFile.readJsonMap(file);
      if (data != null && data['default_wallet_ids'] is Map) {
        _defaultWallets
          ..clear()
          ..addEntries((data['default_wallet_ids'] as Map)
              .entries
              .where((e) => e.value is String && (e.value as String).trim().isNotEmpty)
              .map((e) => MapEntry(e.key.toString(), (e.value as String).trim())));
      }
      _lastError = null;
      _isLoaded = true;
    } on Object catch (e, st) {
      _lastError = e.runtimeType.toString();
      dev.log('Voice prefs load failed: ${e.runtimeType}', name: _logName, error: e, stackTrace: st);
    }
  }

  static String? getDefaultWalletId(String profileId) {
    final id = _defaultWallets[profileId];
    return (id != null && id.isNotEmpty) ? id : null;
  }

  static Future<void> setDefaultWalletId(String profileId, String? walletId) async {
    final trimmed = walletId?.trim();
    if (trimmed == null || trimmed.isEmpty) {
      _defaultWallets.remove(profileId);
    } else {
      _defaultWallets[profileId] = trimmed;
    }
    try {
      final file = await AtomicJsonFile.resolveAppDocFile(_fileName, customFile: _customStorageFile);
      if (file == null) return;
      await AtomicJsonFile.writeJsonAtomic(file, {
        'default_wallet_ids': Map<String, String>.from(_defaultWallets),
      });
      _lastError = null;
    } on Object catch (e, st) {
      _lastError = e.runtimeType.toString();
      dev.log('Voice prefs save failed: ${e.runtimeType}', name: _logName, error: e, stackTrace: st);
      rethrow;
    }
  }
}
