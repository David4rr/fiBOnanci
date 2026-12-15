import 'dart:developer' as dev;
import '../services/runtime_env.dart';
import 'package:flutter/services.dart';

/// Verified snapshot of native Android notification listener state.
class ListenerDiagnostics {
  final bool isAndroid;
  final bool permissionGranted;
  final bool listenerConnected;
  final bool batteryOptimizationIgnored;
  final int pendingQueueCount;
  final String? error;

  const ListenerDiagnostics({
    required this.isAndroid,
    required this.permissionGranted,
    required this.listenerConnected,
    required this.batteryOptimizationIgnored,
    required this.pendingQueueCount,
    this.error,
  });

  const ListenerDiagnostics.unsupported()
      : isAndroid = false,
        permissionGranted = false,
        listenerConnected = false,
        batteryOptimizationIgnored = false,
        pendingQueueCount = 0,
        error = null;

  const ListenerDiagnostics.failed(this.error)
      : isAndroid = true,
        permissionGranted = false,
        listenerConnected = false,
        batteryOptimizationIgnored = false,
        pendingQueueCount = 0;
}

/// Strict platform-channel transport for Android listener diagnostics and peek/ack queue.
class NotificationChannelDiagnostics {
  NotificationChannelDiagnostics._();

  static const _logName = 'fibonanci.notification.channel';

  static bool get canUseAndroidChannel =>
      RuntimeEnv.isAndroidOrTest;

  static Future<ListenerDiagnostics> getDiagnostics(MethodChannel channel) async {
    if (!canUseAndroidChannel) return const ListenerDiagnostics.unsupported();
    try {
      final raw = await channel.invokeMethod<Map<dynamic, dynamic>>('getListenerDiagnostics');
      if (raw == null ||
          raw['permissionGranted'] is! bool ||
          raw['listenerConnected'] is! bool ||
          raw['batteryOptimizationIgnored'] is! bool ||
          raw['pendingQueueCount'] is! num) {
        return const ListenerDiagnostics.failed('invalid_diagnostics_payload');
      }
      return ListenerDiagnostics(
        isAndroid: true,
        permissionGranted: raw['permissionGranted'] as bool,
        listenerConnected: raw['listenerConnected'] as bool,
        batteryOptimizationIgnored: raw['batteryOptimizationIgnored'] as bool,
        pendingQueueCount: (raw['pendingQueueCount'] as num).toInt(),
      );
    } on PlatformException catch (e, st) {
      dev.log('getListenerDiagnostics platform failure: ${e.code}', name: _logName, error: e, stackTrace: st);
      return ListenerDiagnostics.failed(e.code);
    } on MissingPluginException catch (e, st) {
      dev.log('getListenerDiagnostics plugin missing', name: _logName, error: e, stackTrace: st);
      return const ListenerDiagnostics.failed('plugin_unavailable');
    }
  }

  static Future<bool> invokeBool(MethodChannel channel, String method, [Map<String, dynamic>? args]) async {
    if (!canUseAndroidChannel) return false;
    try {
      final result = await channel.invokeMethod<bool>(method, args);
      return result == true;
    } on PlatformException catch (e, st) {
      dev.log('$method failed: ${e.code}', name: _logName, error: e, stackTrace: st);
      return false;
    } on MissingPluginException catch (e, st) {
      dev.log('$method missing plugin', name: _logName, error: e, stackTrace: st);
      return false;
    }
  }

  static Future<List<dynamic>> peekPending(MethodChannel channel) async {
    if (!canUseAndroidChannel) return const [];
    try {
      final items = await channel.invokeMethod<List<dynamic>>('peekPendingNotifications');
      return items ?? const [];
    } on PlatformException catch (e, st) {
      dev.log('peekPendingNotifications failed: ${e.code}', name: _logName, error: e, stackTrace: st);
      return const [];
    } on MissingPluginException catch (e, st) {
      dev.log('peekPendingNotifications missing plugin', name: _logName, error: e, stackTrace: st);
      return const [];
    }
  }

  static Future<void> ackPending(MethodChannel channel, List<String> ids) async {
    if (ids.isEmpty || !canUseAndroidChannel) return;
    await invokeBool(channel, 'ackPendingNotifications', {'ids': ids});
  }
}
