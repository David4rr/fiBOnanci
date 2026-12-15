import 'dart:async';
import 'dart:developer' as dev;
import 'dart:io';
import '../services/runtime_env.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import '../../data/database/app_database.dart';
import '../storage/notification_preferences_storage.dart';
import 'notification_channel_diagnostics.dart';
import 'notification_deduplicator.dart';
import 'notification_inbox.dart';
import 'notification_ingestion_processor.dart';

export 'notification_channel_diagnostics.dart' show ListenerDiagnostics;
export 'notification_inbox.dart';

/// Platform channel coordinator bridging Android's NotificationListenerService to Dart ingestion.
class NotificationBridge {
  static const _logName = 'fibonanci.notification.bridge';
  static const _methodChannel = MethodChannel('com.fibonanci.app/notification_service');
  static const _eventChannel = EventChannel('com.fibonanci.app/live_notifications');
  static final Set<String> _inFlightQueueIds = {};
  static List<Map<String, String>>? _cachedInstalledApps;

  StreamSubscription? _liveSubscription;
  bool _isProcessingPending = false;
  static ValueNotifier<int> get pendingCountNotifier => NotificationInbox.pendingCountNotifier;
  static int get pendingCount => NotificationInbox.pendingCount;
  static List<Map<String, String>>? get cachedInstalledBankApps => _cachedInstalledApps;

  static Future<bool> isPermissionGranted() => NotificationChannelDiagnostics.invokeBool(_methodChannel, 'isPermissionGranted');
  static Future<ListenerDiagnostics> getDiagnostics() => NotificationChannelDiagnostics.getDiagnostics(_methodChannel);
  static Future<bool> requestRebind() => NotificationChannelDiagnostics.invokeBool(_methodChannel, 'requestRebindListener');
  static Future<bool> openBatteryOptimizationSettings() => NotificationChannelDiagnostics.invokeBool(_methodChannel, 'openBatteryOptimizationSettings');
  static Future<bool> openPermissionSettings() => NotificationChannelDiagnostics.invokeBool(_methodChannel, 'openPermissionSettings');

  static Future<void> openUrl(String url) => NotificationChannelDiagnostics.invokeBool(_methodChannel, 'openUrl', {'url': url});
  static Future<bool> sendEmail({required String toEmail, required String subject, required String body}) =>
      NotificationChannelDiagnostics.invokeBool(_methodChannel, 'sendReportEmail', {'toEmail': toEmail, 'subject': subject, 'body': body});
  static Future<void> setHighRefreshRate(bool enabled) =>
      NotificationChannelDiagnostics.invokeBool(_methodChannel, 'setHighRefreshRate', {'enabled': enabled});

  static Future<bool> downloadApk(String url, {String? fileName}) async {
    try {
      return ((await _methodChannel.invokeMethod<num>('downloadApk', {'url': url, 'fileName': fileName}))?.toInt() ?? -1) > 0;
    } on PlatformException catch (e, st) {
      dev.log('downloadApk failed: ${e.code}', name: _logName, error: e, stackTrace: st);
      return false;
    } on MissingPluginException {
      return false;
    }
  }

  static Future<String?> getDeviceAbi() async {
    try {
      return await _methodChannel.invokeMethod<String>('getDeviceAbi');
    } on PlatformException catch (e, st) {
      dev.log('getDeviceAbi failed: ${e.code}', name: _logName, error: e, stackTrace: st);
      return null;
    } on MissingPluginException {
      return null;
    }
  }

  static Future<String?> getAppVersion() async {
    try {
      return await _methodChannel.invokeMethod<String>('getAppVersion');
    } on PlatformException catch (e, st) {
      dev.log('getAppVersion failed: ${e.code}', name: _logName, error: e, stackTrace: st);
      return null;
    } on MissingPluginException {
      return null;
    }
  }

  static Future<Map<dynamic, dynamic>?> getDeviceSpecs() async {
    try {
      return await _methodChannel.invokeMethod<Map<dynamic, dynamic>>('getDeviceSpecs');
    } on PlatformException catch (e, st) {
      dev.log('getDeviceSpecs failed: ${e.code}', name: _logName, error: e, stackTrace: st);
      return null;
    } on MissingPluginException {
      return null;
    }
  }

  static Future<List<Map<String, dynamic>>> getPendingRawNotifications({AppDatabase? db}) => NotificationInbox.getPendingRawNotifications(db: db);
  static void removePendingNotification(Map<String, dynamic> raw) => NotificationInbox.removePendingNotification(raw);
  static Future<bool> confirmNotification(Map<String, dynamic> item, {AppDatabase? db}) => NotificationInbox.confirmNotification(item, db: db);
  static Future<void> rejectNotification(Map<String, dynamic> item, AppDatabase db) => NotificationInbox.rejectNotification(item, db);
  static void clearPendingNotifications() => NotificationInbox.clearPendingNotifications();

  static Future<void> syncAllowedPackages(AppDatabase db) async {
    if (RuntimeEnv.isWebOrTest || !Platform.isAndroid) return;
    await NotificationChannelDiagnostics.invokeBool(
      _methodChannel,
      'updateAllowedPackages',
      {'packages': await db.getActiveNotificationPackages()},
    );
  }

  static Future<List<Map<String, String>>> getInstalledBankApps() async {
    try {
      final List<dynamic>? apps = await _methodChannel.invokeMethod('getInstalledBankApps');
      if (apps != null) {
        final parsed = apps.whereType<Map>().map((m) => Map<String, String>.from(m)).toList()
          ..sort((a, b) => (a['appName'] ?? '').compareTo(b['appName'] ?? ''));
        if (parsed.isNotEmpty) _cachedInstalledApps = parsed;
        return parsed;
      }
    } on PlatformException catch (e, st) {
      dev.log('getInstalledBankApps failed: ${e.code}', name: _logName, error: e, stackTrace: st);
    } on MissingPluginException {
      return const [];
    }
    return _cachedInstalledApps ?? const [];
  }

  Future<void> startListening(AppDatabase db, {Function(String message)? onAutoLogged}) async {
    if (!NotificationChannelDiagnostics.canUseAndroidChannel) return;
    await NotificationPreferencesStorage.load();
    await NotificationInbox.init();
    await syncAllowedPackages(db);
    await _processPendingNotifications(db, onAutoLogged: onAutoLogged);
    await _liveSubscription?.cancel();
    _liveSubscription = _eventChannel.receiveBroadcastStream().listen(
      (dynamic event) async {
        if (event is! Map) return;
        final ackId = await _processQueuedMap(Map<String, dynamic>.from(event), db, onAutoLogged: onAutoLogged);
        if (ackId != null) await NotificationChannelDiagnostics.ackPending(_methodChannel, [ackId]);
      },
      onError: (Object e, StackTrace st) => dev.log('Live notification stream error', name: _logName, error: e, stackTrace: st),
    );
  }

  Future<void> onAppResumed(AppDatabase db, {Function(String message)? onAutoLogged}) async {
    if (!NotificationChannelDiagnostics.canUseAndroidChannel) return;
    await syncAllowedPackages(db);
    await _processPendingNotifications(db, onAutoLogged: onAutoLogged);
  }

  void stopListening() {
    _liveSubscription?.cancel();
    _liveSubscription = null;
  }

  Future<String?> _processQueuedMap(
    Map<String, dynamic> map,
    AppDatabase db, {
    Function(String message)? onAutoLogged,
  }) async {
    final qId = map['queueId'] is String && (map['queueId'] as String).isNotEmpty ? map['queueId'] as String : null;
    if (qId != null && !_inFlightQueueIds.add(qId)) return null;
    try {
      await handleRawNotification(map, db, onAutoLogged: onAutoLogged);
      return qId;
    } on Object catch (e, st) {
      dev.log('Failed processing queued notification (${e.runtimeType})', name: _logName, error: e, stackTrace: st);
      return null;
    } finally {
      if (qId != null) _inFlightQueueIds.remove(qId);
    }
  }

  Future<void> _processPendingNotifications(AppDatabase db, {Function(String message)? onAutoLogged}) async {
    if (_isProcessingPending) return;
    _isProcessingPending = true;
    try {
      final pending = await NotificationChannelDiagnostics.peekPending(_methodChannel);
      final ackIds = <String>[];
      for (final item in pending) {
        if (item is! Map) continue;
        final ackId = await _processQueuedMap(Map<String, dynamic>.from(item), db, onAutoLogged: onAutoLogged);
        if (ackId != null) ackIds.add(ackId);
      }
      if (ackIds.isNotEmpty) await NotificationChannelDiagnostics.ackPending(_methodChannel, ackIds);
    } finally {
      _isProcessingPending = false;
    }
  }

  static Future<void> handleRawNotification(Map<String, dynamic> raw, AppDatabase db, {Function(String message)? onAutoLogged}) =>
      NotificationDeduplicator.runSerialized(db, () => NotificationIngestionProcessor.process(raw, db, onAutoLogged: onAutoLogged));
}
