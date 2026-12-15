import 'dart:developer' as dev;
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';

import 'atomic_json_file.dart';

/// Persists notification listener UX flags and the local-only ring buffer
/// of financial-looking notifications that could not be auto-logged.
class NotificationPreferencesStorage {
  static const _logName = 'fibonanci.notification.prefs';
  static const _fileName = 'notification_preferences.json';
  static const int _maxUnmatched = 15;
  static const int _dedupWindowMs = 180000;

  static final ValueNotifier<bool> reviewFirstNotifier = ValueNotifier<bool>(false);
  static final ValueNotifier<bool> aiFallbackNotifier = ValueNotifier<bool>(true);
  static final ValueNotifier<List<Map<String, dynamic>>> unmatchedNotifier =
      ValueNotifier<List<Map<String, dynamic>>>(const []);

  static bool _loaded = false;
  static Future<void>? _inFlightLoad;
  static File? _customFile;
  static String? lastError;

  static bool get reviewFirstMode => reviewFirstNotifier.value;
  static bool get aiFallbackEnabled => aiFallbackNotifier.value;
  static List<Map<String, dynamic>> get unmatchedItems => unmatchedNotifier.value;

  @visibleForTesting
  static void resetForTest({File? customFile}) {
    _customFile = customFile;
    _loaded = false;
    _inFlightLoad = null;
    lastError = null;
    reviewFirstNotifier.value = false;
    aiFallbackNotifier.value = true;
    unmatchedNotifier.value = const [];
  }

  static Future<void> load() {
    if (_loaded && _customFile == null) return Future<void>.value();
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
    lastError = null;
    try {
      final file = await AtomicJsonFile.resolveAppDocFile(_fileName, customFile: _customFile);
      final map = file == null ? null : await AtomicJsonFile.readJsonMap(file);
      if (map != null) {
        final rawReview = map['review_first_mode'];
        final rawAi = map['ai_fallback_enabled'];
        final rawList = map['unmatched'];
        if (rawReview != null && rawReview is! bool) {
          throw const FormatException('Invalid review_first_mode flag.');
        }
        if (rawAi != null && rawAi is! bool) {
          throw const FormatException('Invalid ai_fallback_enabled flag.');
        }
        if (rawList != null && rawList is! List) {
          throw const FormatException('Invalid unmatched list.');
        }
        reviewFirstNotifier.value = rawReview == true;
        aiFallbackNotifier.value = rawAi != false;
        unmatchedNotifier.value = _parseUnmatched(rawList as List?);
      }
      _loaded = true;
    } on FormatException catch (e, st) {
      lastError = 'corrupt_prefs_json';
      _loaded = false;
      reviewFirstNotifier.value = false;
      aiFallbackNotifier.value = true;
      unmatchedNotifier.value = const [];
      dev.log('Corrupt notification preferences JSON: ${e.runtimeType}', name: _logName, error: e, stackTrace: st);
    } on FileSystemException catch (e, st) {
      lastError = 'prefs_read_error';
      _loaded = false;
      dev.log('Failed reading notification preferences: ${e.runtimeType}', name: _logName, error: e, stackTrace: st);
    } on Object catch (e, st) {
      lastError = 'prefs_read_error';
      _loaded = false;
      dev.log('Unexpected notification prefs error: ${e.runtimeType}', name: _logName, error: e, stackTrace: st);
    }
  }

  static List<Map<String, dynamic>> _parseUnmatched(List<dynamic>? rawList) {
    if (rawList == null) return const [];
    final list = <Map<String, dynamic>>[];
    for (final entry in rawList) {
      if (list.length >= _maxUnmatched) break;
      if (entry is! Map) continue;
      final copy = Map<String, dynamic>.from(entry);
      if (copy['id'] is! String ||
          copy['package'] is! String ||
          copy['title'] is! String ||
          copy['text'] is! String ||
          copy['timestamp'] is! int ||
          copy['reason'] is! String) {
        dev.log('Skipped malformed unmatched notification entry', name: _logName);
        continue;
      }
      list.add(Map<String, dynamic>.unmodifiable(copy));
    }
    return List<Map<String, dynamic>>.unmodifiable(list);
  }

  static Future<void> _save() async {
    try {
      final file = await AtomicJsonFile.resolveAppDocFile(_fileName, customFile: _customFile);
      if (file == null) return;
      await AtomicJsonFile.writeJsonAtomic(file, {
        'review_first_mode': reviewFirstNotifier.value,
        'ai_fallback_enabled': aiFallbackNotifier.value,
        'unmatched': unmatchedNotifier.value,
      });
    } on Object catch (e, st) {
      lastError = 'prefs_write_error';
      dev.log('Failed writing notification preferences: ${e.runtimeType}', name: _logName, error: e, stackTrace: st);
    }
  }

  static Future<void> setReviewFirstMode(bool enabled) async {
    reviewFirstNotifier.value = enabled;
    await _save();
  }

  static Future<void> setAiFallbackEnabled(bool enabled) async {
    aiFallbackNotifier.value = enabled;
    await _save();
  }

  static Future<void> addUnmatched({
    required String packageName,
    required String title,
    required String text,
    required int timestampMs,
    required String reason,
  }) async {
    final current = List<Map<String, dynamic>>.from(unmatchedNotifier.value);
    final isDup = current.any((item) {
      final prevTs = item['timestamp'] as int;
      return item['package'] == packageName &&
          item['title'] == title &&
          item['text'] == text &&
          (timestampMs - prevTs).abs() <= _dedupWindowMs;
    });
    if (isDup) return;
    current.insert(
      0,
      Map<String, dynamic>.unmodifiable({
        'id': const Uuid().v4(),
        'package': packageName,
        'title': title,
        'text': text,
        'timestamp': timestampMs,
        'reason': reason,
      }),
    );
    if (current.length > _maxUnmatched) {
      current.removeRange(_maxUnmatched, current.length);
    }
    unmatchedNotifier.value = List<Map<String, dynamic>>.unmodifiable(current);
    await _save();
  }

  static Future<void> removeUnmatched(String id) async {
    final next = unmatchedNotifier.value.where((e) => e['id'] != id).toList();
    if (next.length == unmatchedNotifier.value.length) return;
    unmatchedNotifier.value = List<Map<String, dynamic>>.unmodifiable(next);
    await _save();
  }

  static Future<void> clearUnmatched() async {
    if (unmatchedNotifier.value.isEmpty) return;
    unmatchedNotifier.value = const [];
    await _save();
  }
}
