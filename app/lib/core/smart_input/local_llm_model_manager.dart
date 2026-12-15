import 'dart:async';
import 'dart:developer' as dev;
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../storage/atomic_json_file.dart';
import 'local_llm_downloader.dart';
import 'local_llm_security.dart';

class LocalLlmPreset {
  final String id;
  final String name;
  final String sizeLabel;
  final String fileName;
  final String defaultUrl;
  final String? expectedSha256;
  final int minRamMb;
  final int requiredStorageMb;

  const LocalLlmPreset({
    required this.id,
    required this.name,
    required this.sizeLabel,
    required this.fileName,
    required this.defaultUrl,
    this.expectedSha256,
    required this.minRamMb,
    required this.requiredStorageMb,
  });
}

/// Manages local MediaPipe `.task` / `.bin` LLM model downloads & storage.
class LocalLlmModelManager {
  static const _logName = 'fibonanci.smart_input.model_manager';
  static String? lastDownloadError;

  @visibleForTesting
  static Directory? modelsDirOverride;

  @visibleForTesting
  static void resetForTest() {
    modelsDirOverride = null;
    lastDownloadError = null;
  }

  static const List<LocalLlmPreset> presets = [
    LocalLlmPreset(
      id: 'qwen25_05b',
      name: 'Qwen 2.5 0.5B Instruct (Ringan)',
      sizeLabel: '~580 MB',
      fileName: 'qwen2.5-0.5b-instruct-q8.task',
      defaultUrl: 'https://huggingface.co/litert-community/Qwen2.5-0.5B-Instruct/resolve/main/Qwen2.5-0.5B-Instruct_multi-prefill-seq_q8_ekv1280.task',
      expectedSha256: 'e608953f169aeb1bd7b9155fec2559825e08453fc209b84eda3a781ed0452fd2',
      minRamMb: 3600,
      requiredStorageMb: 750,
    ),
    LocalLlmPreset(
      id: 'qwen25_15b',
      name: 'Qwen 2.5 1.5B Instruct (Akurat)',
      sizeLabel: '~1.5 GB',
      fileName: 'qwen2.5-1.5b-instruct-q8.task',
      defaultUrl: 'https://huggingface.co/litert-community/Qwen2.5-1.5B-Instruct/resolve/main/Qwen2.5-1.5B-Instruct_multi-prefill-seq_q8_ekv1280.task',
      expectedSha256: '8d867a7c93a6acf2892f08e0174e2f6f351ad256b7e3cfb6d6cd9c89794b42e0',
      minRamMb: 5500,
      requiredStorageMb: 1800,
    ),
  ];

  static Future<Directory?> resolveModelsDir({bool create = true}) async {
    final override = modelsDirOverride;
    if (override != null) {
      if (create && !await override.exists()) await override.create(recursive: true);
      return override;
    }
    if (AtomicJsonFile.isDiskIoDisabled) return null;
    final docs = await getApplicationDocumentsDirectory();
    final dir = Directory(p.join(docs.path, 'llm_models'));
    if (create && !await dir.exists()) await dir.create(recursive: true);
    return dir;
  }

  static Future<String?> importLocalFile(String sourcePath, {int maxBytes = LocalLlmSecurity.maxModelBytes}) async {
    lastDownloadError = null;
    try {
      final clean = sourcePath.trim();
      if (clean.isEmpty || clean.contains('\x00')) {
        lastDownloadError = 'Path file model tidak valid.';
        return null;
      }
      final srcType = await FileSystemEntity.type(clean, followLinks: false);
      if (srcType != FileSystemEntityType.file) {
        lastDownloadError = 'File model tidak valid atau berupa symbolic link.';
        return null;
      }
      final src = File(await File(clean).resolveSymbolicLinks());
      final safeName = LocalLlmSecurity.sanitizeModelFileName(p.basename(src.path));
      final size = await src.length();
      if (size <= 0 || size > maxBytes) {
        lastDownloadError = 'Ukuran file model tidak sesuai batas yang diizinkan.';
        return null;
      }
      final dir = await resolveModelsDir(create: true);
      if (dir == null) {
        lastDownloadError = 'Direktori penyimpanan tidak tersedia.';
        return null;
      }
      final dest = await LocalLlmSecurity.resolveContainedTarget(dir, safeName);
      if (src.path == dest.path) return dest.path;
      final tmp = await LocalLlmSecurity.resolvePartFile(dir, dest);
      try {
        await src.copy(tmp.path);
        await tmp.rename(dest.path);
      } on Object {
        await LocalLlmDownloader.deleteIfExists(tmp);
        rethrow;
      }
      return dest.path;
    } on FormatException catch (e) {
      lastDownloadError = e.message;
      return null;
    } on Object catch (e, st) {
      lastDownloadError = 'Gagal mengimpor file model lokal.';
      dev.log('importLocalFile failed: ${e.runtimeType}', name: _logName, error: e, stackTrace: st);
      return null;
    }
  }

  static Future<String?> downloadModel({
    required String url,
    required String fileName,
    required void Function(double progress, int receivedBytes, int totalBytes) onProgress,
    bool Function()? isCancelled,
    String? expectedSha256,
    HttpClient? client,
    Future<List<InternetAddress>> Function(String host)? hostResolver,
    Duration perChunkTimeout = LocalLlmDownloader.defaultChunkTimeout,
    int maxBytes = LocalLlmSecurity.maxModelBytes,
  }) async {
    lastDownloadError = null;
    final String safeName;
    try {
      safeName = LocalLlmSecurity.sanitizeModelFileName(fileName);
    } on FormatException catch (e) {
      lastDownloadError = e.message;
      return null;
    }
    final sha = expectedSha256?.trim();
    if (sha != null && sha.isNotEmpty && !LocalLlmSecurity.isValidSha256(sha)) {
      lastDownloadError = 'Format checksum SHA-256 tidak valid.';
      return null;
    }
    final initialUri = Uri.tryParse(url.trim());
    if (initialUri == null) {
      lastDownloadError = 'URL model tidak valid.';
      return null;
    }
    final dir = await resolveModelsDir(create: true);
    if (dir == null) {
      lastDownloadError = 'Direktori penyimpanan tidak tersedia.';
      return null;
    }
    final result = await LocalLlmDownloader.download(
      initialUri: initialUri,
      modelsDir: dir,
      safeName: safeName,
      onProgress: onProgress,
      isCancelled: isCancelled,
      expectedSha256: sha,
      client: client,
      hostResolver: hostResolver,
      perChunkTimeout: perChunkTimeout,
      maxBytes: maxBytes,
    );
    lastDownloadError = result.error;
    return result.savedPath;
  }

  static Future<void> deleteModel(String? path) async {
    if (path == null || path.trim().isEmpty) return;
    try {
      final dir = await resolveModelsDir(create: false);
      if (dir == null || !await dir.exists()) return;
      final verified = await LocalLlmSecurity.verifyExistingContainedFile(dir, path);
      if (verified == null) {
        dev.log('Refused to delete path outside models directory', name: _logName);
        return;
      }
      await verified.delete();
    } on FileSystemException catch (e, st) {
      dev.log('deleteModel failed: ${e.runtimeType}', name: _logName, error: e, stackTrace: st);
    }
  }
}
