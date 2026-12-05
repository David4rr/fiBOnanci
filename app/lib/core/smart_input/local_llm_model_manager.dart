import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

class LocalLlmPreset {
  final String id;
  final String name;
  final String sizeLabel;
  final String fileName;
  final String defaultUrl;
  final int minRamMb;
  final int requiredStorageMb;

  const LocalLlmPreset({
    required this.id,
    required this.name,
    required this.sizeLabel,
    required this.fileName,
    required this.defaultUrl,
    required this.minRamMb,
    required this.requiredStorageMb,
  });
}

/// Manages local MediaPipe `.task` / `.bin` LLM model downloads & storage.
class LocalLlmModelManager {
  static String? lastDownloadError;

  static const List<LocalLlmPreset> presets = [
    LocalLlmPreset(
      id: 'qwen25_05b',
      name: 'Qwen 2.5 0.5B Instruct (Ringan)',
      sizeLabel: '~580 MB',
      fileName: 'qwen2.5-0.5b-instruct-q8.task',
      defaultUrl: 'https://huggingface.co/litert-community/Qwen2.5-0.5B-Instruct/resolve/main/Qwen2.5-0.5B-Instruct_multi-prefill-seq_q8_ekv1280.task',
      minRamMb: 3600,
      requiredStorageMb: 750,
    ),
    LocalLlmPreset(
      id: 'qwen25_15b',
      name: 'Qwen 2.5 1.5B Instruct (Akurat)',
      sizeLabel: '~1.5 GB',
      fileName: 'qwen2.5-1.5b-instruct-q8.task',
      defaultUrl: 'https://huggingface.co/litert-community/Qwen2.5-1.5B-Instruct/resolve/main/Qwen2.5-1.5B-Instruct_multi-prefill-seq_q8_ekv1280.task',
      minRamMb: 5500,
      requiredStorageMb: 1800,
    ),
  ];

  static Future<Directory?> resolveModelsDir({bool create = true}) async {
    if (kIsWeb || Platform.environment.containsKey('FLUTTER_TEST')) return null;
    final docs = await getApplicationDocumentsDirectory();
    final dir = Directory(p.join(docs.path, 'llm_models'));
    if (create && !await dir.exists()) await dir.create(recursive: true);
    return dir;
  }

  static Future<String?> importLocalFile(String sourcePath) async {
    final src = File(sourcePath);
    if (!await src.exists()) return null;
    final dir = await resolveModelsDir(create: true);
    if (dir == null) return null;
    final dest = File(p.join(dir.path, p.basename(sourcePath)));
    if (p.normalize(src.path) == p.normalize(dest.path)) return dest.path;
    await src.copy(dest.path);
    return dest.path;
  }

  static Future<String?> downloadModel({
    required String url,
    required String fileName,
    required void Function(double progress, int receivedBytes, int totalBytes) onProgress,
    bool Function()? isCancelled,
  }) async {
    lastDownloadError = null;
    var currentUri = Uri.tryParse(url.trim());
    if (currentUri == null || !currentUri.hasScheme) {
      lastDownloadError = 'URL model tidak valid';
      return null;
    }
    final dir = await resolveModelsDir(create: true);
    if (dir == null) {
      lastDownloadError = 'Direktori penyimpanan tidak tersedia';
      return null;
    }

    final tempFile = File(p.join(dir.path, '$fileName.part'));
    final finalFile = File(p.join(dir.path, fileName));
    final client = HttpClient()..connectionTimeout = const Duration(seconds: 25);
    IOSink? sink;
    try {
      HttpClientResponse? res;
      for (int hop = 0; hop < 5; hop++) {
        final req = await client.getUrl(currentUri!);
        req.followRedirects = false;
        req.headers.set(HttpHeaders.userAgentHeader, 'fiBOnanci-Android/1.0');
        final candidate = await req.close();
        if (candidate.statusCode >= 300 && candidate.statusCode < 400) {
          final loc = candidate.headers.value(HttpHeaders.locationHeader);
          await candidate.drain<void>();
          if (loc == null || loc.isEmpty) break;
          currentUri = currentUri.resolve(loc);
          continue;
        }
        res = candidate;
        break;
      }
      if (res == null || res.statusCode < 200 || res.statusCode >= 300) {
        lastDownloadError = res == null ? 'Redirect gagal' : 'HTTP ${res.statusCode} (${res.statusCode == 401 || res.statusCode == 403 ? 'model butuh akses/token' : 'gagal mengunduh'})';
        return null;
      }

      final total = res.contentLength;
      var received = 0;
      sink = tempFile.openWrite();

      await for (final chunk in res) {
        if (isCancelled?.call() == true) {
          await sink.close();
          if (await tempFile.exists()) await tempFile.delete();
          return null;
        }
        sink.add(chunk);
        received += chunk.length;
        final prog = total > 0 ? (received / total).clamp(0.0, 1.0) : 0.0;
        onProgress(prog, received, total);
      }

      await sink.flush();
      await sink.close();
      if (await finalFile.exists()) await finalFile.delete();
      await tempFile.rename(finalFile.path);
      return finalFile.path;
    } catch (e) {
      lastDownloadError = e.toString();
      try { await sink?.close(); } catch (_) {}
      try { if (await tempFile.exists()) await tempFile.delete(); } catch (_) {}
      return null;
    } finally {
      client.close(force: true);
    }
  }

  static Future<void> deleteModel(String? path) async {
    if (path == null || path.trim().isEmpty) return;
    try {
      final file = File(path);
      if (await file.exists()) await file.delete();
    } catch (_) {}
  }
}
