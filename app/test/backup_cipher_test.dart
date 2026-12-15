import 'dart:convert';
import 'dart:typed_data';
import 'package:crypto/crypto.dart';
import 'package:encrypt/encrypt.dart' as enc;
import 'package:fibonanci_app/core/security/backup_cipher.dart';
import 'package:flutter_test/flutter_test.dart';

Map<String, dynamic> _buildLegacyV1Envelope(Map<String, dynamic> payload, String password) {
  final salt = Uint8List.fromList(List<int>.generate(16, (i) => i + 1));
  final iv = Uint8List.fromList(List<int>.generate(16, (i) => i + 17));
  Uint8List derive(String ctx) => Uint8List.fromList(sha256.convert([...salt, ...utf8.encode('$password:$ctx')]).bytes);
  final encrypted = enc.Encrypter(enc.AES(enc.Key(derive('enc')), mode: enc.AESMode.cbc, padding: 'PKCS7'))
      .encrypt(jsonEncode(payload), iv: enc.IV(iv));
  final mac = Hmac(sha256, derive('mac')).convert([...iv, ...encrypted.bytes]).toString();
  return {
    'format': 'fibonanci_vault_v1',
    'encrypted': true,
    'algorithm': 'AES-256-CBC-HMAC-SHA256',
    'salt': base64Encode(salt),
    'iv': base64Encode(iv),
    'ciphertext': encrypted.base64,
    'mac': mac,
  };
}

void main() {
  group('BackupCipher AES-256 Vault Tests', () {
    final sampleData = {
      'profile': {'id': 'p1', 'username': 'Budi', 'currency': 'IDR'},
      'wallets': [
        {'id': 'w1', 'name': 'BCA', 'balance': 15000000.0},
        {'id': 'w2', 'name': 'Mandiri', 'balance': 5000000.0},
      ],
      'transactions': [
        {'id': 't1', 'amount': 50000.0, 'notes': 'Kopi Janji Jiwa'},
      ],
    };

    test('Encrypts as fibonanci_vault_v2 (PBKDF2-HMAC-SHA256) and decrypts with correct password', () {
      const password = 'RahasiaSuperAman123!';
      final encrypted = BackupCipher.encrypt(sampleData, password);

      expect(encrypted['format'], BackupCipher.formatV2);
      expect(encrypted['kdf'], BackupCipher.kdfName);
      expect(encrypted['iterations'], BackupCipher.defaultPbkdf2Iterations);
      expect(encrypted['encrypted'], isTrue);
      expect(encrypted['ciphertext'], isNotEmpty);
      expect(encrypted['mac'], isNotEmpty);

      final decrypted = BackupCipher.decrypt(encrypted, password);
      expect(decrypted['profile']['username'], 'Budi');
      expect((decrypted['wallets'] as List).length, 2);
      expect((decrypted['transactions'] as List).first['notes'], 'Kopi Janji Jiwa');
    });

    test('Remains backward-compatible with valid authenticated fibonanci_vault_v1 backups', () {
      final legacy = _buildLegacyV1Envelope(sampleData, 'LegacyPass99');
      expect(BackupCipher.isEncryptedPayload(legacy), isTrue);
      final decrypted = BackupCipher.decrypt(legacy, 'LegacyPass99');
      expect(decrypted['profile']['username'], 'Budi');
    });

    test('Throws InvalidBackupPasswordException when password is wrong or empty', () {
      final encrypted = BackupCipher.encrypt(sampleData, 'Benar123');
      expect(() => BackupCipher.decrypt(encrypted, 'Salah456'), throwsA(isA<InvalidBackupPasswordException>()));
      expect(() => BackupCipher.decrypt(encrypted, ''), throwsA(isA<InvalidBackupPasswordException>()));
    });

    test('Throws ArgumentError when encrypting with empty/whitespace password or out-of-range iterations', () {
      expect(() => BackupCipher.encrypt(sampleData, '   '), throwsArgumentError);
      expect(() => BackupCipher.encrypt(sampleData, 'Secret', iterations: 10), throwsRangeError);
    });

    test('Rejects MAC tampering, header metadata tampering, iterations downgrade, and malformed fields', () {
      final encrypted = BackupCipher.encrypt(sampleData, 'Benar123');
      final badMac = Map<String, dynamic>.from(encrypted)..['mac'] = 'deadbeefdeadbeef';
      final badIter = Map<String, dynamic>.from(encrypted)..['iterations'] = 100000;
      final downgraded = Map<String, dynamic>.from(encrypted)..['iterations'] = 1;
      final badSalt = Map<String, dynamic>.from(encrypted)..['salt'] = base64Encode([1, 2, 3]);
      final wrongType = Map<String, dynamic>.from(encrypted)..['iv'] = 12345;
      for (final env in [badMac, badIter, downgraded, badSalt, wrongType]) {
        expect(() => BackupCipher.decrypt(env, 'Benar123'), throwsA(isA<InvalidBackupPasswordException>()));
      }
    });

    test('Rejects unencrypted/plaintext envelopes instead of passing them through', () {
      expect(BackupCipher.isEncryptedPayload({'wallets': []}), isFalse);
      expect(() => BackupCipher.decrypt({'wallets': []}, 'anyPassword'), throwsA(isA<InvalidBackupPasswordException>()));
      expect(
        () => BackupCipher.decrypt({'format': 'fibonanci_vault_v2', 'encrypted': false}, 'anyPassword'),
        throwsA(isA<InvalidBackupPasswordException>()),
      );
    });
  });
}
