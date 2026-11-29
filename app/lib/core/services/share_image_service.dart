import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

/// Captures a [RepaintBoundary] widget to a high-DPI PNG in temp storage
/// and opens the native OS share sheet.
class ShareImageService {
  ShareImageService._();

  static Future<bool> shareBoundaryAsPng({
    required GlobalKey boundaryKey,
    required String fileNamePrefix,
    String? shareText,
    String? subject,
    double pixelRatio = 3.0,
  }) async {
    final renderObject = boundaryKey.currentContext?.findRenderObject();
    if (renderObject is! RenderRepaintBoundary) return false;

    final image = await renderObject.toImage(pixelRatio: pixelRatio);
    final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    if (byteData == null) return false;

    final tempDir = await getTemporaryDirectory();
    final ts = DateTime.now().millisecondsSinceEpoch;
    final file = File('${tempDir.path}/${fileNamePrefix}_$ts.png');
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
