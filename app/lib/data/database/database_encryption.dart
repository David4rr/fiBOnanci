import 'dart:io';
import 'dart:isolate';
import 'package:drift/drift.dart';
import 'package:drift/native.dart';
import 'package:sqlite3/sqlite3.dart';

import '../../core/native_bridge/security_bridge.dart';

/// Opens and migrates SQLite files encrypted via `sqlite3mc` with fail-fast validation.
class DatabaseEncryption {
  DatabaseEncryption._();

  static final _hexKeyRx = RegExp(r'^[0-9a-fA-F]{64}$');
  static const List<int> _sqliteHeaderBytes = [
    83, 81, 76, 105, 116, 101, 32, 102, 111, 114, 109, 97, 116, 32, 51, 0,
  ];

  static String escapeKey(String key) => key.replaceAll("'", "''");

  static void validateKey(String key) {
    if (!_hexKeyRx.hasMatch(key)) {
      throw ArgumentError('Database encryption key must be a 64-character hex string.');
    }
  }

  static bool _matchesSqliteHeader(List<int> header) {
    if (header.length < 16) return false;
    for (var i = 0; i < 16; i++) {
      if (header[i] != _sqliteHeaderBytes[i]) return false;
    }
    return true;
  }

  static void _assertCipherSupported(Database rawDb) {
    final rows = rawDb.select('PRAGMA cipher;');
    final cipher = rows.isNotEmpty && rows.first.values.isNotEmpty
        ? rows.first.values.first?.toString().trim()
        : null;
    if (cipher == null || cipher.isEmpty) {
      throw StateError('SQLite encryption cipher extension (sqlite3mc) is not active.');
    }
  }

  static bool isPlaintextSqliteFile(File file) {
    if (!file.existsSync() || file.lengthSync() < 16) return false;
    final raf = file.openSync(mode: FileMode.read);
    try {
      return _matchesSqliteHeader(raf.readSync(16));
    } finally {
      raf.closeSync();
    }
  }

  static Future<bool> isPlaintextSqliteFileAsync(File file) async {
    if (!await file.exists() || await file.length() < 16) return false;
    final raf = await file.open(mode: FileMode.read);
    try {
      return _matchesSqliteHeader(await raf.read(16));
    } finally {
      await raf.close();
    }
  }

  static void migratePlaintextToEncryptedIfNeeded(File file, String key) {
    validateKey(key);
    if (!isPlaintextSqliteFile(file)) return;
    final escaped = escapeKey(key);
    final rawDb = sqlite3.open(file.path);
    try {
      _assertCipherSupported(rawDb);
      rawDb.execute('PRAGMA wal_checkpoint(TRUNCATE);');
      rawDb.execute("PRAGMA rekey = '$escaped';");
    } finally {
      rawDb.close();
    }
    for (final suffix in const ['-wal', '-shm']) {
      final companion = File('${file.path}$suffix');
      if (companion.existsSync()) companion.deleteSync();
    }
    if (isPlaintextSqliteFile(file)) {
      throw StateError('Database plaintext migration failed: header remains unencrypted.');
    }
  }

  static void applyKey(Database rawDb, String key) {
    validateKey(key);
    _assertCipherSupported(rawDb);
    final escaped = escapeKey(key);
    rawDb.execute("PRAGMA key = '$escaped';");
    // Fail fast immediately when opening an existing database with the wrong key.
    rawDb.select('SELECT count(*) FROM sqlite_master;');
  }

  static QueryExecutor openEncryptedFile(
    File file, {
    String? overrideKey,
    bool background = true,
  }) {
    return LazyDatabase(() async {
      final key = overrideKey ?? await SecurityBridge.getDatabaseEncryptionKey();
      validateKey(key);
      if (await isPlaintextSqliteFileAsync(file)) {
        final path = file.path;
        await Isolate.run(() => migratePlaintextToEncryptedIfNeeded(File(path), key));
      }
      return background
          ? NativeDatabase.createInBackground(file, setup: (rawDb) => applyKey(rawDb, key))
          : NativeDatabase(file, setup: (rawDb) => applyKey(rawDb, key));
    });
  }
}
