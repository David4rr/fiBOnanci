import 'dart:async';
import 'dart:developer' as developer;
import 'dart:io';
import '../services/runtime_env.dart';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:uuid/uuid.dart';

import '../../data/database/app_database.dart';

/// Manages profile-partitioned, symlink-safe local storage of Celengan Impian
/// wishlist photos under `app_pockets/<profileId>/`.
class PocketImageStorage {
  static const String _dirName = 'app_pockets';
  static final RegExp _profileIdRx = RegExp(r'^[a-zA-Z0-9_-]{1,64}$');
  static const Set<String> _allowedExts = {'.jpg', '.jpeg', '.png', '.webp', '.heic', '.heif', '.gif'};
  static Directory? _customBaseDir;
  static Future<void> _queue = Future<void>.value();

  @visibleForTesting
  static void setBaseDirForTest(Directory? dir) => _customBaseDir = dir;

  static Future<T> _serialized<T>(Future<T> Function() action) {
    final next = _queue.then((_) => action(), onError: (_) => action());
    _queue = next.then<void>((_) {}, onError: (_) {});
    return next;
  }

  static void _validateProfileId(String profileId) {
    if (!_profileIdRx.hasMatch(profileId)) {
      throw ArgumentError.value(profileId, 'profileId', 'ID profil gambar kantong tidak valid.');
    }
  }

  static Future<Directory?> _resolveRootDir({required bool create}) async {
    final Directory base;
    if (_customBaseDir != null) {
      base = _customBaseDir!;
    } else if (RuntimeEnv.isWebOrTest) {
      return null;
    } else {
      try {
        base = await getApplicationDocumentsDirectory();
      } on Object catch (e, st) {
        developer.log('Failed to resolve documents directory', name: 'PocketImageStorage', error: e, stackTrace: st);
        rethrow;
      }
    }
    final dir = Directory(p.join(base.path, _dirName));
    if (create && !await dir.exists()) await dir.create(recursive: true);
    return dir;
  }

  static Future<String> _canonicalExistingOrChild(String targetPath) async {
    final type = await FileSystemEntity.type(targetPath, followLinks: false);
    if (type == FileSystemEntityType.notFound) {
      final parent = Directory(p.dirname(targetPath));
      if (!await parent.exists()) return p.normalize(targetPath);
      return p.join(await parent.resolveSymbolicLinks(), p.basename(targetPath));
    }
    if (type == FileSystemEntityType.link) {
      return File(targetPath).resolveSymbolicLinks();
    }
    return File(targetPath).resolveSymbolicLinks();
  }

  static Future<String?> savePocketImage(String sourcePath, {required String profileId}) async {
    _validateProfileId(profileId);
    return _serialized(() async {
      final source = File(sourcePath);
      if (!await source.exists()) {
        throw FileSystemException('Berkas gambar sumber tidak ditemukan.', sourcePath);
      }
      final root = await _resolveRootDir(create: true);
      if (root == null) return null;
      final profileDir = Directory(p.join(root.path, profileId));
      if (!await profileDir.exists()) await profileDir.create(recursive: true);

      final canonicalRoot = await root.resolveSymbolicLinks();
      final canonicalProfile = await profileDir.resolveSymbolicLinks();
      if (!p.isWithin(canonicalRoot, canonicalProfile)) {
        throw ArgumentError('Direktori gambar profil berada di luar penyimpanan yang diizinkan.');
      }
      final rawExt = p.extension(sourcePath).toLowerCase();
      final ext = _allowedExts.contains(rawExt) ? rawExt : '.jpg';
      final destPath = p.join(canonicalProfile, '${const Uuid().v4()}$ext');
      try {
        final copied = await source.copy(destPath);
        return copied.path;
      } on FileSystemException catch (e, st) {
        developer.log('Failed to copy pocket image', name: 'PocketImageStorage', error: e, stackTrace: st);
        rethrow;
      }
    });
  }

  static Future<void> deletePocketImage(String? imagePath) {
    if (imagePath == null || imagePath.trim().isEmpty) return Future<void>.value();
    return _serialized(() async {
      final root = await _resolveRootDir(create: false);
      if (root == null || !await root.exists()) return;
      final canonicalRoot = await root.resolveSymbolicLinks();
      final entityType = await FileSystemEntity.type(imagePath, followLinks: false);
      if (entityType == FileSystemEntityType.link) {
        throw ArgumentError('Menghapus symlink di luar kontrak penyimpanan ditolak.');
      }
      final canonicalFile = await _canonicalExistingOrChild(imagePath);
      if (!p.isWithin(canonicalRoot, canonicalFile)) {
        throw ArgumentError('Path gambar kantong berada di luar direktori yang diizinkan.');
      }
      if (entityType == FileSystemEntityType.notFound) return;
      try {
        await File(canonicalFile).delete();
      } on FileSystemException catch (e, st) {
        developer.log('Failed to delete pocket image', name: 'PocketImageStorage', error: e, stackTrace: st);
        rethrow;
      }
    });
  }

  static Future<void> pruneOrphanImages(List<PocketEntry> activePockets, {required String profileId}) async {
    _validateProfileId(profileId);
    return _serialized(() async {
      final root = await _resolveRootDir(create: false);
      if (root == null || !await root.exists()) return;
      final profileDir = Directory(p.join(root.path, profileId));
      if (!await profileDir.exists()) return;
      final canonicalRoot = await root.resolveSymbolicLinks();
      final canonicalProfile = await profileDir.resolveSymbolicLinks();
      if (!p.isWithin(canonicalRoot, canonicalProfile)) {
        throw ArgumentError('Direktori gambar profil berada di luar penyimpanan yang diizinkan.');
      }
      final activePaths = <String>{};
      for (final pk in activePockets) {
        if (pk.isDeleted || pk.profileId != profileId || pk.imagePath == null) continue;
        activePaths.add(await _canonicalExistingOrChild(pk.imagePath!));
      }
      try {
        await for (final entity in Directory(canonicalProfile).list(followLinks: false)) {
          if (entity is! File) continue;
          final canonicalEntity = await entity.resolveSymbolicLinks();
          if (p.isWithin(canonicalProfile, canonicalEntity) && !activePaths.contains(canonicalEntity)) {
            await entity.delete();
          }
        }
      } on FileSystemException catch (e, st) {
        developer.log('Failed to prune orphan pocket images', name: 'PocketImageStorage', error: e, stackTrace: st);
        rethrow;
      }
    });
  }
}
