import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// Lightweight persistent storage for profile-specific preferences such as
/// Safe-to-Spend operational wallet IDs and monthly budget cycle reset days.
class ProfilePreferencesStorage {
  static final Map<String, Set<String>?> _stsWallets = {};
  static final Map<String, int> _cycleDays = {};
  static final Map<String, String> _lastPocketSweepDates = {};
  static bool? _onboardingCompleted;
  static String _themeMode = 'system';
  static String _localeCode = 'id';
  static bool _isBalanceHidden = false;
  static bool _autoUpdateCheck = true;
  static bool _isLoaded = false;
  static File? _customStorageFile;

  @visibleForTesting
  static void setStorageFile(File? file) {
    _customStorageFile = file;
    _isLoaded = false;
    _stsWallets.clear();
    _cycleDays.clear();
    _lastPocketSweepDates.clear();
    _onboardingCompleted = null;
    _themeMode = 'system';
    _localeCode = 'id';
    _isBalanceHidden = false;
    _autoUpdateCheck = true;
  }

  @visibleForTesting
  static void resetForTest() {
    _customStorageFile = null;
    _isLoaded = false;
    _stsWallets.clear();
    _cycleDays.clear();
    _lastPocketSweepDates.clear();
    _onboardingCompleted = null;
    _themeMode = 'system';
    _localeCode = 'id';
    _isBalanceHidden = false;
    _autoUpdateCheck = true;
  }

  static Future<File?> _resolveFile() async {
    if (_customStorageFile != null) return _customStorageFile;
    if (kIsWeb || Platform.environment.containsKey('FLUTTER_TEST')) return null;
    try {
      final dir = await getApplicationDocumentsDirectory();
      return File(p.join(dir.path, 'profile_preferences.json'));
    } catch (_) {
      return null;
    }
  }

  static Future<void> load() async {
    if (_isLoaded && _customStorageFile == null) return;
    try {
      final file = await _resolveFile();
      if (file != null && await file.exists()) {
        final content = await file.readAsString();
        if (content.trim().isNotEmpty) {
          final Map<String, dynamic> data = jsonDecode(content);
          if (data['cycle_days'] is Map) {
            _cycleDays.clear();
            (data['cycle_days'] as Map).forEach((k, v) {
              if (v is int) _cycleDays[k.toString()] = v;
            });
          }
          if (data['last_pocket_sweep_dates'] is Map) {
            _lastPocketSweepDates.clear();
            (data['last_pocket_sweep_dates'] as Map).forEach((k, v) {
              if (v is String) _lastPocketSweepDates[k.toString()] = v;
            });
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
          if (data['onboarding_completed'] is bool) {
            _onboardingCompleted = data['onboarding_completed'] as bool;
          }
          if (data['theme_mode'] is String) {
            _themeMode = data['theme_mode'] as String;
          }
          if (data['locale_code'] is String) {
            _localeCode = data['locale_code'] as String;
          }
          if (data['is_balance_hidden'] is bool) {
            _isBalanceHidden = data['is_balance_hidden'] as bool;
          }
          if (data['auto_update_check'] is bool) {
            _autoUpdateCheck = data['auto_update_check'] as bool;
          }
        }
      }
      _isLoaded = true;
    } catch (_) {}
  }

  static Future<void> _saveToDisk() async {
    try {
      final file = await _resolveFile();
      if (file == null) return;
      final Map<String, dynamic> data = {
        'cycle_days': _cycleDays,
        'last_pocket_sweep_dates': _lastPocketSweepDates,
        'safe_to_spend_wallets': _stsWallets.map((k, v) => MapEntry(k, v?.toList())),
        'onboarding_completed': _onboardingCompleted ?? (kIsWeb || Platform.environment.containsKey('FLUTTER_TEST')),
        'theme_mode': _themeMode,
        'locale_code': _localeCode,
        'is_balance_hidden': _isBalanceHidden,
        'auto_update_check': _autoUpdateCheck,
      };
      await file.writeAsString(jsonEncode(data), flush: true);
    } catch (_) {}
  }

  static String getThemeMode() => _themeMode;

  static Future<void> setThemeMode(String mode) async {
    _themeMode = mode;
    await _saveToDisk();
  }

  static String getLocaleCode() => _localeCode;

  static Future<void> setLocaleCode(String code) async {
    _localeCode = code;
    await _saveToDisk();
  }

  static bool getIsBalanceHidden() => _isBalanceHidden;

  static Future<void> setIsBalanceHidden(bool hidden) async {
    _isBalanceHidden = hidden;
    await _saveToDisk();
  }

  static bool getAutoUpdateCheck() => _autoUpdateCheck;

  static Future<void> setAutoUpdateCheck(bool enabled) async {
    _autoUpdateCheck = enabled;
    await _saveToDisk();
  }

  static bool isOnboardingCompleted() {
    if (_onboardingCompleted != null) return _onboardingCompleted!;
    if (kIsWeb || Platform.environment.containsKey('FLUTTER_TEST')) return true;
    return false;
  }

  static Future<void> setOnboardingCompleted(bool value) async {
    _onboardingCompleted = value;
    await _saveToDisk();
  }

  static Set<String>? getSafeToSpendWallets(String profileId) {
    return _stsWallets[profileId];
  }

  static Future<void> setSafeToSpendWallets(String profileId, Set<String>? wallets) async {
    _stsWallets[profileId] = wallets;
    await _saveToDisk();
  }
  static int getBudgetCycleDay(String profileId) => _cycleDays[profileId] ?? 1;
  static Future<void> setBudgetCycleDay(String profileId, int day) async {
    _cycleDays[profileId] = day;
    await _saveToDisk();
  }
  static String? getLastPocketSweepDate(String profileId) => _lastPocketSweepDates[profileId];
  static Future<void> setLastPocketSweepDate(String profileId, String dateStr) async {
    _lastPocketSweepDates[profileId] = dateStr;
    await _saveToDisk();
  }

  static Future<void> removeProfile(String profileId) async {
    _stsWallets.remove(profileId);
    _cycleDays.remove(profileId);
    _lastPocketSweepDates.remove(profileId);
    await _saveToDisk();
  }

  static Map<String, Set<String>?> getAllSafeToSpendWallets() => Map.unmodifiable(_stsWallets);
  static Map<String, int> getAllBudgetCycleDays() => Map.unmodifiable(_cycleDays);
}
