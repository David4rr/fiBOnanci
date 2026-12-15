import 'dart:async';
import 'dart:convert';
import 'dart:developer' as dev;
import 'dart:io';
import '../services/runtime_env.dart';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';

import '../native_bridge/notification_bridge.dart';
import 'sem_ver.dart';

class AppUpdateInfo {
  final String currentVersion;
  final String latestVersion;
  final bool hasUpdate;
  final String releaseNotes;
  final String? apkUrl;
  final String? apkSha256;
  final String htmlUrl;
  final DateTime? publishedAt;

  const AppUpdateInfo({
    required this.currentVersion,
    required this.latestVersion,
    required this.hasUpdate,
    required this.releaseNotes,
    this.apkUrl,
    this.apkSha256,
    required this.htmlUrl,
    this.publishedAt,
  });
}

class AppUpdateService {
  static const _logName = 'fibonanci.update.service';
  static const String fallbackVersion = '1.1.0';
  static const String repoOwner = 'David4rr';
  static const String repoName = 'fiBOnanci';
  static const String apiUrl = 'https://api.github.com/repos/$repoOwner/$repoName/releases/latest';
  static const String _defaultReleasesUrl = 'https://github.com/$repoOwner/$repoName/releases';
  static const int maxResponseBytes = 512 * 1024;
  static const Set<String> allowedReleaseHosts = {
    'github.com', 'objects.githubusercontent.com', 'release-assets.githubusercontent.com',
  };
  static final RegExp _sha256Rx = RegExp(r'\b([0-9a-fA-F]{64})\b');
  static final RegExp _exactSha256Rx = RegExp(r'^[0-9a-fA-F]{64}$');
  static final RegExp _universalRx = RegExp(r'(^|[-_.])universal(?=[-._]|$)');
  static final RegExp _leadingVRx = RegExp(r'^[vV]');

  static String _installedVersion = fallbackVersion;
  static String get currentVersion => _installedVersion;
  static bool _defaultSkipNetwork() => RuntimeEnv.isFlutterTest;

  @visibleForTesting
  static bool Function() skipNetworkInTestResolver = _defaultSkipNetwork;

  @visibleForTesting
  static void resetForTest() {
    _installedVersion = fallbackVersion;
    skipNetworkInTestResolver = _defaultSkipNetwork;
  }

  static Future<String> resolveInstalledVersion() async {
    if (kIsWeb || skipNetworkInTestResolver()) return _installedVersion;
    final native = (await NotificationBridge.getAppVersion())?.trim();
    if (native != null && SemVer.tryParse(native) != null) {
      _installedVersion = native.replaceFirst(_leadingVRx, '');
    }
    return _installedVersion;
  }

  static bool isTrustedReleaseUrl(String? raw) {
    final uri = raw == null || raw.trim().isEmpty ? null : Uri.tryParse(raw.trim());
    return uri != null && uri.scheme.toLowerCase() == 'https' && uri.userInfo.isEmpty && allowedReleaseHosts.contains(uri.host.toLowerCase());
  }

  static bool isNewerVersion(String latest, String current) {
    final l = SemVer.tryParse(latest);
    final c = SemVer.tryParse(current);
    return l != null && c != null && l.compareTo(c) > 0;
  }

  static String? extractAssetSha256(String releaseNotes, String assetFileName) {
    final needle = assetFileName.toLowerCase();
    for (final line in LineSplitter.split(releaseNotes)) {
      if (!line.toLowerCase().contains(needle)) continue;
      final match = _sha256Rx.firstMatch(line);
      if (match != null) return match.group(1)!.toLowerCase();
    }
    return null;
  }

  static Future<bool> verifyFileSha256(File file, String expectedHex) async {
    final normalized = expectedHex.trim().toLowerCase();
    if (!_exactSha256Rx.hasMatch(normalized) || !await file.exists()) return false;
    final digest = (await sha256.bind(file.openRead()).first).toString().toLowerCase();
    if (digest.length != normalized.length) return false;
    var diff = 0;
    for (var i = 0; i < digest.length; i++) {
      diff |= digest.codeUnitAt(i) ^ normalized.codeUnitAt(i);
    }
    return diff == 0;
  }

  static Future<AppUpdateInfo?> checkForUpdate({
    HttpClient? client,
    String? targetAbi,
    String? currentVersionOverride,
    Duration timeout = const Duration(seconds: 5),
  }) async {
    if (kIsWeb || (client == null && skipNetworkInTestResolver())) return null;
    final stopwatch = Stopwatch()..start();
    Duration remaining() {
      final left = timeout - stopwatch.elapsed;
      if (left <= Duration.zero) throw TimeoutException('Update check timed out.');
      return left;
    }

    final ownsClient = client == null;
    final httpClient = client ?? (HttpClient()..connectionTimeout = timeout);
    try {
      final request = await httpClient.getUrl(Uri.parse(apiUrl)).timeout(remaining());
      request.headers.set('Accept', 'application/vnd.github.v3+json');
      request.headers.set('User-Agent', 'fiBOnanci-App');
      final response = await request.close().timeout(remaining());
      if (response.statusCode != 200) return null;

      final decoded = jsonDecode(await _readBoundedUtf8(response, remaining));
      if (decoded is! Map) return null;
      final rawTag = (decoded['tag_name'] as String? ?? '').trim();
      if (SemVer.tryParse(rawTag) == null) return null;
      final latestVersion = rawTag.replaceFirst(_leadingVRx, '');

      final rawHtml = (decoded['html_url'] as String?)?.trim() ?? '';
      final htmlUrl = rawHtml.isEmpty ? _defaultReleasesUrl : rawHtml;
      if (!isTrustedReleaseUrl(htmlUrl)) {
        dev.log('Rejected untrusted release html_url', name: _logName);
        return null;
      }

      final notes = decoded['body'] as String? ?? 'Pembaruan stabilitas dan peningkatan performa.';
      final pub = decoded['published_at'] is String ? DateTime.tryParse(decoded['published_at'] as String) : null;
      final abi = targetAbi ?? (skipNetworkInTestResolver() ? null : await NotificationBridge.getDeviceAbi());
      final selected = _selectApkAsset(decoded['assets'], (abi ?? '').toLowerCase().trim());
      final activeVersion = (currentVersionOverride?.trim().isNotEmpty == true)
          ? currentVersionOverride!.trim().replaceFirst(_leadingVRx, '')
          : (ownsClient ? await resolveInstalledVersion() : _installedVersion);

      return AppUpdateInfo(
        currentVersion: activeVersion,
        latestVersion: latestVersion,
        hasUpdate: isNewerVersion(latestVersion, activeVersion),
        releaseNotes: notes,
        apkUrl: selected?.url,
        apkSha256: selected == null ? null : extractAssetSha256(notes, selected.name),
        htmlUrl: htmlUrl,
        publishedAt: pub,
      );
    } on Object catch (e, st) {
      dev.log('checkForUpdate failed: ${e.runtimeType}', name: _logName, error: e, stackTrace: st);
      return null;
    } finally {
      if (ownsClient) httpClient.close(force: true);
    }
  }

  static ({String name, String url})? _selectApkAsset(Object? assets, String abi) {
    if (assets is! List) return null;
    final abiRx = abi.isEmpty ? null : RegExp('(^|[-_.])' '${RegExp.escape(abi)}' r'(?!_64)(?=[-._]|$)');
    ({String name, String url})? abiMatch, universalMatch;
    for (final asset in assets.whereType<Map>()) {
      final rawName = (asset['name'] as String? ?? '').trim();
      final lower = rawName.toLowerCase();
      final url = (asset['browser_download_url'] as String?)?.trim();
      if (!lower.endsWith('.apk') || !isTrustedReleaseUrl(url)) continue;
      if (abiRx != null && abiRx.hasMatch(lower)) {
        abiMatch ??= (name: rawName, url: url!);
      } else if (_universalRx.hasMatch(lower)) {
        universalMatch ??= (name: rawName, url: url!);
      }
    }
    return abiMatch ?? universalMatch;
  }

  static Future<String> _readBoundedUtf8(Stream<List<int>> stream, Duration Function() remaining) async {
    final builder = BytesBuilder(copy: false);
    await for (final chunk in stream.timeout(remaining())) {
      if (builder.length + chunk.length > maxResponseBytes) {
        throw const FormatException('Release metadata exceeded maximum response size.');
      }
      builder.add(chunk);
    }
    return utf8.decode(builder.takeBytes());
  }
}
