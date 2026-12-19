import 'dart:developer' as dev;
import 'dart:io';
import '../services/runtime_env.dart';

import 'package:flutter/foundation.dart';

import 'atomic_json_file.dart';

/// Persistent storage for profile-specific preferences (Safe-to-Spend wallets and cycle days).
class ProfilePreferencesStorage {
  static const _logName = 'fibonanci.storage.profile_prefs';
  static const _fileName = 'profile_preferences.json';

  static final Map<String, Set<String>?> _stsWallets = {};
  static final Map<String, int> _cycleDays = {};
  static final Map<String, String> _lastPocketSweepDates = {};
  static bool? _onboardingCompleted;
  static String _themeMode = 'system';
  static String _localeCode = 'id';
  static bool _isBalanceHidden = false;
  static bool _blurEffectsEnabled = false;
  static bool _autoUpdateCheck = true;
  static bool _isLoaded = false;
  static Future<void>? _inFlightLoad;
  static String? _lastError;
  static File? _customStorageFile;

  static bool _defaultOnboarding() => RuntimeEnv.isWebOrTest;

  /// Injectable resolver for default onboarding status when no explicit flag is stored.
  @visibleForTesting
  static bool Function() defaultOnboardingResolver = _defaultOnboarding;

  static String? get lastError => _lastError;

  @visibleForTesting
  static void setStorageFile(File? file) {
    _customStorageFile = file;
    _isLoaded = false;
    _inFlightLoad = null;
    _lastError = null;
    _stsWallets.clear();
    _cycleDays.clear();
    _lastPocketSweepDates.clear();
    _onboardingCompleted = null;
    _themeMode = 'system';
    _localeCode = 'id';
    _isBalanceHidden = false;
    _blurEffectsEnabled = false;
    _autoUpdateCheck = true;
  }

  @visibleForTesting
  static void resetForTest() {
    setStorageFile(null);
    defaultOnboardingResolver = _defaultOnboarding;
  }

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
      if (data != null) _applyLoadedMap(data);
      _lastError = null;
      _isLoaded = true;
    } on Object catch (e, st) {
      _lastError = e.runtimeType.toString();
      dev.log('Profile preferences load failed: ${e.runtimeType}', name: _logName, error: e, stackTrace: st);
    }
  }

  static void _applyLoadedMap(Map<String, dynamic> data) {
    if (data['cycle_days'] is Map) {
      _cycleDays
        ..clear()
        ..addEntries((data['cycle_days'] as Map)
            .entries
            .where((e) => e.value is int && (e.value as int) >= 1 && (e.value as int) <= 31)
            .map((e) => MapEntry(e.key.toString(), e.value as int)));
    }
    if (data['last_pocket_sweep_dates'] is Map) {
      _lastPocketSweepDates
        ..clear()
        ..addEntries((data['last_pocket_sweep_dates'] as Map)
            .entries
            .where((e) => e.value is String)
            .map((e) => MapEntry(e.key.toString(), e.value as String)));
    }
    if (data['safe_to_spend_wallets'] is Map) {
      _stsWallets.clear();
      (data['safe_to_spend_wallets'] as Map).forEach((k, v) {
        if (v is List) {
          _stsWallets[k.toString()] = v.map((e) => e.toString()).toSet();
        } else if (v == null) {
          _stsWallets[k.toString()] = null;
        }
      });
    }
    if (data['onboarding_completed'] is bool) _onboardingCompleted = data['onboarding_completed'] as bool;
    if (data['theme_mode'] is String) _themeMode = data['theme_mode'] as String;
    if (data['locale_code'] is String) _localeCode = data['locale_code'] as String;
    if (data['is_balance_hidden'] is bool) _isBalanceHidden = data['is_balance_hidden'] as bool;
    if (data['blur_effects_enabled'] is bool) _blurEffectsEnabled = data['blur_effects_enabled'] as bool;
    if (data['auto_update_check'] is bool) _autoUpdateCheck = data['auto_update_check'] as bool;
  }

  static Future<void> _saveToDisk() async {
    try {
      final file = await AtomicJsonFile.resolveAppDocFile(_fileName, customFile: _customStorageFile);
      if (file == null) return;
      await AtomicJsonFile.writeJsonAtomic(file, {
        'cycle_days': Map<String, int>.from(_cycleDays),
        'last_pocket_sweep_dates': Map<String, String>.from(_lastPocketSweepDates),
        'safe_to_spend_wallets': _stsWallets.map((k, v) => MapEntry(k, v?.toList())),
        if (_onboardingCompleted != null) 'onboarding_completed': _onboardingCompleted,
        'theme_mode': _themeMode,
        'locale_code': _localeCode,
        'is_balance_hidden': _isBalanceHidden,
        'blur_effects_enabled': _blurEffectsEnabled,
        'auto_update_check': _autoUpdateCheck,
      });
      _lastError = null;
    } on Object catch (e, st) {
      _lastError = e.runtimeType.toString();
      dev.log('Profile preferences save failed: ${e.runtimeType}', name: _logName, error: e, stackTrace: st);
      rethrow;
    }
  }

  static String getThemeMode() => _themeMode;
  static Future<void> setThemeMode(String mode) { _themeMode = mode; return _saveToDisk(); }
  static String getLocaleCode() => _localeCode;
  static Future<void> setLocaleCode(String code) { _localeCode = code; return _saveToDisk(); }
  static bool getIsBalanceHidden() => _isBalanceHidden;
  static Future<void> setIsBalanceHidden(bool hidden) { _isBalanceHidden = hidden; return _saveToDisk(); }
  static bool getBlurEffectsEnabled() => _blurEffectsEnabled;
  static Future<void> setBlurEffectsEnabled(bool enabled) { _blurEffectsEnabled = enabled; return _saveToDisk(); }
  static bool getAutoUpdateCheck() => _autoUpdateCheck;
  static Future<void> setAutoUpdateCheck(bool enabled) { _autoUpdateCheck = enabled; return _saveToDisk(); }
  static bool isOnboardingCompleted() => _onboardingCompleted ?? defaultOnboardingResolver();
  static Future<void> setOnboardingCompleted(bool value) { _onboardingCompleted = value; return _saveToDisk(); }

  static Set<String>? getSafeToSpendWallets(String profileId) {
    final wallets = _stsWallets[profileId];
    return wallets == null ? null : Set<String>.unmodifiable(wallets);
  }

  static Future<void> setSafeToSpendWallets(String profileId, Set<String>? wallets) {
    _stsWallets[profileId] = wallets == null ? null : Set<String>.from(wallets);
    return _saveToDisk();
  }

  static int getBudgetCycleDay(String profileId) => _cycleDays[profileId] ?? 1;
  static Future<void> setBudgetCycleDay(String profileId, int day) { _cycleDays[profileId] = day; return _saveToDisk(); }
  static String? getLastPocketSweepDate(String profileId) => _lastPocketSweepDates[profileId];
  static Future<void> setLastPocketSweepDate(String profileId, String dateStr) {
    _lastPocketSweepDates[profileId] = dateStr;
    return _saveToDisk();
  }

  static Future<void> removeProfile(String profileId) {
    _stsWallets.remove(profileId);
    _cycleDays.remove(profileId);
    _lastPocketSweepDates.remove(profileId);
    return _saveToDisk();
  }

  static Map<String, Set<String>?> getAllSafeToSpendWallets() => Map.unmodifiable(
        _stsWallets.map((k, v) => MapEntry(k, v == null ? null : Set<String>.unmodifiable(v))),
      );

  static Map<String, int> getAllBudgetCycleDays() => Map.unmodifiable(_cycleDays);
}
