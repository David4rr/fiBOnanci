import 'dart:developer' as dev;
import 'dart:io';

import 'package:flutter/foundation.dart';

import '../../data/database/app_database.dart';
import '../storage/atomic_json_file.dart';
import 'notification_inbox_actions.dart';

/// Persistent buffer and review queue for incoming push notifications.
class NotificationInbox {
  static const _logName = 'fibonanci.notification.inbox';
  static const _fileName = 'notification_inbox.json';
  static const int _unlinkedWindowMs = 180000;

  static final List<Map<String, dynamic>> _pendingNotifications = [];
  static final ValueNotifier<int> pendingCountNotifier = ValueNotifier<int>(0);
  static bool _isLoaded = false;
  static Future<void>? _inFlightInit;
  static File? _customStorageFile;
  static String? lastError;

  @visibleForTesting
  static void setStorageFile(File? file) {
    _customStorageFile = file;
    _isLoaded = false;
    _inFlightInit = null;
    lastError = null;
  }

  static Future<void> _saveToDisk() async {
    try {
      final file = _customStorageFile ?? await AtomicJsonFile.resolveAppDocFile(_fileName);
      if (file == null) return;
      await AtomicJsonFile.writeJsonListAtomic(file, List<Map<String, dynamic>>.from(_pendingNotifications));
    } on Object catch (e, st) {
      lastError = 'inbox_write_error';
      dev.log('Failed saving notification inbox: ${e.runtimeType}', name: _logName, error: e, stackTrace: st);
    }
  }

  /// Loads persisted inbox entries (validated as JSON array) and merges with buffered memory items.
  static Future<void> init() {
    if (_isLoaded && _customStorageFile == null) return Future<void>.value();
    final active = _inFlightInit;
    if (active != null) return active;
    final future = _initInternal();
    _inFlightInit = future;
    future.whenComplete(() {
      if (identical(_inFlightInit, future)) _inFlightInit = null;
    });
    return future;
  }

  static Future<void> _initInternal() async {
    lastError = null;
    try {
      final file = await AtomicJsonFile.resolveAppDocFile(_fileName, customFile: _customStorageFile);
      final decoded = file == null ? null : await AtomicJsonFile.readJsonList(file);
      if (decoded != null) {
        for (final item in decoded) {
          if (item is! Map) {
            dev.log('Skipped non-object notification inbox entry', name: _logName);
            continue;
          }
          final map = Map<String, dynamic>.from(item);
          if (!isDuplicatePending(map)) _pendingNotifications.add(map);
        }
        pendingCountNotifier.value = _pendingNotifications.length;
      }
      _isLoaded = true;
    } on FormatException catch (e, st) {
      lastError = 'corrupt_inbox_json';
      _isLoaded = false;
      dev.log('Corrupt notification inbox JSON: ${e.runtimeType}', name: _logName, error: e, stackTrace: st);
    } on Object catch (e, st) {
      lastError = 'inbox_read_error';
      _isLoaded = false;
      dev.log('Failed reading notification inbox: ${e.runtimeType}', name: _logName, error: e, stackTrace: st);
    }
  }

  static int get pendingCount => _pendingNotifications.length;

  static bool _matchesItem(Map<String, dynamic> p, Map<String, dynamic> item) {
    final txId = item['transactionId'] as String?;
    if (txId != null && txId.isNotEmpty) return p['transactionId'] == txId;
    final qId = item['queueId'] as String?;
    if (qId != null && qId.isNotEmpty && p['queueId'] == qId) return true;
    if (p['package'] != item['package'] || p['text'] != item['text']) return false;
    final pTs = p['timestamp'];
    final rTs = item['timestamp'];
    if (pTs is num && rTs is num) return (pTs - rTs).abs() <= _unlinkedWindowMs;
    return pTs == rTs || (p['title'] == item['title'] && item['title'] != null);
  }

  static bool isDuplicatePending(Map<String, dynamic> item) =>
      _pendingNotifications.any((p) => _matchesItem(p, item));

  static void addPending(Map<String, dynamic> item) {
    if (!isDuplicatePending(item)) {
      _pendingNotifications.add(Map<String, dynamic>.from(item));
      pendingCountNotifier.value = _pendingNotifications.length;
      _saveToDisk();
    }
  }

  static void updatePending(Map<String, dynamic> item) {
    final idx = _pendingNotifications.indexWhere((p) => _matchesItem(p, item) ||
        (p['package'] == item['package'] && p['timestamp'] == item['timestamp'] && item['timestamp'] != null));
    if (idx != -1) {
      _pendingNotifications[idx] = Map<String, dynamic>.from(item);
      _saveToDisk();
    }
  }

  static void upsertByTransactionId(Map<String, dynamic> item) {
    final txId = item['transactionId'] as String?;
    final idx = (txId != null && txId.isNotEmpty)
        ? _pendingNotifications.indexWhere((p) => p['transactionId'] == txId)
        : -1;
    if (idx != -1) {
      _pendingNotifications[idx] = Map<String, dynamic>.from(item);
      _saveToDisk();
    } else {
      addPending(item);
    }
  }

  static Future<List<Map<String, dynamic>>> getPendingRawNotifications({AppDatabase? db}) async {
    if (!_isLoaded) await init();
    if (db != null) await syncWithDatabase(db);
    pendingCountNotifier.value = _pendingNotifications.length;
    return List<Map<String, dynamic>>.from(_pendingNotifications);
  }

  static Future<void> syncWithDatabase(AppDatabase db) async {
    final txIds = _pendingNotifications.map((p) => p['transactionId']).whereType<String>().where((id) => id.isNotEmpty).toList();
    if (txIds.isEmpty) return;
    final activeRows = await (db.select(db.transactions)..where((t) => t.id.isIn(txIds))).get();
    final activeIds = activeRows.where((t) => !t.isDeleted).map((t) => t.id).toSet();
    final before = _pendingNotifications.length;
    _pendingNotifications.removeWhere((p) {
      final id = p['transactionId'] as String?;
      return id != null && id.isNotEmpty && !activeIds.contains(id);
    });
    if (_pendingNotifications.length != before) {
      pendingCountNotifier.value = _pendingNotifications.length;
      await _saveToDisk();
    }
  }

  static void removeByTransactionId(String txId) {
    if (txId.isEmpty) return;
    final before = _pendingNotifications.length;
    _pendingNotifications.removeWhere((p) => p['transactionId'] == txId);
    if (_pendingNotifications.length != before) {
      pendingCountNotifier.value = _pendingNotifications.length;
      _saveToDisk();
    }
  }

  static void removePendingNotification(Map<String, dynamic> raw) {
    _pendingNotifications.removeWhere((p) => _matchesItem(p, raw));
    pendingCountNotifier.value = _pendingNotifications.length;
    _saveToDisk();
  }

  static Future<bool> confirmNotification(Map<String, dynamic> item, {AppDatabase? db}) async {
    if (db != null && !await NotificationInboxActions.confirm(item, db)) return false;
    removePendingNotification(item);
    return true;
  }

  static Future<void> rejectNotification(Map<String, dynamic> item, AppDatabase db) async {
    await NotificationInboxActions.reject(item, db);
    removePendingNotification(item);
  }

  static void clearPendingNotifications() {
    _pendingNotifications.clear();
    pendingCountNotifier.value = 0;
    _saveToDisk();
  }
}
