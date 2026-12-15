import 'dart:developer' as dev;
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'smart_transaction_draft.dart';

/// Platform bridge for 100% on-device offline Voice Speech-to-Text and
/// Photo Receipt/Transfer Proof OCR via Android SpeechRecognizer & Google ML Kit.
class SmartInputBridge {
  static const _logName = 'fibonanci.smart_input.bridge';
  static const MethodChannel _channel = MethodChannel('com.fibonanci.app/smart_input');
  static final ImagePicker _picker = ImagePicker();

  static Future<String?> Function()? _testVoiceOverride;
  static Future<String?> Function(SmartInputSource source)? _testPhotoOcrOverride;

  /// Safe read-only checks for production UI dispatch without exposing test hooks.
  static bool get hasVoiceOverride => _testVoiceOverride != null;
  static bool get hasPhotoOcrOverride => _testPhotoOcrOverride != null;
  static Future<String?> invokeVoiceOverride() =>
      _testVoiceOverride?.call() ?? Future<String?>.value(null);

  /// Injectable overrides for deterministic widget & integration testing.
  @visibleForTesting
  static set testVoiceOverride(Future<String?> Function()? value) =>
      _testVoiceOverride = value;

  @visibleForTesting
  static set testPhotoOcrOverride(Future<String?> Function(SmartInputSource source)? value) =>
      _testPhotoOcrOverride = value;

  @visibleForTesting
  static void resetForTest() {
    _testVoiceOverride = null;
    _testPhotoOcrOverride = null;
    _speechListener = null;
    _handlerRegistered = false;
  }

  static void Function(Map<String, dynamic> event)? _speechListener;
  static bool _handlerRegistered = false;

  static void _ensureHandler() {
    if (_handlerRegistered) return;
    _handlerRegistered = true;
    _channel.setMethodCallHandler((call) async {
      if (call.method == 'onSpeechEvent' && call.arguments is Map) {
        final map = Map<String, dynamic>.from(call.arguments as Map);
        _speechListener?.call(map);
      }
    });
  }

  static Future<String> startHeadlessListening({
    required void Function(Map<String, dynamic> event) onEvent,
    String locale = 'id-ID',
  }) async {
    final cleanLocale = locale.trim();
    if (cleanLocale.isEmpty) {
      throw ArgumentError.value(locale, 'locale', 'Locale must not be empty.');
    }
    _ensureHandler();
    _speechListener = onEvent;
    try {
      final status = await _channel.invokeMethod<String>('startListening', {'locale': cleanLocale});
      return status ?? 'UNAVAILABLE';
    } on PlatformException catch (e, st) {
      dev.log('startListening failed: ${e.code}', name: _logName, error: e, stackTrace: st);
      return e.code.isNotEmpty ? e.code : 'PLATFORM_ERROR';
    } on MissingPluginException {
      return 'MISSING_PLUGIN';
    }
  }

  static Future<void> stopHeadlessListening() async {
    try {
      await _channel.invokeMethod<void>('stopListening');
    } on PlatformException catch (e, st) {
      dev.log('stopListening failed: ${e.code}', name: _logName, error: e, stackTrace: st);
    } on MissingPluginException {
      return;
    }
  }

  static Future<void> cancelHeadlessListening() async {
    _speechListener = null;
    try {
      await _channel.invokeMethod<void>('cancelListening');
    } on PlatformException catch (e, st) {
      dev.log('cancelListening failed: ${e.code}', name: _logName, error: e, stackTrace: st);
    } on MissingPluginException {
      return;
    }
  }

  /// Captures a photo via Camera or selects from Gallery, then runs on-device ML Kit OCR.
  /// Returns `(ocrText, canceled, errorCode)` where `canceled` is true if the user dismissed the picker.
  static Future<({String? ocrText, bool canceled, String? errorCode})> capturePhotoAndExtractText({
    required bool fromCamera,
  }) async {
    final source = fromCamera ? SmartInputSource.camera : SmartInputSource.gallery;
    if (_testPhotoOcrOverride != null) {
      final text = await _testPhotoOcrOverride!(source);
      return (ocrText: text, canceled: text == null, errorCode: null);
    }

    try {
      final XFile? image = await _picker.pickImage(
        source: fromCamera ? ImageSource.camera : ImageSource.gallery,
      );
      if (image == null) {
        return (ocrText: null, canceled: true, errorCode: null);
      }
      final recognizedText = await _channel.invokeMethod<String>(
        'recognizeImageText',
        {'path': image.path},
      );
      final trimmed = recognizedText?.trim();
      return (
        ocrText: (trimmed != null && trimmed.isNotEmpty) ? trimmed : null,
        canceled: false,
        errorCode: null,
      );
    } on PlatformException catch (e, st) {
      dev.log('capturePhotoAndExtractText failed: ${e.code}', name: _logName, error: e, stackTrace: st);
      return (
        ocrText: null,
        canceled: false,
        errorCode: e.code.isNotEmpty ? e.code : 'platform_error',
      );
    } on MissingPluginException {
      return (ocrText: null, canceled: false, errorCode: 'plugin_unavailable');
    }
  }
}
