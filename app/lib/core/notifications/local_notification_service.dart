import 'dart:developer' as dev;
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/timezone.dart' as tz;

import '../../data/database/app_database.dart';
import '../storage/atomic_json_file.dart';
import 'in_app_notification_storage.dart';
import 'local_notification_config.dart';
import 'subscription_due_notifier.dart';
import 'subscription_notification_calculator.dart';

class LocalNotificationService {
  static const _logName = 'fibonanci.notifications.local';
  static const String channelId = LocalNotificationConfig.channelId;
  static const String channelName = LocalNotificationConfig.channelName;
  static const String channelDescription = LocalNotificationConfig.channelDescription;

  static LocalNotificationService _instance = LocalNotificationService._internal();
  static LocalNotificationService get instance => _instance;
  @visibleForTesting
  static set instanceForTest(LocalNotificationService val) => _instance = val;

  final FlutterLocalNotificationsPlugin _plugin;
  bool _isInitialized = false;
  Future<bool>? _inFlightInit;

  LocalNotificationService._internal({FlutterLocalNotificationsPlugin? plugin})
      : _plugin = plugin ?? FlutterLocalNotificationsPlugin();

  @visibleForTesting
  factory LocalNotificationService.forTest(FlutterLocalNotificationsPlugin plugin) =>
      LocalNotificationService._internal(plugin: plugin);

  bool get isInitialized => _isInitialized;
  @visibleForTesting
  set isInitializedForTest(bool value) => _isInitialized = value;

  @visibleForTesting
  static tz.Location? resolveLocalLocation(Duration offset) =>
      LocalNotificationConfig.resolveLocalLocation(offset);

  Future<bool> initialize() {
    if (_isInitialized) return Future<bool>.value(true);
    final active = _inFlightInit;
    if (active != null) return active;
    final future = _initializeInternal();
    _inFlightInit = future;
    future.whenComplete(() {
      if (identical(_inFlightInit, future)) _inFlightInit = null;
    });
    return future;
  }

  Future<bool> _initializeInternal() async {
    try {
      final matched = resolveLocalLocation(DateTime.now().timeZoneOffset);
      if (matched != null) tz.setLocalLocation(matched);
      final initialized = await _plugin.initialize(settings: LocalNotificationConfig.initSettings) ?? false;
      final androidPlugin = _androidPlugin;
      if (androidPlugin != null) {
        await androidPlugin.createNotificationChannel(LocalNotificationConfig.androidChannel);
      }
      _isInitialized = initialized;
      return initialized;
    } on Object catch (e, st) {
      if (!e.runtimeType.toString().contains('LateInitializationError')) {
        dev.log('initialize failed: ${e.runtimeType}', name: _logName, error: e, stackTrace: st);
      }
      return false;
    }
  }

  AndroidFlutterLocalNotificationsPlugin? get _androidPlugin =>
      _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();

  bool get _isUnsupportedNonAndroid => !kIsWeb && !Platform.isAndroid && !AtomicJsonFile.isDiskIoDisabled;

  Future<bool> requestPermissions() async {
    try {
      return await _androidPlugin?.requestNotificationsPermission() ?? false;
    } on Object catch (e, st) {
      dev.log('requestPermissions failed: ${e.runtimeType}', name: _logName, error: e, stackTrace: st);
      return false;
    }
  }

  Future<bool> canScheduleExactAlarms() async {
    if (_isUnsupportedNonAndroid) return false;
    try {
      if (!_isInitialized) await initialize();
      return await _androidPlugin?.canScheduleExactNotifications() ?? false;
    } on Object catch (e, st) {
      dev.log('canScheduleExactAlarms failed: ${e.runtimeType}', name: _logName, error: e, stackTrace: st);
      return false;
    }
  }

  Future<bool> requestExactAlarmsPermission() async {
    if (_isUnsupportedNonAndroid) return false;
    try {
      if (!_isInitialized) await initialize();
      return await _androidPlugin?.requestExactAlarmsPermission() ?? false;
    } on Object catch (e, st) {
      dev.log('requestExactAlarmsPermission failed: ${e.runtimeType}', name: _logName, error: e, stackTrace: st);
      return false;
    }
  }

  Future<void> scheduleSubscriptionReminders(SubscriptionEntry sub, {DateTime? referenceDate}) async {
    if (!_isInitialized) await initialize();
    if (!_isInitialized) return;
    if (sub.isDeleted || sub.status != 'active') {
      await cancelSubscriptionReminders(sub.id);
      return;
    }
    final reminders = SubscriptionNotificationCalculator.calculateReminders(
      subscriptionId: sub.id, title: sub.title, cost: sub.cost, nextDueDate: sub.nextDueDate,
      isInstallment: sub.isInstallment, totalCycles: sub.totalCycles,
      paidCycles: sub.paidCycles, deadlineDate: sub.deadlineDate, referenceDate: referenceDate,
    );
    await cancelSubscriptionReminders(sub.id);
    for (final reminder in reminders) {
      await _scheduleWithFallback(
        id: reminder.id, title: reminder.title, body: reminder.body,
        scheduledDate: tz.TZDateTime.from(reminder.scheduledTime, tz.local), payload: reminder.payload,
      );
    }
    await SubscriptionDueNotifier.notifyDueIfMissed(sub, showReceipt: showInstantReceipt, referenceDate: referenceDate);
  }

  Future<void> cancelSubscriptionReminders(String subscriptionId) async {
    if (!_isInitialized) await initialize();
    if (!_isInitialized) return;
    for (final id in SubscriptionNotificationCalculator.getAllReminderIds(subscriptionId)) {
      try {
        await _plugin.cancel(id: id);
      } on Object catch (e, st) {
        dev.log('cancel reminder $id failed: ${e.runtimeType}', name: _logName, error: e, stackTrace: st);
      }
    }
  }

  Future<void> syncAllSubscriptionReminders(List<SubscriptionEntry> subscriptions, {DateTime? referenceDate}) async {
    for (final sub in subscriptions) {
      if (sub.isDeleted || sub.status != 'active') {
        await cancelSubscriptionReminders(sub.id);
      } else {
        await scheduleSubscriptionReminders(sub, referenceDate: referenceDate);
      }
    }
  }

  Future<void> showInstantReceipt({required int id, required String title, required String body, String? payload, String category = 'bill'}) async {
    if (!_isInitialized) await initialize();
    if (!_isInitialized) return;
    try {
      await _plugin.show(id: id, title: title, body: body, notificationDetails: LocalNotificationConfig.createNotificationDetails(title: title, body: body), payload: payload);
      await InAppNotificationStorage.addNotification(title: title, body: body, category: category, payload: payload);
    } on Object catch (e, st) {
      dev.log('showInstantReceipt failed: ${e.runtimeType}', name: _logName, error: e, stackTrace: st);
    }
  }

  Future<bool> scheduleTestReminder({int delaySeconds = 5, String? title, String? body}) async {
    if (!_isInitialized) await initialize();
    if (!_isInitialized) return false;
    final scheduledDate = tz.TZDateTime.now(tz.local).add(Duration(seconds: delaySeconds));
    final resolvedTitle = title ?? 'Pengingat Tagihan';
    final resolvedBody = body ?? 'Notifikasi offline berhasil. fiBOnanci siap mengingatkan.';
    await InAppNotificationStorage.addNotification(title: resolvedTitle, body: resolvedBody, category: 'bill');
    return _scheduleWithFallback(id: 999999, title: resolvedTitle, body: resolvedBody, scheduledDate: scheduledDate);
  }

  Future<bool> _scheduleWithFallback({required int id, required String title, required String body, required tz.TZDateTime scheduledDate, String? payload}) async {
    final canExact = await canScheduleExactAlarms();
    final mode = canExact ? AndroidScheduleMode.exactAllowWhileIdle : AndroidScheduleMode.inexactAllowWhileIdle;
    final details = LocalNotificationConfig.createNotificationDetails(title: title, body: body);
    try {
      await _plugin.zonedSchedule(id: id, title: title, body: body, scheduledDate: scheduledDate, notificationDetails: details, androidScheduleMode: mode, payload: payload);
      return true;
    } on Object catch (e, st) {
      dev.log('zonedSchedule($id) failed: ${e.runtimeType}', name: _logName, error: e, stackTrace: st);
      if (!canExact) return false;
      try {
        await _plugin.zonedSchedule(id: id, title: title, body: body, scheduledDate: scheduledDate, notificationDetails: details, androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle, payload: payload);
        return true;
      } on Object catch (err, errSt) {
        dev.log('inexact fallback($id) failed: ${err.runtimeType}', name: _logName, error: err, stackTrace: errSt);
        return false;
      }
    }
  }
}
