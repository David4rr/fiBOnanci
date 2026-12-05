import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:uuid/uuid.dart';

import '../../data/database/app_database.dart';

/// Manages permanent local storage of Celengan Impian wishlist photos under `app_pockets/`.
class PocketImageStorage {
  static const String _dirName = 'app_pockets';
  static Directory? _customBaseDir;

  @visibleForTesting
  static void setBaseDirForTest(Directory? dir) => _customBaseDir = dir;

  static Future<Directory?> _resolvePocketsDir({bool create = true}) async {
    if (_customBaseDir != null) {
      final dir = Directory(p.join(_customBaseDir!.path, _dirName));
      if (create && !await dir.exists()) await dir.create(recursive: true);
      return dir;
    }
    if (kIsWeb || Platform.environment.containsKey('FLUTTER_TEST')) return null;
    try {
      final docs = await getApplicationDocumentsDirectory();
      final dir = Directory(p.join(docs.path, _dirName));
      if (create && !await dir.exists()) await dir.create(recursive: true);
      return dir;
    } catch (_) {
      return null;
    }
  }

  static Future<String?> savePocketImage(String sourcePath) async {
    final source = File(sourcePath);
    if (!await source.exists()) return null;
    final dir = await _resolvePocketsDir(create: true);
    if (dir == null) return null;

    final ext = p.extension(sourcePath).isNotEmpty ? p.extension(sourcePath) : '.jpg';
    final destPath = p.join(dir.path, '${const Uuid().v4()}$ext');
    final copied = await source.copy(destPath);
    return copied.path;
  }

  static Future<void> deletePocketImage(String? imagePath) async {
    if (imagePath == null || imagePath.trim().isEmpty) return;
    try {
      final dir = await _resolvePocketsDir(create: false);
      if (dir == null) return;
      final normalizedDir = p.normalize(dir.path);
      final normalizedFile = p.normalize(imagePath);
      if (!p.isWithin(normalizedDir, normalizedFile)) return;
      final file = File(normalizedFile);
      if (await file.exists()) await file.delete();
    } catch (_) {}
  }

  static Future<void> pruneOrphanImages(List<PocketEntry> activePockets) async {
    try {
      final dir = await _resolvePocketsDir(create: false);
      if (dir == null || !await dir.exists()) return;
      final activePaths = activePockets
          .where((pk) => !pk.isDeleted && pk.imagePath != null)
          .map((pk) => p.normalize(pk.imagePath!))
          .toSet();
      await for (final entity in dir.list()) {
        if (entity is File && !activePaths.contains(p.normalize(entity.path))) {
          await entity.delete();
        }
      }
    } catch (_) {}
  }
}
