import 'dart:developer' as dev;
import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

/// Captures a [RepaintBoundary] widget to a high-DPI PNG in an isolated temp folder
/// and opens the native OS share sheet.
class ShareImageService {
  ShareImageService._();

  static const _logName = 'fibonanci.share.image';
  static const _subDirName = 'share_exports';
  static const Duration _maxTempAge = Duration(hours: 24);
  static final RegExp _unsafePrefixRx = RegExp(r'[^a-zA-Z0-9_-]');
  static final RegExp _edgeUnderscoreRx = RegExp(r'^_+|_+$');

  /// Sanitizes a filename prefix to plain ASCII slug characters and rejects traversal inputs.
  static String sanitizePrefix(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty || trimmed.contains('/') || trimmed.contains(r'\') || trimmed.contains('..')) {
      throw ArgumentError.value(raw, 'fileNamePrefix', 'Invalid share filename prefix.');
    }
    final cleaned = trimmed.replaceAll(_unsafePrefixRx, '_').replaceAll(_edgeUnderscoreRx, '');
    if (cleaned.isEmpty) {
      throw ArgumentError.value(raw, 'fileNamePrefix', 'Share filename prefix has no valid characters.');
    }
    return cleaned;
  }

  static Future<void> _pruneStaleExports(Directory dir, DateTime now) async {
    try {
      await for (final entity in dir.list(followLinks: false)) {
        if (entity is! File || p.extension(entity.path).toLowerCase() != '.png') continue;
        final modified = (await entity.stat()).modified;
        if (now.difference(modified) > _maxTempAge) {
          await entity.delete();
        }
      }
    } on FileSystemException catch (e) {
      dev.log('Share export prune skipped: ${e.runtimeType}', name: _logName);
    }
  }

  static Future<bool> shareBoundaryAsPng({
    required GlobalKey boundaryKey,
    required String fileNamePrefix,
    String? shareText,
    String? subject,
    double pixelRatio = 3.0,
  }) async {
    final safePrefix = sanitizePrefix(fileNamePrefix);
    final renderObject = boundaryKey.currentContext?.findRenderObject();
    if (renderObject is! RenderRepaintBoundary) return false;

    final image = await renderObject.toImage(pixelRatio: pixelRatio);
    final ByteData? byteData;
    try {
      byteData = await image.toByteData(format: ui.ImageByteFormat.png);
    } finally {
      image.dispose();
    }
    if (byteData == null) return false;

    final tempDir = await getTemporaryDirectory();
    final exportDir = Directory(p.join(tempDir.path, _subDirName));
    if (!await exportDir.exists()) await exportDir.create(recursive: true);
    final now = DateTime.now();
    await _pruneStaleExports(exportDir, now);

    final canonDir = await exportDir.resolveSymbolicLinks();
    final targetPath = p.join(canonDir, '${safePrefix}_${now.millisecondsSinceEpoch}.png');
    if (!p.isWithin(canonDir, targetPath)) {
      throw ArgumentError('Resolved share file escapes temporary export directory.');
    }
    final file = File(targetPath);
    await file.writeAsBytes(byteData.buffer.asUint8List(), flush: true);

    await SharePlus.instance.share(
      ShareParams(
        files: [XFile(file.path, mimeType: 'image/png')],
        text: shareText,
        subject: subject,
      ),
    );
    return true;
  }
}
