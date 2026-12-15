import 'dart:async';
import 'dart:developer' as dev;
import 'dart:io';

import 'package:path/path.dart' as p;

/// Security validators for Local LLM model URLs, filenames, and containment paths.
class LocalLlmSecurity {
  LocalLlmSecurity._();

  static const _logName = 'fibonanci.smart_input.model_security';
  static const int maxModelBytes = 3 * 1024 * 1024 * 1024;
  static final RegExp _safeFileNameRx = RegExp(r'^[A-Za-z0-9][A-Za-z0-9._-]*\.(task|bin)$', caseSensitive: false);
  static final RegExp _sha256Rx = RegExp(r'^[0-9a-fA-F]{64}$');
  static final RegExp _trailingDotRx = RegExp(r'\.+$');
  static final RegExp _numericLabelRx = RegExp(r'^(0x[0-9a-f]+|[0-9]+)$', caseSensitive: false);

  static String sanitizeModelFileName(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty ||
        trimmed.contains('\x00') ||
        trimmed.contains('/') ||
        trimmed.contains('\\') ||
        trimmed.contains('..') ||
        p.basename(trimmed) != trimmed ||
        !_safeFileNameRx.hasMatch(trimmed)) {
      throw const FormatException('Nama file model harus berakhiran .task atau .bin tanpa karakter berbahaya.');
    }
    return trimmed;
  }

  static bool isValidSha256(String raw) => _sha256Rx.hasMatch(raw.trim());

  static bool isDisallowedIp(InternetAddress addr) {
    if (addr.isLoopback || addr.isLinkLocal || addr.isMulticast) return true;
    final bytes = addr.rawAddress;
    if (bytes.length == 4) return _isDisallowedIpv4(bytes);
    if (bytes.length == 16) return _isDisallowedIpv6(bytes);
    return true;
  }

  static bool _isDisallowedIpv4(List<int> b) {
    final b0 = b[0];
    final b1 = b[1];
    if (b0 == 0 || b0 == 10 || b0 == 127) return true;
    if (b0 == 100 && b1 >= 64 && b1 <= 127) return true; // CGNAT 100.64.0.0/10
    if (b0 == 169 && b1 == 254) return true; // Link-local
    if (b0 == 172 && b1 >= 16 && b1 <= 31) return true; // RFC1918
    if (b0 == 192 && b1 == 168) return true; // RFC1918
    if (b0 >= 224) return true; // Multicast & reserved
    return false;
  }

  static bool _isDisallowedIpv6(List<int> b) {
    final allZero = b.every((x) => x == 0);
    if (allZero) return true; // ::
    final isV4Mapped = b.take(10).every((x) => x == 0) && b[10] == 0xff && b[11] == 0xff;
    if (isV4Mapped) return _isDisallowedIpv4(b.sublist(12));
    if ((b[0] & 0xfe) == 0xfc) return true; // ULA fc00::/7
    if (b[0] == 0xfe && (b[1] & 0xc0) == 0x80) return true; // Link-local fe80::/10
    if (b[0] == 0xff) return true; // Multicast ff00::/8
    return false;
  }

  static Future<bool> validateDownloadUri(
    Uri uri, {
    Future<List<InternetAddress>> Function(String host)? hostResolver,
    Duration lookupTimeout = const Duration(seconds: 5),
  }) async {
    if (uri.scheme.toLowerCase() != 'https' || uri.userInfo.isNotEmpty) return false;
    var host = uri.host.trim().toLowerCase().replaceFirst(_trailingDotRx, '');
    if (host.startsWith('[') && host.endsWith(']')) {
      host = host.substring(1, host.length - 1);
    }
    if (host.isEmpty ||
        host == 'localhost' ||
        host.endsWith('.localhost') ||
        host.endsWith('.local') ||
        host.endsWith('.internal')) {
      return false;
    }
    if (InternetAddress.tryParse(host) != null) return false;
    final labels = host.split('.');
    if (labels.every(_numericLabelRx.hasMatch)) return false;

    try {
      final resolver = hostResolver ?? InternetAddress.lookup;
      final addrs = await resolver(host).timeout(lookupTimeout);
      if (addrs.isEmpty || addrs.any(isDisallowedIp)) {
        dev.log('Blocked model host resolving to disallowed IP', name: _logName);
        return false;
      }
      return true;
    } on Object catch (e) {
      dev.log('Model host lookup failed: ${e.runtimeType}', name: _logName);
      return false;
    }
  }

  static Future<File> resolveContainedTarget(Directory baseDir, String safeFileName) async {
    final canonBase = await baseDir.resolveSymbolicLinks();
    final targetPath = p.join(canonBase, safeFileName);
    if (!p.isWithin(canonBase, targetPath)) {
      throw ArgumentError('Target model path escapes models directory.');
    }
    final type = await FileSystemEntity.type(targetPath, followLinks: false);
    if (type == FileSystemEntityType.link || type == FileSystemEntityType.directory) {
      throw ArgumentError('Existing target path is not a regular file.');
    }
    if (type == FileSystemEntityType.file) {
      final canonTarget = await File(targetPath).resolveSymbolicLinks();
      if (!p.isWithin(canonBase, canonTarget)) {
        throw ArgumentError('Existing target resolves outside models directory.');
      }
    }
    return File(targetPath);
  }

  static Future<File> resolvePartFile(Directory baseDir, File finalFile) async {
    final canonBase = await baseDir.resolveSymbolicLinks();
    final partPath = '${finalFile.path}.part';
    if (!p.isWithin(canonBase, partPath)) {
      throw ArgumentError('Temp model path escapes models directory.');
    }
    final type = await FileSystemEntity.type(partPath, followLinks: false);
    if (type == FileSystemEntityType.link || type == FileSystemEntityType.directory) {
      throw ArgumentError('Temp model path is not a regular file.');
    }
    return File(partPath);
  }

  static Future<File?> verifyExistingContainedFile(Directory baseDir, String rawPath) async {
    final trimmed = rawPath.trim();
    if (trimmed.isEmpty || trimmed.contains('\x00')) return null;
    final type = await FileSystemEntity.type(trimmed, followLinks: false);
    if (type != FileSystemEntityType.file) return null;
    final canonBase = await baseDir.resolveSymbolicLinks();
    final canonTarget = await File(trimmed).resolveSymbolicLinks();
    if (!p.isWithin(canonBase, canonTarget)) return null;
    return File(canonTarget);
  }
}
