import 'dart:developer' as dev;
import 'dart:io';

import 'package:flutter/foundation.dart';

import 'atomic_json_file.dart';

/// Persists immutable per-day daily spending limit snapshots per profile.
/// Past days are never overwritten when balances, bills, or salaries change later;
/// only the current local date may be updated during the day using its start-of-day quota.
class DailyBudgetSnapshotStore {
  static const _logName = 'fibonanci.storage.daily_budget_snapshots';
  static const _fileName = 'daily_budget_snapshots.json';
  static const int maxRetainedDays = 1825; // ~5 years per profile

  static final Map<String, Map<String, double>> _snapshots = {};
  static bool _isLoaded = false;
  static Future<void>? _inFlightLoad;
  static File? _customStorageFile;

  static String dateKey(DateTime d) {
    final l = d.toLocal();
    return '${l.year.toString().padLeft(4, '0')}-${l.month.toString().padLeft(2, '0')}-${l.day.toString().padLeft(2, '0')}';
  }

  static DateTime? _parseKey(String raw) {
    final parts = raw.split('-');
    if (parts.length != 3) return null;
    final y = int.tryParse(parts[0]);
    final m = int.tryParse(parts[1]);
    final d = int.tryParse(parts[2]);
    if (y == null || m == null || d == null || m < 1 || m > 12 || d < 1 || d > 31) return null;
    final parsed = DateTime(y, m, d);
    return (parsed.year == y && parsed.month == m && parsed.day == d) ? parsed : null;
  }

  @visibleForTesting
  static void setStorageFile(File? file) {
    _customStorageFile = file;
    _isLoaded = false;
    _inFlightLoad = null;
    _snapshots.clear();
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
      if (data != null && data['profiles'] is Map) {
        _snapshots.clear();
        (data['profiles'] as Map).forEach((pid, rawMap) {
          if (rawMap is! Map) return;
          final parsed = <String, double>{};
          rawMap.forEach((k, v) {
            if (k is String && v is num && v.toDouble().isFinite && v.toDouble() >= 0 && _parseKey(k) != null) {
              parsed[k] = v.toDouble();
            }
          });
          if (parsed.isNotEmpty) _snapshots[pid.toString()] = parsed;
        });
      }
      _isLoaded = true;
    } on Object catch (e, st) {
      dev.log('Daily budget snapshot load failed: ${e.runtimeType}', name: _logName, error: e, stackTrace: st);
    }
  }

  /// Returns an immutable local-date map (`DateTime(y, m, d) -> dailyLimit`) for [profileId].
  static Map<DateTime, double> getSnapshots(String? profileId) {
    if (profileId == null || profileId.isEmpty) return const {};
    final raw = _snapshots[profileId];
    if (raw == null || raw.isEmpty) return const {};
    final out = <DateTime, double>{};
    raw.forEach((k, v) {
      final d = _parseKey(k);
      if (d != null && v.isFinite && v >= 0) out[d] = v;
    });
    return Map.unmodifiable(out);
  }

  /// Records [dailyLimit] strictly for [today]. Existing past keys are never modified.
  static Future<void> recordTodaySnapshot(String? profileId, DateTime today, double dailyLimit) async {
    if (profileId == null || profileId.isEmpty) return;
    final sanitized = (dailyLimit.isFinite && dailyLimit > 0) ? dailyLimit : 0.0;
    final key = dateKey(today);
    final profileMap = _snapshots.putIfAbsent(profileId, () => <String, double>{});
    final prev = profileMap[key];
    if (prev != null && (prev - sanitized).abs() < 0.01) return;

    profileMap[key] = sanitized;
    if (profileMap.length > maxRetainedDays) {
      final sortedKeys = profileMap.keys.toList()..sort();
      for (final oldKey in sortedKeys.take(profileMap.length - maxRetainedDays)) {
        profileMap.remove(oldKey);
      }
    }
    await _saveToDisk();
  }

  static Future<void> removeProfile(String profileId) async {
    if (_snapshots.remove(profileId) == null) return;
    await _saveToDisk();
  }

  static Future<void> _saveToDisk() async {
    try {
      final file = await AtomicJsonFile.resolveAppDocFile(_fileName, customFile: _customStorageFile);
      if (file == null) return;
      await AtomicJsonFile.writeJsonAtomic(file, {
        'profiles': _snapshots.map((pid, m) => MapEntry(pid, Map<String, double>.from(m))),
      });
    } on Object catch (e, st) {
      dev.log('Daily budget snapshot save failed: ${e.runtimeType}', name: _logName, error: e, stackTrace: st);
    }
  }
}
