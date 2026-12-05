import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// Persistent preferences for subscription & installment reminder lead days (H-7, H-3, H-1, Hari H).
class ReminderPreferencesStorage {
  static const List<int> availableOptions = [7, 3, 1, 0];
  static const Set<int> defaultDays = {3, 1, 0};

  static final ValueNotifier<Set<int>> notifier = ValueNotifier<Set<int>>(Set<int>.from(defaultDays));
  static bool _isLoaded = false;
  static File? _customFile;

  static Set<int> get enabledDays => notifier.value;

  @visibleForTesting
  static void setStorageFile(File? file) {
    _customFile = file;
    _isLoaded = false;
    notifier.value = Set<int>.from(defaultDays);
  }

  @visibleForTesting
  static void resetForTest() {
    _customFile = null;
    _isLoaded = false;
    notifier.value = Set<int>.from(defaultDays);
  }

  static Future<File?> _resolveFile() async {
    if (_customFile != null) return _customFile;
    if (kIsWeb || Platform.environment.containsKey('FLUTTER_TEST')) return null;
    try {
      final dir = await getApplicationDocumentsDirectory();
      return File(p.join(dir.path, 'reminder_preferences.json'));
    } catch (_) {
      return null;
    }
  }

  static Future<void> load() async {
    if (_isLoaded) return;
    _isLoaded = true;
    try {
      final file = await _resolveFile();
      if (file == null || !await file.exists()) return;
      final decoded = jsonDecode(await file.readAsString());
      if (decoded is Map && decoded['days'] is List) {
        final parsed = (decoded['days'] as List).whereType<num>().map((e) => e.toInt()).where(availableOptions.contains).toSet();
        if (parsed.isNotEmpty) notifier.value = parsed;
      }
    } catch (_) {}
  }

  static Future<void> setEnabledDays(Set<int> days) async {
    final cleaned = days.where(availableOptions.contains).toSet();
    if (cleaned.isEmpty) return; // Zero-fallback safety: keep at least one reminder active
    notifier.value = Set<int>.from(cleaned);
    try {
      final file = await _resolveFile();
      if (file == null) return;
      await file.writeAsString(jsonEncode({'days': cleaned.toList()..sort((a, b) => b.compareTo(a))}));
    } catch (_) {}
  }

  static Future<void> toggleDay(int daysBefore) async {
    final next = Set<int>.from(notifier.value);
    if (next.contains(daysBefore)) {
      if (next.length <= 1) return; // Prevent disabling all reminders accidentally
      next.remove(daysBefore);
    } else {
      next.add(daysBefore);
    }
    await setEnabledDays(next);
  }
}
