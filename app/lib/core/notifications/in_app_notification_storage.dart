import 'dart:developer' as dev;
import 'dart:io';

import 'package:flutter/foundation.dart';

import '../storage/atomic_json_file.dart';
import 'in_app_notification_item.dart';

export 'in_app_notification_item.dart';

class InAppNotificationStorage {
  static const _logName = 'fibonanci.notifications.in_app';
  static const _fileName = 'in_app_notifications.json';
  static const int maxItems = 50;

  static final List<InAppNotificationItem> _items = [];
  static final ValueNotifier<int> unreadCountNotifier = ValueNotifier<int>(0);
  static bool _isLoaded = false;
  static Future<void>? _inFlightInit;
  static File? _customStorageFile;
  static String? lastError;

  static List<InAppNotificationItem> get notifications => List.unmodifiable(_items);

  @visibleForTesting
  static void setStorageFile(File? file) {
    _customStorageFile = file;
    _isLoaded = false;
    _inFlightInit = null;
  }

  @visibleForTesting
  static void resetForTest() {
    _items.clear();
    unreadCountNotifier.value = 0;
    _isLoaded = false;
    _inFlightInit = null;
    _customStorageFile = null;
    lastError = null;
  }

  static Future<void> _saveToDisk() async {
    try {
      final file = await AtomicJsonFile.resolveAppDocFile(_fileName, customFile: _customStorageFile);
      if (file == null) return;
      final payload = _items.map((i) => i.toJson()).toList();
      await AtomicJsonFile.writeJsonListAtomic(file, payload);
    } on Object catch (e, st) {
      lastError = 'in_app_write_error';
      dev.log('Failed writing in-app notifications: ${e.runtimeType}', name: _logName, error: e, stackTrace: st);
    }
  }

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
        final loaded = <InAppNotificationItem>[];
        for (final entry in decoded) {
          if (loaded.length >= maxItems) break;
          if (entry is! Map) {
            dev.log('Skipped non-object in-app notification entry', name: _logName);
            continue;
          }
          try {
            loaded.add(InAppNotificationItem.fromJson(Map<String, dynamic>.from(entry)));
          } on FormatException catch (e) {
            dev.log('Skipped malformed in-app notification: ${e.runtimeType}', name: _logName);
          }
        }
        _items
          ..clear()
          ..addAll(loaded);
        _recalcUnread();
      }
      _isLoaded = true;
    } on FormatException catch (e, st) {
      lastError = 'corrupt_in_app_json';
      _isLoaded = false;
      _items.clear();
      _recalcUnread();
      dev.log('Corrupt in-app notifications JSON: ${e.runtimeType}', name: _logName, error: e, stackTrace: st);
    } on Object catch (e, st) {
      lastError = 'in_app_read_error';
      _isLoaded = false;
      dev.log('Failed reading in-app notifications: ${e.runtimeType}', name: _logName, error: e, stackTrace: st);
    }
  }

  static void _recalcUnread() {
    unreadCountNotifier.value = _items.where((i) => !i.isRead).length;
  }

  static Future<void> addNotification({
    required String title,
    required String body,
    String category = 'bill',
    String? payload,
    DateTime? timestamp,
  }) async {
    final item = InAppNotificationItem(
      id: '${DateTime.now().microsecondsSinceEpoch}_${title.hashCode.abs() % 10000}',
      title: title,
      body: body,
      category: category,
      timestamp: timestamp ?? DateTime.now(),
      isRead: false,
      payload: payload,
    );
    _items.insert(0, item);
    if (_items.length > maxItems) _items.removeRange(maxItems, _items.length);
    _recalcUnread();
    await _saveToDisk();
  }

  static Future<void> markAsRead(String id) async {
    final idx = _items.indexWhere((i) => i.id == id);
    if (idx != -1 && !_items[idx].isRead) {
      _items[idx] = _items[idx].copyWith(isRead: true);
      _recalcUnread();
      await _saveToDisk();
    }
  }

  static Future<void> markAllAsRead() async {
    for (int i = 0; i < _items.length; i++) {
      if (!_items[i].isRead) _items[i] = _items[i].copyWith(isRead: true);
    }
    _recalcUnread();
    await _saveToDisk();
  }

  static Future<void> deleteNotification(String id) async {
    _items.removeWhere((i) => i.id == id);
    _recalcUnread();
    await _saveToDisk();
  }

  static Future<void> clearAll() async {
    _items.clear();
    _recalcUnread();
    await _saveToDisk();
  }
}
