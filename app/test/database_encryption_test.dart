import 'dart:async';
import 'dart:io';
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sqlite3/sqlite3.dart';

import 'package:fibonanci_app/core/native_bridge/security_bridge.dart';
import 'package:fibonanci_app/data/database/app_database.dart';
import 'package:fibonanci_app/data/database/database_encryption.dart';
import 'package:fibonanci_app/presentation/modals/settings/settings_backup_helper.dart';
import 'package:fibonanci_app/presentation/widgets/common/app_lock_gate.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  const channel = MethodChannel('com.fibonanci.app/notification_service');
  const testKey = '9f8e7d6c5b4a39281706f5e4d3c2b1a09f8e7d6c5b4a39281706f5e4d3c2b1a0';
  const wrongKey = '1111222233334444555566667777888899990000aaaabbbbccccddddeeeeffff';

  group('SQLite3MultipleCiphers Encryption & Auto-Migration Tests', () {
    late Directory tempDir;

    setUp(() async {
      tempDir = await Directory.systemTemp.createTemp('fibonanci_enc_test_');
    });

    tearDown(() async {
      SecurityBridge.setAndroidOverrideForTest(null);
      SettingsBackupHelper.candidateDirsOverride = null;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(channel, null);
      if (tempDir.existsSync()) await tempDir.delete(recursive: true);
    });

    test('Migrates plaintext database to encrypted in-place, preserves rows, and rejects wrong key', () async {
      final dbFile = File('${tempDir.path}/legacy_plaintext.sqlite');
      final plainDb = AppDatabase(NativeDatabase(dbFile));
      final initialWallets = await plainDb.select(plainDb.wallets).get();
      expect(initialWallets, isNotEmpty);
      await plainDb.close();
      expect(DatabaseEncryption.isPlaintextSqliteFile(dbFile), isTrue);
      expect(await DatabaseEncryption.isPlaintextSqliteFileAsync(dbFile), isTrue);

      final encryptedDb = AppDatabase(DatabaseEncryption.openEncryptedFile(dbFile, overrideKey: testKey, background: false));
      final migratedWallets = await encryptedDb.select(encryptedDb.wallets).get();
      expect(migratedWallets.length, equals(initialWallets.length));
      await encryptedDb.close();
      expect(DatabaseEncryption.isPlaintextSqliteFile(dbFile), isFalse);
      expect(await DatabaseEncryption.isPlaintextSqliteFileAsync(dbFile), isFalse);
      expect(await DatabaseEncryption.isPlaintextSqliteFileAsync(File('${tempDir.path}/missing.sqlite')), isFalse);

      final raw = sqlite3.open(dbFile.path);
      addTearDown(raw.close);
      expect(() => DatabaseEncryption.applyKey(raw, wrongKey), throwsA(isA<SqliteException>()));
    });

    test('Rejects empty, malformed, and NUL-byte database encryption keys', () {
      for (final bad in ['', 'short', '${'a' * 63}z', '${'a' * 63}\u0000', "' OR '1'='1"]) {
        expect(() => DatabaseEncryption.validateKey(bad), throwsArgumentError);
      }
    });

    test('SecurityBridge fails closed with zero hardcoded key and zero fail-open auth', () async {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(channel, (call) async {
        if (call.method == 'getDatabaseEncryptionKey') throw PlatformException(code: 'KEYSTORE_LOCKED');
        if (call.method == 'authenticateBiometric') throw PlatformException(code: 'BIOMETRIC_ERR');
        if (call.method == 'getSecuritySettings') return {'biometricLockEnabled': 'yes'};
        if (call.method == 'setBiometricLockEnabled') return false;
        return null;
      });
      await expectLater(SecurityBridge.getDatabaseEncryptionKey(), throwsA(isA<SecurityVaultException>()));
      expect(await SecurityBridge.authenticateBiometric(), isFalse);
      await expectLater(SecurityBridge.getSecuritySettings(), throwsA(isA<SecurityVaultException>()));
      await expectLater(SecurityBridge.setBiometricLockEnabled(true), throwsA(isA<SecurityVaultException>()));

      SecurityBridge.setAndroidOverrideForTest(true);
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(channel, (_) async => null);
      await expectLater(SecurityBridge.getSecuritySettings(), throwsA(isA<SecurityVaultException>()));
    });

    test('SettingsBackupHelper blocks path traversal and skips external symlinks when scanning', () async {
      SettingsBackupHelper.candidateDirsOverride = () async => [tempDir];
      for (final bad in ['', '../escape.json', r'sub\file.json', 'a/b.csv', 'script.sh', 'bad\u0000.json']) {
        await expectLater(SettingsBackupHelper.saveExportFile(bad, '{}'), throwsArgumentError);
      }
      final saved = await SettingsBackupHelper.saveExportFile('safe_backup.fib', '{"ok":true}');
      expect(File(saved).existsSync(), isTrue);

      final outsideDir = await Directory.systemTemp.createTemp('fibonanci_outside_');
      addTearDown(() => outsideDir.delete(recursive: true));
      final secret = File('${outsideDir.path}/secret.json')..writeAsStringSync('{"secret":1}');
      await Link('${tempDir.path}/link.json').create(secret.path);

      final scanned = await SettingsBackupHelper.scanBackupFiles();
      expect(scanned.length, 1);
      expect(scanned.single.path, endsWith('safe_backup.fib'));
    });

    testWidgets('AppLockGate hides child offstage while locked and unlocks on auth success', (tester) async {
      bool authShouldSucceed = false;
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (call) async {
        if (call.method == 'getSecuritySettings') {
          return {'biometricLockEnabled': true, 'privacyScreenEnabled': true, 'isDeviceSecure': true};
        }
        if (call.method == 'authenticateBiometric') return authShouldSucceed;
        if (call.method == 'setBiometricLockEnabled') return true;
        return null;
      });

      await tester.pumpWidget(const MaterialApp(home: AppLockGate(child: Scaffold(body: Text('RAHASIA_SALDO_UTAMA')))));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('app_lock_overlay')), findsOneWidget);
      expect(find.text('Brankas Terkunci'), findsOneWidget);
      expect(find.text('RAHASIA_SALDO_UTAMA'), findsNothing); // Offstage while locked

      authShouldSucceed = true;
      await tester.tap(find.byKey(const Key('app_lock_unlock_btn')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('app_lock_overlay')), findsNothing);
      expect(find.text('RAHASIA_SALDO_UTAMA'), findsOneWidget);
      await SecurityBridge.setBiometricLockEnabled(false);
    });

    testWidgets('AppLockGate fails closed when getSecuritySettings throws PlatformException', (tester) async {
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (call) async {
        if (call.method == 'getSecuritySettings') throw PlatformException(code: 'VAULT_FAIL');
        if (call.method == 'authenticateBiometric') return false;
        return null;
      });

      await tester.pumpWidget(const MaterialApp(home: AppLockGate(child: Scaffold(body: Text('RAHASIA_SALDO_UTAMA')))));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('app_lock_overlay')), findsOneWidget);
      expect(find.text('RAHASIA_SALDO_UTAMA'), findsNothing);
    });

    testWidgets('AppLockGate shields child offstage while initial Android lock check is pending', (tester) async {
      SecurityBridge.setAndroidOverrideForTest(true);
      final completer = Completer<Map<String, dynamic>>();
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(channel, (call) {
        if (call.method == 'getSecuritySettings') return completer.future;
        return Future.value(null);
      });

      await tester.pumpWidget(const MaterialApp(home: AppLockGate(child: Scaffold(body: Text('RAHASIA_SALDO_UTAMA')))));
      expect(find.byKey(const Key('app_lock_shield')), findsOneWidget);
      expect(find.text('RAHASIA_SALDO_UTAMA'), findsNothing);

      completer.complete({'biometricLockEnabled': false, 'privacyScreenEnabled': false, 'isDeviceSecure': false});
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('app_lock_shield')), findsNothing);
      expect(find.text('RAHASIA_SALDO_UTAMA'), findsOneWidget);
    });
  });
}
