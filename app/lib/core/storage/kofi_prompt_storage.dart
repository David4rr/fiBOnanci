import 'dart:developer' as dev;
import 'dart:io';

import 'package:flutter/foundation.dart';

import 'atomic_json_file.dart';

/// Persistent frequency-capping storage for the non-intrusive Ko-fi support prompt.
class KofiPromptStorage {
  static const _logName = 'fibonanci.storage.kofi';
  static const _fileName = 'kofi_prompt_state.json';
  static const String kofiUrl = 'https://ko-fi.com/david4rr';
  static const int minOpensBeforePrompt = 3;
  static const int snoozeDays = 14;

  static int _openCount = 0;
  static bool _dismissedPermanently = false;
  static int? _snoozedUntilMs;
  static bool _isLoaded = false;
  static Future<void>? _inFlightLoad;
  static File? _customFile;
  static String? lastError;

  @visibleForTesting
  static void setStorageFile(File? file) {
    _customFile = file;
    _resetValues();
  }

  @visibleForTesting
  static void resetForTest() {
    _customFile = null;
    _resetValues();
  }

  static void _resetValues() {
    _isLoaded = false;
    _inFlightLoad = null;
    lastError = null;
    _openCount = 0;
    _dismissedPermanently = false;
    _snoozedUntilMs = null;
  }

  static Future<void> load() {
    if (_isLoaded && _customFile == null) return Future<void>.value();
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
      final data = file == null ? null : await AtomicJsonFile.readJsonMap(file);
      if (data != null) {
        final rawCount = data['open_count'];
        final rawDismissed = data['dismissed_permanently'];
        final rawSnooze = data['snoozed_until_ms'];
        if (rawCount != null && (rawCount is! int || rawCount < 0)) {
          throw const FormatException('Invalid open_count value.');
        }
        if (rawDismissed != null && rawDismissed is! bool) {
          throw const FormatException('Invalid dismissed_permanently flag.');
        }
        if (rawSnooze != null && (rawSnooze is! int || rawSnooze < 0)) {
          throw const FormatException('Invalid snoozed_until_ms value.');
        }
        _openCount = rawCount as int? ?? 0;
        _dismissedPermanently = rawDismissed == true;
        _snoozedUntilMs = rawSnooze as int?;
      }
      _isLoaded = true;
    } on FormatException catch (e, st) {
      lastError = 'corrupt_kofi_json';
      _isLoaded = false;
      dev.log('Corrupt Ko-fi prompt JSON: ${e.runtimeType}', name: _logName, error: e, stackTrace: st);
    } on Object catch (e, st) {
      lastError = 'kofi_read_error';
      _isLoaded = false;
      dev.log('Failed reading Ko-fi prompt state: ${e.runtimeType}', name: _logName, error: e, stackTrace: st);
    }
  }

  static Future<void> _save() async {
    try {
      final file = await AtomicJsonFile.resolveAppDocFile(_fileName, customFile: _customFile);
      if (file == null) return;
      await AtomicJsonFile.writeJsonAtomic(file, {
        'open_count': _openCount,
        'dismissed_permanently': _dismissedPermanently,
        'snoozed_until_ms': _snoozedUntilMs,
      });
    } on Object catch (e, st) {
      lastError = 'kofi_write_error';
      dev.log('Failed writing Ko-fi prompt state: ${e.runtimeType}', name: _logName, error: e, stackTrace: st);
    }
  }

  static Future<void> recordAppOpen() async {
    await load();
    _openCount++;
    await _save();
  }

  static bool shouldShowPrompt({DateTime? now}) {
    if (_dismissedPermanently) return false;
    if (_openCount < minOpensBeforePrompt) return false;
    final currentMs = (now ?? DateTime.now()).millisecondsSinceEpoch;
    if (_snoozedUntilMs != null && currentMs < _snoozedUntilMs!) return false;
    return true;
  }

  static Future<void> snooze({DateTime? now, int days = snoozeDays}) async {
    if (days <= 0) throw ArgumentError.value(days, 'days', 'Snooze days must be positive.');
    await load();
    final base = (now ?? DateTime.now()).toLocal();
    final target = DateTime(base.year, base.month, base.day + days, base.hour, base.minute, base.second);
    _snoozedUntilMs = target.millisecondsSinceEpoch;
    await _save();
  }

  static Future<void> markSupportedOrDismissed() async {
    await load();
    _dismissedPermanently = true;
    await _save();
  }
}
