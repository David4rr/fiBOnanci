import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:path/path.dart' as p;

/// Thrown when the user dismisses Android's system "Save as" picker without saving.
class BackupExportCancelledException implements Exception {
  const BackupExportCancelledException();
}

/// Saves backup/export files through Android's Storage Access Framework (SAF)
/// so no legacy storage permissions are required on Android 8-16.
class SettingsBackupSaver {
  SettingsBackupSaver._();

  static Future<Uri?> Function({
    required String fileName,
    required Uint8List bytes,
    required String mimeType,
    String? dialogTitle,
  })? savePickerOverride;

  static String mimeTypeFor(String fileName) {
    switch (p.extension(fileName).toLowerCase()) {
      case '.csv':
        return 'text/csv';
      case '.xls':
        return 'application/vnd.ms-excel';
      case '.fib':
      case '.json':
      default:
        return 'application/json';
    }
  }

  static bool shouldUseSystemPicker({required bool hasDirOverride}) =>
      savePickerOverride != null || (!hasDirOverride && Platform.isAndroid);

  static Future<String> saveViaSystemPicker(String safeName, String content) async {
    final bytes = Uint8List.fromList(utf8.encode(content));
    final mime = mimeTypeFor(safeName);
    final picker = savePickerOverride ??
        ({
          required String fileName,
          required Uint8List bytes,
          required String mimeType,
          String? dialogTitle,
        }) =>
            FilePicker.saveFile(
              fileName: fileName,
              bytes: bytes,
              mimeType: mimeType,
              dialogTitle: dialogTitle,
            );
    final uri = await picker(
      fileName: safeName,
      bytes: bytes,
      mimeType: mime,
      dialogTitle: 'Simpan $safeName',
    );
    if (uri == null) throw const BackupExportCancelledException();
    return uri.toString();
  }

  static String sanitizeErrorDetail(Object error, int step) {
    final kind = error.runtimeType.toString();
    final raw = error is FileSystemException ? (error.osError?.message ?? error.message) : '';
    final clean = raw
        .replaceAll(RegExp(r'(/[^\s:;,)]+)+'), '<path>')
        .replaceAll(RegExp(r'[\r\n]+'), ' ')
        .trim();
    final short = clean.length > 80 ? '${clean.substring(0, 80)}...' : clean;
    final detail = short.isEmpty ? kind : '$kind: $short';
    return 'Gagal menyimpan berkas cadangan (Langkah $step • $detail).';
  }
}
