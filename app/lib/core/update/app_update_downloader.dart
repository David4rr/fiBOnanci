import 'dart:async';
import 'dart:developer' as dev;
import 'package:flutter/services.dart';

import 'app_update_service.dart';

class DownloadProgressInfo {
  final String status;
  final int bytesDownloaded;
  final int totalBytes;
  final double progress;

  const DownloadProgressInfo({
    required this.status,
    required this.bytesDownloaded,
    required this.totalBytes,
    required this.progress,
  });

  bool get isCompleted => status == 'successful' || progress >= 1.0;
  bool get isFailed => status == 'failed';
  bool get isRunning => status == 'running' || status == 'pending';

  String get formattedDownloaded => '${(bytesDownloaded / (1024 * 1024)).toStringAsFixed(1)} MB';
  String get formattedTotal => totalBytes > 0 ? '${(totalBytes / (1024 * 1024)).toStringAsFixed(1)} MB' : '';
  String get percentageText => '${(progress * 100).clamp(0, 100).toInt()}%';

  factory DownloadProgressInfo.fromMap(Map<dynamic, dynamic> map) {
    final status = map['status']?.toString() ?? 'unknown';
    final downloaded = (map['bytesDownloaded'] as num?)?.toInt() ?? 0;
    final total = (map['totalBytes'] as num?)?.toInt() ?? -1;
    final prog = (map['progress'] as num?)?.toDouble() ?? 0.0;
    return DownloadProgressInfo(
      status: status,
      bytesDownloaded: downloaded,
      totalBytes: total,
      progress: prog,
    );
  }
}

class AppUpdateDownloader {
  static const _logName = 'fibonanci.update.downloader';
  static const _channel = MethodChannel('com.fibonanci.app/notification_service');

  static Future<int> startDownload(String url, {String? fileName}) async {
    if (!AppUpdateService.isTrustedReleaseUrl(url)) {
      dev.log('Blocked APK download from untrusted URL', name: _logName);
      return -1;
    }
    try {
      final res = await _channel.invokeMethod<int>('downloadApk', {
        'url': url,
        'fileName': fileName ?? 'fiBOnanci-update.apk',
      });
      return res ?? -1;
    } on PlatformException catch (e, st) {
      dev.log('downloadApk failed: ${e.code}', name: _logName, error: e, stackTrace: st);
      return -1;
    } on MissingPluginException {
      return -1;
    }
  }

  static Future<DownloadProgressInfo?> getProgress(int downloadId) async {
    try {
      final res = await _channel.invokeMapMethod<String, dynamic>('getDownloadProgress', {
        'downloadId': downloadId,
      });
      if (res == null) return null;
      return DownloadProgressInfo.fromMap(res);
    } on PlatformException catch (e, st) {
      dev.log('getDownloadProgress failed: ${e.code}', name: _logName, error: e, stackTrace: st);
      return null;
    } on MissingPluginException {
      return null;
    }
  }

  static Future<bool> install(int downloadId, {String? expectedSha256}) async {
    try {
      final args = <String, dynamic>{
        'downloadId': downloadId,
        if (expectedSha256 != null && expectedSha256.trim().isNotEmpty)
          'expectedSha256': expectedSha256.trim(),
      };
      return (await _channel.invokeMethod<bool>('installApk', args)) ?? false;
    } on PlatformException catch (e, st) {
      dev.log('installApk failed: ${e.code}', name: _logName, error: e, stackTrace: st);
      return false;
    } on MissingPluginException {
      return false;
    }
  }

  static Stream<DownloadProgressInfo> trackProgress(int downloadId) async* {
    while (true) {
      final p = await getProgress(downloadId);
      if (p != null) {
        yield p;
        if (p.isCompleted || p.isFailed) break;
      }
      await Future.delayed(const Duration(milliseconds: 350));
    }
  }
}
