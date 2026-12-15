import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';
import 'package:crypto/crypto.dart';
import 'package:encrypt/encrypt.dart' as enc;
import 'package:flutter/foundation.dart';

class InvalidBackupPasswordException implements Exception {
  final String message;
  const InvalidBackupPasswordException([this.message = 'Kata sandi cadangan salah atau berkas rusak.']);
  @override
  String toString() => message;
}

/// Encrypts local backup payloads with AES-256-CBC + HMAC-SHA256 (Encrypt-then-MAC).
/// Writes `fibonanci_vault_v2` (PBKDF2-HMAC-SHA256 + authenticated envelope metadata)
/// while retaining strict authenticated read support for legacy `fibonanci_vault_v1` files.
class BackupCipher {
  BackupCipher._();

  static const formatV1 = 'fibonanci_vault_v1';
  static const formatV2 = 'fibonanci_vault_v2';
  static const algorithm = 'AES-256-CBC-HMAC-SHA256';
  static const kdfName = 'PBKDF2-HMAC-SHA256';
  static const int defaultPbkdf2Iterations = 120000;
  static const int minPbkdf2Iterations = 100000;
  static const int maxPbkdf2Iterations = 2000000;

  static Uint8List _randomBytes(int length) {
    final rnd = Random.secure();
    return Uint8List.fromList(List<int>.generate(length, (_) => rnd.nextInt(256)));
  }

  static Uint8List _pbkdf2Sha256(String password, Uint8List salt, int iterations) {
    final hmac = Hmac(sha256, utf8.encode(password));
    final saltBlock = Uint8List(salt.length + 4)
      ..setRange(0, salt.length, salt)
      ..[salt.length + 3] = 1;
    var u = Uint8List.fromList(hmac.convert(saltBlock).bytes);
    final out = Uint8List.fromList(u);
    for (var i = 1; i < iterations; i++) {
      u = Uint8List.fromList(hmac.convert(u).bytes);
      for (var j = 0; j < out.length; j++) {
        out[j] ^= u[j];
      }
    }
    return out;
  }

  static (Uint8List encKey, Uint8List macKey) _deriveV2Keys(String password, Uint8List salt, int iterations) {
    final master = _pbkdf2Sha256(password, salt, iterations);
    final prf = Hmac(sha256, master);
    final encKey = Uint8List.fromList(prf.convert(utf8.encode('fibonanci:enc:v2')).bytes);
    final macKey = Uint8List.fromList(prf.convert(utf8.encode('fibonanci:mac:v2')).bytes);
    master.fillRange(0, master.length, 0);
    return (encKey, macKey);
  }

  static Uint8List _deriveV1Key(String password, Uint8List salt, String context) {
    final raw = utf8.encode('$password:$context');
    final combined = Uint8List(salt.length + raw.length)
      ..setRange(0, salt.length, salt)
      ..setRange(salt.length, salt.length + raw.length, raw);
    return Uint8List.fromList(sha256.convert(combined).bytes);
  }

  static Uint8List _encodeLengthPrefixed(List<List<int>> parts) {
    final builder = BytesBuilder(copy: false);
    final lenBuf = ByteData(4);
    for (final part in parts) {
      lenBuf.setUint32(0, part.length, Endian.big);
      builder.add(lenBuf.buffer.asUint8List().sublist(0));
      builder.add(part);
    }
    return builder.takeBytes();
  }

  static List<int> _computeV2Mac(Uint8List macKey, int iterations, Uint8List salt, Uint8List iv, Uint8List cipher) {
    final macInput = _encodeLengthPrefixed([
      utf8.encode(formatV2),
      utf8.encode(algorithm),
      utf8.encode(kdfName),
      utf8.encode(iterations.toString()),
      salt,
      iv,
      cipher,
    ]);
    return Hmac(sha256, macKey).convert(macInput).bytes;
  }

  static List<int> _computeV1Mac(Uint8List macKey, Uint8List iv, Uint8List cipher) {
    final macData = Uint8List(iv.length + cipher.length)
      ..setRange(0, iv.length, iv)
      ..setRange(iv.length, iv.length + cipher.length, cipher);
    return Hmac(sha256, macKey).convert(macData).bytes;
  }

  static Uint8List? _decodeHex(String hex) {
    if (hex.isEmpty || hex.length.isOdd) return null;
    final out = Uint8List(hex.length ~/ 2);
    for (var i = 0; i < out.length; i++) {
      final byte = int.tryParse(hex.substring(i * 2, i * 2 + 2), radix: 16);
      if (byte == null) return null;
      out[i] = byte;
    }
    return out;
  }

  static bool _constantTimeEquals(List<int> a, List<int> b) {
    if (a.length != b.length) return false;
    var diff = 0;
    for (var i = 0; i < a.length; i++) {
      diff |= a[i] ^ b[i];
    }
    return diff == 0;
  }

  static String _toHex(List<int> bytes) => bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();

  static Map<String, dynamic> encrypt(
    Map<String, dynamic> payload,
    String password, {
    @visibleForTesting int iterations = defaultPbkdf2Iterations,
  }) {
    if (password.trim().isEmpty) throw ArgumentError('Backup password must not be empty.');
    if (iterations < minPbkdf2Iterations || iterations > maxPbkdf2Iterations) {
      throw RangeError.range(iterations, minPbkdf2Iterations, maxPbkdf2Iterations, 'iterations');
    }
    final salt = _randomBytes(16);
    final ivBytes = _randomBytes(16);
    final (encKey, macKey) = _deriveV2Keys(password, salt, iterations);
    final encrypter = enc.Encrypter(enc.AES(enc.Key(encKey), mode: enc.AESMode.cbc, padding: 'PKCS7'));
    final encrypted = encrypter.encrypt(jsonEncode(payload), iv: enc.IV(ivBytes));
    final macBytes = _computeV2Mac(macKey, iterations, salt, ivBytes, encrypted.bytes);
    return {
      'format': formatV2, 'encrypted': true, 'algorithm': algorithm, 'kdf': kdfName, 'iterations': iterations,
      'salt': base64Encode(salt), 'iv': base64Encode(ivBytes), 'ciphertext': encrypted.base64,
      'mac': _toHex(macBytes), 'createdAt': DateTime.now().toUtc().toIso8601String(),
    };
  }

  static bool isEncryptedPayload(Map<String, dynamic> data) =>
      data['encrypted'] == true && (data['format'] == formatV2 || data['format'] == formatV1);

  static Uint8List _decodeRequiredBase64(Object? raw, int? exactLength) {
    if (raw is! String) throw const InvalidBackupPasswordException();
    try {
      final bytes = base64Decode(raw);
      if (exactLength != null ? bytes.length != exactLength : bytes.isEmpty) {
        throw const InvalidBackupPasswordException();
      }
      return bytes;
    } on FormatException {
      throw const InvalidBackupPasswordException();
    }
  }

  static Map<String, dynamic> decrypt(Map<String, dynamic> envelope, String password) {
    if (!isEncryptedPayload(envelope) || password.isEmpty) {
      throw const InvalidBackupPasswordException('Berkas bukan cadangan terenkripsi yang valid.');
    }
    final format = envelope['format'] as String;
    final salt = _decodeRequiredBase64(envelope['salt'], 16);
    final ivBytes = _decodeRequiredBase64(envelope['iv'], 16);
    final cipherStr = envelope['ciphertext'];
    final cipherBytes = _decodeRequiredBase64(cipherStr, null);
    final expectedMacHex = envelope['mac'];
    final expectedMac = expectedMacHex is String ? _decodeHex(expectedMacHex) : null;
    if (expectedMac == null) throw const InvalidBackupPasswordException();

    final Uint8List encKey;
    final List<int> computedMac;
    if (format == formatV2) {
      final iter = envelope['iterations'];
      if (envelope['algorithm'] != algorithm || envelope['kdf'] != kdfName || iter is! int || iter < minPbkdf2Iterations || iter > maxPbkdf2Iterations) {
        throw const InvalidBackupPasswordException();
      }
      final (kEnc, kMac) = _deriveV2Keys(password, salt, iter);
      encKey = kEnc;
      computedMac = _computeV2Mac(kMac, iter, salt, ivBytes, cipherBytes);
    } else {
      computedMac = _computeV1Mac(_deriveV1Key(password, salt, 'mac'), ivBytes, cipherBytes);
      encKey = _deriveV1Key(password, salt, 'enc');
    }
    if (!_constantTimeEquals(computedMac, expectedMac)) {
      throw const InvalidBackupPasswordException('Kata sandi salah atau berkas cadangan telah dimanipulasi.');
    }
    try {
      final encrypter = enc.Encrypter(enc.AES(enc.Key(encKey), mode: enc.AESMode.cbc, padding: 'PKCS7'));
      final decoded = jsonDecode(encrypter.decrypt64(cipherStr as String, iv: enc.IV(ivBytes)));
      if (decoded is Map<String, dynamic>) return decoded;
    } on Object {
      throw const InvalidBackupPasswordException('Format payload hasil dekripsi tidak valid.');
    }
    throw const InvalidBackupPasswordException('Format payload hasil dekripsi tidak valid.');
  }
}
