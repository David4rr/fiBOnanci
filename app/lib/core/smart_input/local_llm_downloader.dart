import 'dart:async';
import 'dart:developer' as dev;
import 'dart:io';

import '../update/app_update_service.dart';
import 'local_llm_security.dart';

/// Result of a validated Local LLM HTTP download attempt.
class LocalLlmDownloadResult {
  final String? savedPath;
  final String? error;
  final bool cancelled;

  const LocalLlmDownloadResult({this.savedPath, this.error, this.cancelled = false});
}

/// Hardened HTTPS streaming downloader for `.task`/`.bin` Local LLM models.
class LocalLlmDownloader {
  LocalLlmDownloader._();

  static const _logName = 'fibonanci.smart_input.model_downloader';
  static const int maxRedirects = 5;
  static const Duration requestTimeout = Duration(seconds: 30);
  static const Duration defaultChunkTimeout = Duration(seconds: 30);

  static Future<LocalLlmDownloadResult> download({
    required Uri initialUri,
    required Directory modelsDir,
    required String safeName,
    required void Function(double progress, int receivedBytes, int totalBytes) onProgress,
    bool Function()? isCancelled,
    String? expectedSha256,
    HttpClient? client,
    Future<List<InternetAddress>> Function(String host)? hostResolver,
    Duration perChunkTimeout = defaultChunkTimeout,
    int maxBytes = LocalLlmSecurity.maxModelBytes,
  }) async {
    final File finalFile;
    final File tempFile;
    try {
      finalFile = await LocalLlmSecurity.resolveContainedTarget(modelsDir, safeName);
      tempFile = await LocalLlmSecurity.resolvePartFile(modelsDir, finalFile);
    } on Object catch (e, st) {
      dev.log('Invalid model destination: ${e.runtimeType}', name: _logName, error: e, stackTrace: st);
      return const LocalLlmDownloadResult(error: 'Tujuan penyimpanan model tidak valid.');
    }

    final ownsClient = client == null;
    final httpClient = client ?? (HttpClient()..connectionTimeout = requestTimeout);
    IOSink? sink;
    var startedWrite = false;
    var committed = false;
    try {
      final opened = await _openValidatedStream(httpClient, initialUri, hostResolver: hostResolver);
      if (opened.error != null) return LocalLlmDownloadResult(error: opened.error);
      final res = opened.response!;
      if (res.statusCode < 200 || res.statusCode >= 300) {
        await res.drain<void>();
        final reason = res.statusCode == 401 || res.statusCode == 403 ? 'akses ditolak' : 'gagal mengunduh';
        return LocalLlmDownloadResult(error: 'HTTP ${res.statusCode} ($reason).');
      }
      final total = res.contentLength;
      if (total > maxBytes) {
        await res.drain<void>();
        return const LocalLlmDownloadResult(error: 'Ukuran model melebihi batas maksimum.');
      }
      var received = 0;
      startedWrite = true;
      final activeSink = tempFile.openWrite();
      sink = activeSink;
      await for (final chunk in res.timeout(perChunkTimeout)) {
        if (isCancelled?.call() == true) {
          await activeSink.close();
          sink = null;
          return const LocalLlmDownloadResult(cancelled: true);
        }
        received += chunk.length;
        if (received > maxBytes) {
          await activeSink.close();
          sink = null;
          return const LocalLlmDownloadResult(error: 'Ukuran model melebihi batas maksimum.');
        }
        activeSink.add(chunk);
        final prog = total > 0 ? (received / total).clamp(0.0, 1.0) : 0.0;
        onProgress(prog, received, total);
      }
      await activeSink.flush();
      await activeSink.close();
      sink = null;
      if (received == 0) {
        return const LocalLlmDownloadResult(error: 'File model yang diunduh kosong.');
      }
      if (expectedSha256 != null &&
          expectedSha256.isNotEmpty &&
          !await AppUpdateService.verifyFileSha256(tempFile, expectedSha256)) {
        return const LocalLlmDownloadResult(error: 'Verifikasi integritas SHA-256 gagal.');
      }
      final verifiedFinal = await LocalLlmSecurity.resolveContainedTarget(modelsDir, safeName);
      await tempFile.rename(verifiedFinal.path);
      committed = true;
      return LocalLlmDownloadResult(savedPath: verifiedFinal.path);
    } on TimeoutException {
      return const LocalLlmDownloadResult(error: 'Koneksi unduhan habis waktu.');
    } on Object catch (e, st) {
      dev.log('download failed: ${e.runtimeType}', name: _logName, error: e, stackTrace: st);
      return const LocalLlmDownloadResult(error: 'Gagal mengunduh model. Periksa koneksi Anda.');
    } finally {
      if (sink != null) await sink.close().catchError((_) {});
      if (startedWrite && !committed) await deleteIfExists(tempFile);
      if (ownsClient) httpClient.close(force: true);
    }
  }

  static Future<({HttpClientResponse? response, String? error})> _openValidatedStream(
    HttpClient client,
    Uri initialUri, {
    Future<List<InternetAddress>> Function(String host)? hostResolver,
  }) async {
    var current = initialUri;
    for (var hop = 0; hop <= maxRedirects; hop++) {
      if (!await LocalLlmSecurity.validateDownloadUri(current, hostResolver: hostResolver)) {
        return (response: null, error: 'URL model harus HTTPS publik yang valid.');
      }
      final req = await client.getUrl(current).timeout(requestTimeout);
      req.followRedirects = false;
      req.maxRedirects = 0;
      req.headers.set(HttpHeaders.userAgentHeader, 'fiBOnanci-Android/1.0');
      final res = await req.close().timeout(requestTimeout);
      if (res.statusCode >= 300 && res.statusCode < 400) {
        final loc = res.headers.value(HttpHeaders.locationHeader);
        await res.drain<void>();
        if (loc == null || loc.trim().isEmpty || hop == maxRedirects) {
          return (response: null, error: 'Redirect gagal atau diblokir.');
        }
        final next = Uri.tryParse(loc.trim());
        if (next == null) {
          return (response: null, error: 'URL redirect tidak valid.');
        }
        current = current.resolveUri(next);
        continue;
      }
      return (response: res, error: null);
    }
    return (response: null, error: 'Redirect gagal atau diblokir.');
  }

  static Future<void> deleteIfExists(File file) async {
    try {
      if (await file.exists()) await file.delete();
    } on FileSystemException catch (e) {
      dev.log('Temp delete failed: ${e.runtimeType}', name: _logName);
    }
  }
}
