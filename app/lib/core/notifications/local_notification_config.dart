import 'dart:ui';

import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest_all.dart' as tz;
import 'package:timezone/timezone.dart' as tz;

/// Channel constants, details builder, and timezone mapping for local notifications.
class LocalNotificationConfig {
  LocalNotificationConfig._();

  static const String channelId = 'fibonanci_bills_channel';
  static const String channelName = 'Pengingat Tagihan & Langganan';
  static const String channelDescription = 'Notifikasi offline pengingat jatuh tempo tagihan dan cicilan';

  static const InitializationSettings initSettings = InitializationSettings(
    android: AndroidInitializationSettings('ic_stat_fibonanci'),
    iOS: DarwinInitializationSettings(requestAlertPermission: false, requestBadgePermission: false, requestSoundPermission: false),
    macOS: DarwinInitializationSettings(requestAlertPermission: false, requestBadgePermission: false, requestSoundPermission: false),
  );

  static const AndroidNotificationChannel androidChannel = AndroidNotificationChannel(
    channelId, channelName, description: channelDescription, importance: Importance.high, enableVibration: true, playSound: true,
  );

  static const Map<int, String> _indonesianZonesByOffsetHours = {
    7: 'Asia/Jakarta',
    8: 'Asia/Makassar',
    9: 'Asia/Jayapura',
  };

  static tz.Location? resolveLocalLocation(Duration offset) {
    tz.initializeTimeZones();
    if (offset.inMinutes % 60 == 0) {
      final zoneName = _indonesianZonesByOffsetHours[offset.inHours];
      if (zoneName != null && tz.timeZoneDatabase.locations.containsKey(zoneName)) {
        return tz.getLocation(zoneName);
      }
    }
    return tz.timeZoneDatabase.locations.values
        .where((l) => l.currentTimeZone.offset == offset)
        .firstOrNull;
  }

  static NotificationDetails createNotificationDetails({
    required String title,
    required String body,
  }) =>
      NotificationDetails(
        android: AndroidNotificationDetails(
          channelId,
          channelName,
          channelDescription: channelDescription,
          importance: Importance.high,
          priority: Priority.high,
          icon: 'ic_stat_fibonanci',
          color: const Color(0xFF10B981),
          visibility: NotificationVisibility.private,
          styleInformation: BigTextStyleInformation(body, contentTitle: title),
        ),
      );
}
