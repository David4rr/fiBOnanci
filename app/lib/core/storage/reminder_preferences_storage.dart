import 'dart:developer' as dev;
import 'dart:io';

import 'package:flutter/foundation.dart';

import 'atomic_json_file.dart';

/// Persistent preferences for subscription & installment reminder lead days (H-7, H-3, H-1, Hari H).
class ReminderPreferencesStorage {
  static const _logName = 'fibonanci.storage.reminders';
  static const _fileName = 'reminder_preferences.json';
  static const List<int> availableOptions = [7, 3, 1, 0];
  static const Set<int> defaultDays = {3, 1, 0};

  static final ValueNotifier<Set<int>> notifier =
      ValueNotifier<Set<int>>(Set<int>.unmodifiable(defaultDays));
  static bool _isLoaded = false;
  static Future<void>? _inFlightLoad;
  static String? _lastError;
  static File? _customFile;

  static Set<int> get enabledDays => Set<int>.unmodifiable(notifier.value);
  static bool get isLoaded => _isLoaded;
  static String? get lastError => _lastError;

  @visibleForTesting
  static void setStorageFile(File? file) {
    _customFile = file;
    _isLoaded = false;
    _inFlightLoad = null;
    _lastError = null;
    notifier.value = Set<int>.unmodifiable(defaultDays);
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
      final file = await AtomicJsonFile.resolveAppDocFile(_fileName, customFile: _customFile);
      if (file != null) {
        final decoded = await AtomicJsonFile.readJsonMap(file);
        if (decoded != null) {
          final rawDays = decoded['days'];
          if (rawDays is! List) {
            throw const FormatException('Reminder preferences "days" must be a list.');
          }
          final parsed = rawDays
              .whereType<int>()
              .where(availableOptions.contains)
              .toSet();
          if (parsed.isNotEmpty) {
            notifier.value = Set<int>.unmodifiable(parsed);
          }
        }
      }
      _lastError = null;
      _isLoaded = true;
    } on Object catch (e, st) {
      _lastError = e.runtimeType.toString();
      dev.log('Reminder preferences load failed: ${e.runtimeType}', name: _logName, error: e, stackTrace: st);
    }
  }

  static Future<void> setEnabledDays(Set<int> days) async {
    final cleaned = days.where(availableOptions.contains).toSet();
    if (cleaned.isEmpty) return;
    final previous = notifier.value;
    final immutable = Set<int>.unmodifiable(cleaned);
    notifier.value = immutable;
    try {
      final file = await AtomicJsonFile.resolveAppDocFile(_fileName, customFile: _customFile);
      if (file == null) return;
      final sorted = cleaned.toList()..sort((a, b) => b.compareTo(a));
      await AtomicJsonFile.writeJsonAtomic(file, {'days': sorted});
      _lastError = null;
    } on Object catch (e, st) {
      notifier.value = previous;
      _lastError = e.runtimeType.toString();
      dev.log('Reminder preferences save failed: ${e.runtimeType}', name: _logName, error: e, stackTrace: st);
      rethrow;
    }
  }

  static Future<void> toggleDay(int daysBefore) async {
    final next = Set<int>.from(notifier.value);
    if (next.contains(daysBefore)) {
      if (next.length <= 1) return;
      next.remove(daysBefore);
    } else {
      next.add(daysBefore);
    }
    await setEnabledDays(next);
  }
}
