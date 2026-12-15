import 'dart:developer' as dev;
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

class SecurityVaultException implements Exception {
  final String code;
  final String message;

  const SecurityVaultException(this.code, this.message);

  @override
  String toString() => 'SecurityVaultException($code): $message';
}

class SecuritySettingsData {
  final bool biometricLockEnabled;
  final bool privacyScreenEnabled;
  final bool isDeviceSecure;

  const SecuritySettingsData({
    this.biometricLockEnabled = false,
    this.privacyScreenEnabled = false,
    this.isDeviceSecure = false,
  });
}

/// Fail-closed platform bridge to Android Keystore, BiometricPrompt, and FLAG_SECURE.
class SecurityBridge {
  SecurityBridge._();

  static const _logName = 'fibonanci.security.bridge';
  static const _channel = MethodChannel('com.fibonanci.app/notification_service');
  static final _hexKeyRx = RegExp(r'^[0-9a-fA-F]{64}$');

  static bool? _androidOverrideForTest;
  static bool get isAndroidPlatform => _androidOverrideForTest ?? (!kIsWeb && Platform.isAndroid);
  static bool get _isAndroid => isAndroidPlatform;

  @visibleForTesting
  static void setAndroidOverrideForTest(bool? value) => _androidOverrideForTest = value;

  /// Retrieves the verified 256-bit hex database encryption key with zero hardcoded fallback.
  static Future<String> getDatabaseEncryptionKey() async {
    try {
      final key = await _channel.invokeMethod<String>('getDatabaseEncryptionKey');
      if (key == null || !_hexKeyRx.hasMatch(key)) {
        throw const SecurityVaultException('invalid_key', 'Encryption key is missing or malformed.');
      }
      return key;
    } on SecurityVaultException {
      rethrow;
    } on PlatformException catch (e, st) {
      dev.log('getDatabaseEncryptionKey failed: ${e.code}', name: _logName, error: e, stackTrace: st);
      throw SecurityVaultException(e.code, 'Failed to read database encryption key.');
    } on MissingPluginException catch (e, st) {
      dev.log('getDatabaseEncryptionKey plugin unavailable', name: _logName, error: e, stackTrace: st);
      throw const SecurityVaultException('plugin_unavailable', 'Native security vault is unavailable.');
    }
  }

  /// Encrypts a sensitive string via Android Keystore AES-256-GCM (fail-closed).
  static Future<String> encryptSecret(String plaintext) async {
    if (plaintext.isEmpty) {
      throw const SecurityVaultException('invalid_args', 'Secret plaintext must not be empty.');
    }
    return _invokeSecretTransform('encryptSecret', {'text': plaintext});
  }

  /// Decrypts an Android Keystore AES-256-GCM (`ENC_V1:`) payload (fail-closed).
  static Future<String> decryptSecret(String payload) async {
    if (payload.isEmpty) {
      throw const SecurityVaultException('invalid_args', 'Encrypted payload must not be empty.');
    }
    return _invokeSecretTransform('decryptSecret', {'payload': payload});
  }

  static Future<String> _invokeSecretTransform(String method, Map<String, String> args) async {
    try {
      final out = await _channel.invokeMethod<String>(method, args);
      if (out == null || out.isEmpty) {
        throw SecurityVaultException('empty_output', 'Vault returned empty output for $method.');
      }
      return out;
    } on SecurityVaultException {
      rethrow;
    } on PlatformException catch (e, st) {
      dev.log('$method failed: ${e.code}', name: _logName, error: e, stackTrace: st);
      throw SecurityVaultException(e.code, 'Vault operation $method failed.');
    } on MissingPluginException catch (e, st) {
      dev.log('$method plugin unavailable', name: _logName, error: e, stackTrace: st);
      throw const SecurityVaultException('plugin_unavailable', 'Native security vault is unavailable.');
    }
  }

  /// Reads verified native security settings; fails closed via [SecurityVaultException] on Android
  /// or whenever an error/malformed payload is returned on any host.
  static Future<SecuritySettingsData> getSecuritySettings() async {
    try {
      final map = await _channel.invokeMapMethod<String, dynamic>('getSecuritySettings');
      if (map == null) {
        if (_isAndroid) {
          throw const SecurityVaultException('empty_settings', 'Native security settings returned null.');
        }
        return const SecuritySettingsData();
      }
      if (map['biometricLockEnabled'] is! bool ||
          map['privacyScreenEnabled'] is! bool ||
          map['isDeviceSecure'] is! bool) {
        throw const SecurityVaultException('invalid_settings', 'Malformed security settings payload.');
      }
      return SecuritySettingsData(
        biometricLockEnabled: map['biometricLockEnabled'] as bool,
        privacyScreenEnabled: map['privacyScreenEnabled'] as bool,
        isDeviceSecure: map['isDeviceSecure'] as bool,
      );
    } on SecurityVaultException {
      rethrow;
    } on PlatformException catch (e, st) {
      dev.log('getSecuritySettings failed: ${e.code}', name: _logName, error: e, stackTrace: st);
      throw SecurityVaultException(e.code, 'Failed to read device security settings.');
    } on MissingPluginException catch (e, st) {
      if (_isAndroid) {
        dev.log('getSecuritySettings plugin missing on Android', name: _logName, error: e, stackTrace: st);
        throw const SecurityVaultException('plugin_unavailable', 'Native security vault is unavailable.');
      }
      return const SecuritySettingsData();
    }
  }

  static Future<void> setBiometricLockEnabled(bool enabled) =>
      _setBoolFlag('setBiometricLockEnabled', enabled);

  static Future<void> setPrivacyScreenEnabled(bool enabled) =>
      _setBoolFlag('setPrivacyScreenEnabled', enabled);

  static Future<void> _setBoolFlag(String method, bool enabled) async {
    try {
      final ok = await _channel.invokeMethod<bool>(method, {'enabled': enabled});
      if (ok != true) {
        throw SecurityVaultException('persist_failed', 'Failed to persist $method.');
      }
    } on SecurityVaultException {
      rethrow;
    } on PlatformException catch (e, st) {
      dev.log('$method failed: ${e.code}', name: _logName, error: e, stackTrace: st);
      throw SecurityVaultException(e.code, 'Failed to update security setting.');
    } on MissingPluginException catch (e, st) {
      dev.log('$method plugin unavailable', name: _logName, error: e, stackTrace: st);
      throw const SecurityVaultException('plugin_unavailable', 'Native security vault is unavailable.');
    }
  }

  /// Authenticates via strong biometrics or device credentials. Always fails closed (`false`).
  static Future<bool> authenticateBiometric({
    String reason = 'Verifikasi identitas untuk membuka fiBOnanci',
  }) async {
    try {
      final ok = await _channel.invokeMethod<bool>('authenticateBiometric', {'reason': reason});
      return ok == true;
    } on PlatformException catch (e, st) {
      dev.log('authenticateBiometric failed: ${e.code}', name: _logName, error: e, stackTrace: st);
      return false;
    } on MissingPluginException catch (e, st) {
      dev.log('authenticateBiometric plugin unavailable', name: _logName, error: e, stackTrace: st);
      return false;
    }
  }
}
