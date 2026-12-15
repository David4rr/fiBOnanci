import 'dart:convert';
import 'dart:developer' as dev;
import 'dart:io';
import 'dart:isolate';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

import '../../../bloc/finance/finance_bloc.dart';
import '../../../bloc/finance/finance_event.dart';
import '../../../bloc/finance/finance_state.dart';
import '../../screens/onboarding/onboarding_import_modal.dart';
import 'backup_export_modal.dart';
import 'backup_password_prompt_modal.dart';
import 'settings_backup_saver.dart';

export 'settings_backup_saver.dart' show BackupExportCancelledException;

class SettingsBackupHelper {
  SettingsBackupHelper._();

  static const _logName = 'fibonanci.backup.files';
  static const _allowedExtensions = {'.json', '.fib', '.csv', '.xls'};
  static final _controlCharRx = RegExp(r'[\u0000-\u001F\u007F]');

  @visibleForTesting
  static Future<List<Directory>> Function()? candidateDirsOverride;

  @visibleForTesting
  static Future<T> Function<T>(T Function() action)? ioRunnerOverride;

  /// Executes CPU/disk-bound backup work in a background isolate (injectable in tests).
  static Future<T> runBackground<T>(T Function() action) =>
      ioRunnerOverride != null ? ioRunnerOverride!(action) : Isolate.run(action);

  static Future<T> _runIo<T>(T Function() action) => runBackground(action);

  /// Validates that [fileName] is a single plain filename with an approved export extension.
  static String validateFileName(String fileName) {
    final trimmed = fileName.trim();
    if (trimmed.isEmpty ||
        _controlCharRx.hasMatch(trimmed) ||
        trimmed.contains('/') ||
        trimmed.contains(r'\') ||
        trimmed.contains('..') ||
        p.basename(trimmed) != trimmed) {
      throw ArgumentError.value(fileName, 'fileName', 'Invalid export filename.');
    }
    final ext = p.extension(trimmed).toLowerCase();
    if (!_allowedExtensions.contains(ext)) {
      throw ArgumentError.value(fileName, 'fileName', 'Unsupported export file extension.');
    }
    return trimmed;
  }

  static Future<List<Directory>> getCandidateDirs() async {
    final override = candidateDirsOverride;
    if (override != null) return override();
    final rawPaths = <String>[];
    if (Platform.isAndroid) {
      rawPaths.addAll(const ['/storage/emulated/0/Download', '/storage/emulated/0/Documents']);
      try {
        final extDirs = await getExternalStorageDirectories(type: StorageDirectory.downloads);
        if (extDirs != null) rawPaths.addAll(extDirs.map((d) => d.path));
      } on Object catch (e) {
        dev.log('External downloads dir unavailable (${e.runtimeType})', name: _logName);
      }
    }
    final appDocs = await getApplicationDocumentsDirectory();
    rawPaths.add(appDocs.path);
    return [for (final path in rawPaths) Directory(path)];
  }

  static Future<Directory> resolveExportDir() async {
    final dirs = await getCandidateDirs();
    if (dirs.isEmpty) throw const FileSystemException('No writable export directory available.');
    return dirs.first;
  }

  static List<String> _scanDirPathsSync(List<String> dirPaths) {
    final entries = <(String path, DateTime modified)>[];
    final seenCanonical = <String>{};
    for (final rawDir in dirPaths) {
      final dir = Directory(rawDir);
      try {
        if (!dir.existsSync()) continue;
        final canonicalDir = dir.resolveSymbolicLinksSync();
        for (final entity in dir.listSync(followLinks: false)) {
          if (entity is! File) continue;
          final ext = p.extension(entity.path).toLowerCase();
          if (ext != '.json' && ext != '.fib') continue;
          try {
            final canonicalFile = entity.resolveSymbolicLinksSync();
            if (!p.isWithin(canonicalDir, canonicalFile)) continue;
            if (!seenCanonical.add(canonicalFile)) continue;
            entries.add((canonicalFile, entity.statSync().modified));
          } on FileSystemException {
            continue;
          }
        }
      } on FileSystemException {
        continue;
      }
    }
    entries.sort((a, b) => b.$2.compareTo(a.$2));
    return [for (final e in entries) e.$1];
  }

  static Future<List<File>> scanBackupFiles() async {
    final dirPaths = [for (final d in await getCandidateDirs()) d.path];
    final paths = await _runIo(() => _scanDirPathsSync(dirPaths));
    return [for (final path in paths) File(path)];
  }

  static String _writeAtomicSync(List<String> dirPaths, String safeName, String content) {
    FileSystemException? lastError;
    for (final rawDir in dirPaths) {
      final dir = Directory(rawDir);
      try {
        if (!dir.existsSync()) dir.createSync(recursive: true);
        final canonicalDir = dir.resolveSymbolicLinksSync();
        final targetPath = p.join(canonicalDir, safeName);
        if (!p.isWithin(canonicalDir, targetPath)) {
          throw ArgumentError.value(safeName, 'fileName', 'Export path escapes target directory.');
        }
        final tempFile = File('$targetPath.tmp_${DateTime.now().microsecondsSinceEpoch}');
        tempFile.writeAsStringSync(content, flush: true);
        return tempFile.renameSync(targetPath).path;
      } on FileSystemException catch (e) {
        lastError = e;
      }
    }
    throw lastError ?? FileSystemException('No writable export directory available.', safeName);
  }

  static Future<String> saveExportFile(String fileName, String content) async {
    final safeName = validateFileName(fileName);
    if (SettingsBackupSaver.shouldUseSystemPicker(hasDirOverride: candidateDirsOverride != null)) {
      return SettingsBackupSaver.saveViaSystemPicker(safeName, content);
    }
    final dirPaths = [for (final d in await getCandidateDirs()) d.path];
    return _runIo(() => _writeAtomicSync(dirPaths, safeName, content));
  }

  static const int maxImportBytes = 25 * 1024 * 1024;

  static String _readValidatedFileSync(String path, int maxBytes) {
    if (FileSystemEntity.typeSync(path, followLinks: false) == FileSystemEntityType.link) {
      throw const FormatException('Tautan simbolik tidak diizinkan untuk impor cadangan.');
    }
    final file = File(path);
    if (file.lengthSync() > maxBytes) {
      throw const FormatException('Ukuran berkas melebihi batas maksimum 25 MB.');
    }
    return file.readAsStringSync();
  }

  /// Reads a user-picked backup file after rejecting symlinks and payloads exceeding [maxBytes].
  static Future<String> readValidatedBackupSource({
    String? path,
    required Future<Uint8List> Function() readBytes,
    int maxBytes = maxImportBytes,
  }) async {
    if (path != null) {
      return _runIo(() => _readValidatedFileSync(path, maxBytes));
    }
    final bytes = await readBytes();
    if (bytes.length > maxBytes) {
      throw const FormatException('Ukuran berkas melebihi batas maksimum 25 MB.');
    }
    return utf8.decode(bytes);
  }

  static Future<void> exportJsonBackup(BuildContext context, FinanceState state) async {
    final repository = context.read<FinanceBloc>().repository;
    await BackupPasswordPromptModal.show(
      context,
      onConfirmed: (password) async {
        if (!context.mounted) return;
        await BackupExportModal.show(context, state: state, password: password, repository: repository);
      },
    );
  }

  static Future<void> importJsonBackup(BuildContext context, FinanceState state) async {
    await OnboardingImportModal.show(
      context,
      onImportSuccess: () {
        if (!context.mounted) return;
        context.read<FinanceBloc>().add(const LoadFinanceData());
      },
    );
  }
}
