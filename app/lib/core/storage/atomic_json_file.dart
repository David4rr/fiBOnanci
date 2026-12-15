import 'dart:async';
import 'dart:convert';
import 'dart:developer' as dev;
import 'dart:io';
import '../services/runtime_env.dart';

import 'package:flutter/foundation.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';

/// Shared serialized, atomic JSON file persistence helper.
class AtomicJsonFile {
  AtomicJsonFile._();

  static const _logName = 'fibonanci.storage.atomic_json';
  static final Map<String, Future<void>> _writeQueues = {};
  static int _tmpCounter = 0;

  static bool _defaultDiskIoDisabled() =>
      RuntimeEnv.isWebOrTest;

  /// Injectable gate allowing tests to override disk I/O availability without branching inline.
  @visibleForTesting
  static bool Function() diskIoDisabledResolver = _defaultDiskIoDisabled;

  static bool get isDiskIoDisabled => diskIoDisabledResolver();

  @visibleForTesting
  static void resetForTest() {
    diskIoDisabledResolver = _defaultDiskIoDisabled;
  }

  /// Awaits all currently queued atomic writes so test teardowns do not race directory deletion.
  @visibleForTesting
  static Future<void> flushPendingForTest() async {
    while (_writeQueues.isNotEmpty) {
      final snapshot = List<Future<void>>.from(_writeQueues.values);
      await Future.wait(snapshot.map((f) => f.catchError((_) {})));
    }
  }

  static Future<File?> resolveAppDocFile(String fileName, {File? customFile}) async {
    if (customFile != null) return customFile;
    if (diskIoDisabledResolver()) return null;
    try {
      final dir = await getApplicationDocumentsDirectory();
      return File(p.join(dir.path, fileName));
    } on Object catch (e, st) {
      dev.log('resolveAppDocFile($fileName) failed: ${e.runtimeType}', name: _logName, error: e, stackTrace: st);
      rethrow;
    }
  }

  static Future<String?> _readRawAfterDrain(File file) async {
    final pending = _writeQueues[p.normalize(file.absolute.path)];
    if (pending != null) {
      await pending.catchError((_) {});
    }
    if (!await file.exists()) return null;
    final raw = await file.readAsString();
    return raw.trim().isEmpty ? null : raw;
  }

  /// Reads and strictly validates a JSON object file after any queued write for that path drains.
  static Future<Map<String, dynamic>?> readJsonMap(File file) async {
    final raw = await _readRawAfterDrain(file);
    if (raw == null) return null;
    final decoded = jsonDecode(raw);
    if (decoded is! Map) {
      throw const FormatException('Preference JSON root must be an object.');
    }
    return Map<String, dynamic>.from(decoded);
  }

  /// Reads and strictly validates a JSON array file after any queued write for that path drains.
  static Future<List<dynamic>?> readJsonList(File file) async {
    final raw = await _readRawAfterDrain(file);
    if (raw == null) return null;
    final decoded = jsonDecode(raw);
    if (decoded is! List) {
      throw const FormatException('JSON root must be an array.');
    }
    return List<dynamic>.from(decoded);
  }

  /// Serializes writes targeting the same path and replaces the file via temp + flush + rename.
  static Future<void> writeJsonAtomic(File file, Map<String, dynamic> payload) =>
      _writeEncodedAtomic(file, jsonEncode(payload));

  /// Serializes JSON array writes targeting the same path via temp + flush + rename.
  static Future<void> writeJsonListAtomic(File file, List<dynamic> payload) =>
      _writeEncodedAtomic(file, jsonEncode(payload));

  static Future<void> _writeEncodedAtomic(File file, String encoded) {
    final key = p.normalize(file.absolute.path);
    final previous = _writeQueues[key];

    Future<void> performWrite() async {
      final parent = file.parent;
      if (!await parent.exists()) {
        await parent.create(recursive: true);
      }
      final tmp = File('${file.path}.${_tmpCounter++}.${DateTime.now().microsecondsSinceEpoch}.tmp');
      try {
        await tmp.writeAsString(encoded, flush: true);
        await tmp.rename(file.path);
      } on Object {
        if (await tmp.exists()) {
          try {
            await tmp.delete();
          } on FileSystemException catch (cleanupErr) {
            dev.log('Temp cleanup failed: ${cleanupErr.runtimeType}', name: _logName);
          }
        }
        rethrow;
      }
    }

    final next = previous == null ? performWrite() : previous.catchError((_) {}).then((_) => performWrite());

    _writeQueues[key] = next;
    next.then<void>((_) {}, onError: (Object _, StackTrace _) {}).whenComplete(() {
      if (identical(_writeQueues[key], next)) {
        _writeQueues.remove(key);
      }
    });
    return next;
  }
}
