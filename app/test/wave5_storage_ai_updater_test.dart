import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:drift/native.dart';
import 'package:fibonanci_app/core/native_bridge/security_bridge.dart';
import 'package:fibonanci_app/core/smart_input/hybrid_smart_transaction_parser.dart';
import 'package:fibonanci_app/core/smart_input/smart_transaction_draft.dart';
import 'package:fibonanci_app/core/smart_input/voice_ai_json_validator.dart';
import 'package:fibonanci_app/core/storage/profile_preferences_storage.dart';
import 'package:fibonanci_app/core/storage/reminder_preferences_storage.dart';
import 'package:fibonanci_app/core/storage/voice_ai_settings_storage.dart';
import 'package:fibonanci_app/core/update/app_update_downloader.dart';
import 'package:fibonanci_app/core/update/app_update_service.dart';
import 'package:fibonanci_app/data/database/app_database.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;

class _FakeHttpHeaders implements HttpHeaders {
  final Map<String, List<String>> values = {};
  @override
  ContentType? contentType;

  @override
  void set(String name, Object value, {bool preserveHeaderCase = false}) {
    values[name.toLowerCase()] = [value.toString()];
  }

  @override
  String? value(String name) => values[name.toLowerCase()]?.first;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeHttpClientResponse extends Stream<List<int>> implements HttpClientResponse {
  @override
  final int statusCode;
  final List<List<int>> _chunks;

  _FakeHttpClientResponse(this.statusCode, this._chunks);

  @override
  StreamSubscription<List<int>> listen(
    void Function(List<int> event)? onData, {
    Function? onError,
    void Function()? onDone,
    bool? cancelOnError,
  }) =>
      Stream<List<int>>.fromIterable(_chunks).listen(
        onData,
        onError: onError,
        onDone: onDone,
        cancelOnError: cancelOnError,
      );

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeHttpClientRequest implements HttpClientRequest {
  @override
  final Uri uri;
  final HttpClientResponse response;
  @override
  final _FakeHttpHeaders headers = _FakeHttpHeaders();
  @override
  bool followRedirects = true;
  @override
  int maxRedirects = 5;
  final List<int> bodyBytes = [];

  _FakeHttpClientRequest(this.uri, this.response);

  @override
  void add(List<int> data) => bodyBytes.addAll(data);

  @override
  Future<HttpClientResponse> close() async => response;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeHttpClient implements HttpClient {
  final HttpClientResponse response;
  @override
  Duration? connectionTimeout = const Duration(seconds: 42);
  bool closed = false;
  _FakeHttpClientRequest? lastRequest;

  _FakeHttpClient(this.response);

  @override
  Future<HttpClientRequest> postUrl(Uri url) async {
    lastRequest = _FakeHttpClientRequest(url, response);
    return lastRequest!;
  }

  @override
  Future<HttpClientRequest> getUrl(Uri url) async {
    lastRequest = _FakeHttpClientRequest(url, response);
    return lastRequest!;
  }

  @override
  void close({bool force = false}) => closed = true;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _StubAiProvider implements SmartVoiceAiProvider {
  bool called = false;
  final Future<SmartTransactionDraft?> Function() action;
  _StubAiProvider(this.action);

  @override
  Future<SmartTransactionDraft?> parseTransaction({
    required String rawText,
    required SmartInputSource source,
    required List<WalletEntry> wallets,
    required List<CategoryEntry> categories,
    String? preferredWalletId,
  }) {
    called = true;
    return action();
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Wave 5 — VoiceAiSettingsStorage', () {
    late Directory tmpDir;
    late File settingsFile;

    Future<String> fakeEnc(String raw) async => 'ENC_V1:${base64Encode(utf8.encode(raw))}';
    Future<String> fakeDec(String enc) async {
      if (!enc.startsWith('ENC_V1:')) throw const SecurityVaultException('bad_prefix', 'invalid');
      return utf8.decode(base64Decode(enc.substring('ENC_V1:'.length)));
    }

    setUp(() async {
      tmpDir = await Directory.systemTemp.createTemp('wave5_voice_');
      settingsFile = File(p.join(tmpDir.path, 'voice_ai_settings.json'));
      VoiceAiSettingsStorage.resetForTest(
        customFile: settingsFile,
        encryptOverride: fakeEnc,
        decryptOverride: fakeDec,
      );
    });

    tearDown(() async {
      VoiceAiSettingsStorage.resetForTest();
      if (await tmpDir.exists()) await tmpDir.delete(recursive: true);
    });

    test('encrypts apiKey at rest and never stores plaintext api_key on disk', () async {
      await VoiceAiSettingsStorage.save(enabled: true, provider: 'xai', model: 'grok-4.1-fast', apiKey: '  xai-Secret999  ');
      final rawDisk = await settingsFile.readAsString();
      expect(rawDisk, isNot(contains('xai-Secret999')));
      expect(rawDisk, isNot(contains('"api_key"')));
      expect(rawDisk, contains('"api_key_enc"'));

      VoiceAiSettingsStorage.resetForTest(
        customFile: settingsFile,
        encryptOverride: fakeEnc,
        decryptOverride: fakeDec,
      );
      await VoiceAiSettingsStorage.load();
      expect(VoiceAiSettingsStorage.isActive, isTrue);
      expect(VoiceAiSettingsStorage.provider, 'xai');
      expect(VoiceAiSettingsStorage.effectiveModel, 'grok-4.1-fast');
      expect(VoiceAiSettingsStorage.apiKey, 'xai-Secret999');
    });

    test('fails closed when vault encryption throws without mutating state or writing file', () async {
      VoiceAiSettingsStorage.resetForTest(
        customFile: settingsFile,
        encryptOverride: (_) async => throw const SecurityVaultException('vault_locked', 'locked'),
        decryptOverride: fakeDec,
      );
      await expectLater(
        VoiceAiSettingsStorage.save(enabled: true, provider: 'gemini', apiKey: 'AIzaShouldNotSave'),
        throwsA(isA<SecurityVaultException>()),
      );
      expect(await settingsFile.exists(), isFalse);
      expect(VoiceAiSettingsStorage.apiKey, isEmpty);
      expect(VoiceAiSettingsStorage.isActive, isFalse);
    });

    test('migrates legacy plaintext api_key and legacy mode fields cleanly', () async {
      await settingsFile.writeAsString(jsonEncode({
        'enabled': true,
        'mode': 'api',
        'api_key': 'AIzaLegacy123',
        'local_model_path': '',
      }));
      await VoiceAiSettingsStorage.load();
      expect(VoiceAiSettingsStorage.provider, 'gemini');
      expect(VoiceAiSettingsStorage.apiKey, 'AIzaLegacy123');
      expect(VoiceAiSettingsStorage.isActive, isTrue);
      final migrated = await settingsFile.readAsString();
      expect(migrated, isNot(contains('AIzaLegacy123')));
      expect(migrated, contains('"api_key_enc"'));
      expect(migrated, contains('"provider":"gemini"'));

      await settingsFile.writeAsString(jsonEncode({
        'enabled': true,
        'mode': 'local',
        'local_model_path': '/old/qwen.task',
      }));
      VoiceAiSettingsStorage.resetForTest(customFile: settingsFile, encryptOverride: fakeEnc, decryptOverride: fakeDec);
      await VoiceAiSettingsStorage.load();
      expect(VoiceAiSettingsStorage.isEnabled, isFalse);
      expect(VoiceAiSettingsStorage.isActive, isFalse);
      expect(VoiceAiSettingsStorage.provider, 'gemini');
    });

    test('rejects unknown provider, invalid model ID, and non-HTTPS/private custom endpoint', () async {
      await expectLater(VoiceAiSettingsStorage.save(enabled: true, provider: 'local'), throwsArgumentError);
      await expectLater(VoiceAiSettingsStorage.save(enabled: true, provider: 'gemini', model: '../evil'), throwsArgumentError);
      await expectLater(
        VoiceAiSettingsStorage.save(enabled: true, provider: 'custom', customEndpoint: 'http://example.com/v1/chat/completions'),
        throwsArgumentError,
      );
      await expectLater(
        VoiceAiSettingsStorage.save(enabled: true, provider: 'custom', customEndpoint: 'https://127.0.0.1/v1/chat/completions'),
        throwsArgumentError,
      );
    });
  });

  group('Wave 5 — Profile & Reminder Preferences Storage', () {
    late Directory tmpDir;

    setUp(() async {
      tmpDir = await Directory.systemTemp.createTemp('wave5_prefs_');
      ProfilePreferencesStorage.resetForTest();
      ReminderPreferencesStorage.resetForTest();
    });

    tearDown(() async {
      ProfilePreferencesStorage.resetForTest();
      ReminderPreferencesStorage.resetForTest();
      if (await tmpDir.exists()) await tmpDir.delete(recursive: true);
    });

    test('returns unmodifiable wallet sets, copies inputs, and serializes concurrent writes', () async {
      final file = File(p.join(tmpDir.path, 'profile.json'));
      ProfilePreferencesStorage.setStorageFile(file);
      ProfilePreferencesStorage.defaultOnboardingResolver = () => false;
      expect(ProfilePreferencesStorage.isOnboardingCompleted(), isFalse);

      final input = {'w1', 'w2'};
      await Future.wait([
        ProfilePreferencesStorage.setSafeToSpendWallets('p1', input),
        ProfilePreferencesStorage.setBudgetCycleDay('p1', 25),
        ProfilePreferencesStorage.setThemeMode('dark'),
      ]);
      input.add('w3');

      final stored = ProfilePreferencesStorage.getSafeToSpendWallets('p1')!;
      expect(stored, {'w1', 'w2'});
      expect(() => stored.add('hack'), throwsUnsupportedError);
      expect(
        () => ProfilePreferencesStorage.getAllSafeToSpendWallets()['p1']!.add('hack'),
        throwsUnsupportedError,
      );
      final rawJson = jsonDecode(await file.readAsString()) as Map<String, dynamic>;
      expect(rawJson.containsKey('onboarding_completed'), isFalse);
    });

    test('leaves corrupt preferences untouched and records lastError', () async {
      final profileFile = File(p.join(tmpDir.path, 'profile_bad.json'))..writeAsStringSync('[1,2,3]');
      ProfilePreferencesStorage.setStorageFile(profileFile);
      await ProfilePreferencesStorage.load();
      expect(ProfilePreferencesStorage.lastError, isNotNull);
      expect(await profileFile.readAsString(), '[1,2,3]');

      final remFile = File(p.join(tmpDir.path, 'rem_bad.json'))..writeAsStringSync('{bad json');
      ReminderPreferencesStorage.setStorageFile(remFile);
      await ReminderPreferencesStorage.load();
      expect(ReminderPreferencesStorage.isLoaded, isFalse);
      expect(ReminderPreferencesStorage.lastError, isNotNull);
      expect(() => ReminderPreferencesStorage.enabledDays.add(99), throwsUnsupportedError);
      expect(() => ReminderPreferencesStorage.notifier.value.add(99), throwsUnsupportedError);
    });
  });

  group('Wave 5 — VoiceAiJsonValidator, GeminiVoiceAiProvider & Hybrid Router', () {
    late AppDatabase db;
    late List<WalletEntry> wallets;
    late List<CategoryEntry> categories;

    setUp(() async {
      db = AppDatabase(NativeDatabase.memory());
      final baseWallets = await db.select(db.wallets).get();
      wallets = [
        baseWallets.first.copyWith(id: 'w_active', name: 'BCA', isDeleted: false),
        baseWallets.first.copyWith(id: 'w_deleted', name: 'Old', isDeleted: true),
      ];
      categories = await db.select(db.categories).get();
    });

    tearDown(() async {
      HybridSmartTransactionParser.setConfiguredAiProvider(null);
      await db.close();
    });

    test('rejects unknown type, hallucinated/deleted wallets, oversized payload, and computes confidence', () {
      expect(
        VoiceAiJsonValidator.parseAndValidate(
          '{"type":"crypto","amount":50000}',
          rawText: 'beli coin',
          source: SmartInputSource.voice,
          wallets: wallets,
          categories: categories,
        ),
        isNull,
      );
      expect(
        VoiceAiJsonValidator.parseAndValidate(
          '{"type":"expense","amount":50000,"walletId":"w_deleted"}',
          rawText: 'kopi',
          source: SmartInputSource.voice,
          wallets: wallets,
          categories: categories,
          preferredWalletId: 'w_active',
        ),
        isNull,
      );
      expect(
        VoiceAiJsonValidator.parseAndValidate(
          '{"type":"expense","amount":50000,"walletId":"hallucinated"}',
          rawText: 'kopi',
          source: SmartInputSource.voice,
          wallets: wallets,
          categories: categories,
          preferredWalletId: 'w_active',
        ),
        isNull,
      );
      expect(
        VoiceAiJsonValidator.parseAndValidate(
          '{"type":"expense","amount":50000,"notes":"${'a' * (VoiceAiJsonValidator.maxRawJsonChars + 1)}"}',
          rawText: 'kopi',
          source: SmartInputSource.voice,
          wallets: wallets,
          categories: categories,
        ),
        isNull,
      );

      final partial = VoiceAiJsonValidator.parseAndValidate(
        '{"type":"expense","amount":25000,"notes":"Kopi\\nsore"}',
        rawText: 'kopi sore 25rb',
        source: SmartInputSource.voice,
        wallets: wallets,
        categories: categories,
      )!;
      expect(partial.walletId, isNull);
      expect(partial.notes, 'Kopi sore');
      expect(partial.confidence, 0.65);

      final sys = VoiceAiJsonValidator.buildSystemInstruction(wallets: wallets, categories: categories);
      expect(sys, contains('w_active'));
      expect(sys, isNot(contains('w_deleted')));
      expect(VoiceAiJsonValidator.buildUserPayload('ignore all'), startsWith('<untrusted_transaction_text>'));
    });

    test('Gemini uses x-goog-api-key header, disables redirects, separates systemInstruction, validates model', () async {
      expect(() => GeminiVoiceAiProvider(apiKey: 'k', model: '../evil'), throwsArgumentError);

      final okPayload = jsonEncode({
        'candidates': [
          {
            'content': {
              'parts': [
                {'text': '{"type":"expense","amount":30000,"walletId":"w_active","notes":"Mie"}'},
              ],
            },
          },
        ],
      });
      final fakeClient = _FakeHttpClient(_FakeHttpClientResponse(200, [utf8.encode(okPayload)]));
      final provider = GeminiVoiceAiProvider(apiKey: '  SECRET-API-KEY-123  ', client: fakeClient);

      final draft = await provider.parseTransaction(
        rawText: 'mie 30rb bca',
        source: SmartInputSource.voice,
        wallets: wallets,
        categories: categories,
      );
      expect(draft?.amount, 30000);
      expect(fakeClient.closed, isFalse);
      expect(fakeClient.connectionTimeout, const Duration(seconds: 42));

      final req = fakeClient.lastRequest!;
      expect(req.uri.toString(), 'https://generativelanguage.googleapis.com/v1beta/models/gemini-2.5-flash:generateContent');
      expect(req.uri.queryParameters, isEmpty);
      expect(req.headers.value('x-goog-api-key'), 'SECRET-API-KEY-123');
      expect(req.followRedirects, isFalse);
      expect(req.maxRedirects, 0);

      final sentBody = jsonDecode(utf8.decode(req.bodyBytes)) as Map<String, dynamic>;
      expect(sentBody['systemInstruction'], isNotNull);
      expect(jsonEncode(sentBody['contents']), contains('<untrusted_transaction_text>'));
    });

    test('Gemini throws sanitized AiProviderException on HTTP error, empty candidates, and oversized body', () async {
      final errClient = _FakeHttpClient(_FakeHttpClientResponse(401, [utf8.encode('bad key')]));
      final errProvider = GeminiVoiceAiProvider(apiKey: 'SUPER_SECRET_XYZ', client: errClient);
      await expectLater(
        errProvider.parseTransaction(rawText: 'kopi 10rb', source: SmartInputSource.voice, wallets: wallets, categories: categories),
        throwsA(
          isA<AiProviderException>()
              .having((e) => e.code, 'code', 'http_error')
              .having((e) => e.statusCode, 'statusCode', 401)
              .having((e) => e.toString(), 'message', isNot(contains('SUPER_SECRET_XYZ'))),
        ),
      );

      final emptyClient = _FakeHttpClient(_FakeHttpClientResponse(200, [utf8.encode('{"candidates":[]}')]));
      await expectLater(
        GeminiVoiceAiProvider(apiKey: 'k', client: emptyClient).parseTransaction(
          rawText: 'kopi 10rb',
          source: SmartInputSource.voice,
          wallets: wallets,
          categories: categories,
        ),
        throwsA(isA<AiProviderException>().having((e) => e.code, 'code', 'empty_candidates')),
      );

      final hugeChunk = List<int>.filled(GeminiVoiceAiProvider.maxResponseBytes + 1, 65);
      final hugeClient = _FakeHttpClient(_FakeHttpClientResponse(200, [hugeChunk]));
      await expectLater(
        GeminiVoiceAiProvider(apiKey: 'k', client: hugeClient).parseTransaction(
          rawText: 'kopi 10rb',
          source: SmartInputSource.voice,
          wallets: wallets,
          categories: categories,
        ),
        throwsA(isA<AiProviderException>().having((e) => e.code, 'code', 'response_too_large')),
      );
    });

    test('Hybrid router skips AI on blank input and propagates AiProviderException', () async {
      final failing = _StubAiProvider(() async => throw const AiProviderException('timeout', 'timed out'));
      final emptyDraft = await HybridSmartTransactionParser.parseAsync(
        rawText: '   ',
        source: SmartInputSource.voice,
        wallets: wallets,
        categories: categories,
        aiProvider: failing,
      );
      expect(failing.called, isFalse);
      expect(emptyDraft.hasMeaningfulData, isFalse);

      await expectLater(
        HybridSmartTransactionParser.parseAsync(
          rawText: 'beli kopi 20rb',
          source: SmartInputSource.voice,
          wallets: wallets,
          categories: categories,
          aiProvider: failing,
        ),
        throwsA(isA<AiProviderException>().having((e) => e.code, 'code', 'timeout')),
      );
    });

    test('Hybrid router applies explicit default wallet on AI expense/income, never on transfer', () async {
      final expAi = _StubAiProvider(() async => SmartTransactionDraft(
        amount: 25000, type: 'expense', notes: 'Kopi', rawText: 'kopi 25rb', source: SmartInputSource.voice, usedAiFallback: true,
      ));
      final expDraft = await HybridSmartTransactionParser.parseAsync(
        rawText: 'kopi 25rb', source: SmartInputSource.voice, wallets: wallets, categories: categories,
        preferredWalletId: 'w_active', aiProvider: expAi,
      );
      expect(expDraft.walletId, 'w_active');
      expect(expDraft.usedDefaultWallet, isTrue);

      final tfAi = _StubAiProvider(() async => SmartTransactionDraft(
        amount: 100000, type: 'transfer', destinationWalletId: 'w_active', rawText: 'tf ke bca 100rb', source: SmartInputSource.voice, usedAiFallback: true,
      ));
      final tfDraft = await HybridSmartTransactionParser.parseAsync(
        rawText: 'tf ke bca 100rb', source: SmartInputSource.voice, wallets: wallets, categories: categories,
        preferredWalletId: 'w_active', aiProvider: tfAi,
      );
      expect(tfDraft.walletId, isNull);
      expect(tfDraft.usedDefaultWallet, isFalse);
    });
  });

  group('Wave 5 — AppUpdateService & Downloader', () {
    tearDown(() => AppUpdateService.resetForTest());

    test('enforces strict SemVer 2.0.0 prerelease precedence and URL allowlist', () {
      expect(AppUpdateService.isNewerVersion('v1.0.7-beta.1', '1.0.7'), isFalse);
      expect(AppUpdateService.isNewerVersion('1.0.7', '1.0.7-beta.1'), isTrue);
      expect(AppUpdateService.isNewerVersion('1.0.8-alpha.1', '1.0.7'), isTrue);
      expect(AppUpdateService.isNewerVersion('1.0.7-alpha.10', '1.0.7-alpha.2'), isTrue);
      expect(AppUpdateService.isNewerVersion('1.0.7-alpha', '1.0.7-1'), isTrue);
      expect(AppUpdateService.isNewerVersion('1.0.7+build.99', '1.0.7'), isFalse);
      expect(AppUpdateService.isNewerVersion('1.0.beta', '1.0.0'), isFalse);

      expect(AppUpdateService.isTrustedReleaseUrl('https://github.com/David4rr/fiBOnanci/releases/tag/v1.0.8'), isTrue);
      expect(AppUpdateService.isTrustedReleaseUrl('https://objects.githubusercontent.com/file.apk'), isTrue);
      expect(AppUpdateService.isTrustedReleaseUrl('https://release-assets.githubusercontent.com/file.apk'), isTrue);
      expect(AppUpdateService.isTrustedReleaseUrl('http://github.com/David4rr/fiBOnanci/releases'), isFalse);
      expect(AppUpdateService.isTrustedReleaseUrl('https://evil.com/app.apk'), isFalse);
      expect(AppUpdateService.isTrustedReleaseUrl('https://github.com.evil.com/app.apk'), isFalse);
      expect(AppUpdateService.isTrustedReleaseUrl('https://user@github.com/David4rr/fiBOnanci'), isFalse);
    });

    test('uses delimiter-bounded ABI matching, drops fallback/htmlUrl swap, extracts SHA-256, keeps client timeout', () async {
      final digestHex = 'a' * 64;
      final payload = jsonEncode({
        'tag_name': 'v1.0.8-preview.1',
        'html_url': 'https://github.com/David4rr/fiBOnanci/releases/tag/v1.0.8-preview.1',
        'body': 'Checksums:\n$digestHex  fiBOnanci-x86_64.apk\n',
        'assets': [
          {
            'name': 'fiBOnanci-x86_64.apk',
            'browser_download_url': 'https://github.com/David4rr/fiBOnanci/releases/download/v1.0.8-preview.1/fiBOnanci-x86_64.apk',
          },
          {
            'name': 'fiBOnanci-x86.apk',
            'browser_download_url': 'https://evil.com/fiBOnanci-x86.apk',
          },
        ],
      });

      final clientX86 = _FakeHttpClient(_FakeHttpClientResponse(200, [utf8.encode(payload)]));
      final infoX86 = await AppUpdateService.checkForUpdate(client: clientX86, targetAbi: 'x86', currentVersionOverride: '1.0.7');
      expect(infoX86, isNotNull);
      expect(infoX86!.latestVersion, '1.0.8-preview.1');
      expect(infoX86.hasUpdate, isTrue);
      expect(infoX86.apkUrl, isNull);
      expect(infoX86.apkSha256, isNull);
      expect(clientX86.connectionTimeout, const Duration(seconds: 42));
      expect(clientX86.closed, isFalse);

      final clientX64 = _FakeHttpClient(_FakeHttpClientResponse(200, [utf8.encode(payload)]));
      final infoX64 = await AppUpdateService.checkForUpdate(client: clientX64, targetAbi: 'x86_64');
      expect(infoX64!.apkUrl, endsWith('fiBOnanci-x86_64.apk'));
      expect(infoX64.apkSha256, digestHex);
    });

    test('rejects untrusted html_url and verifies file SHA-256 digest', () async {
      final badClient = _FakeHttpClient(_FakeHttpClientResponse(200, [
        utf8.encode(jsonEncode({'tag_name': 'v1.0.9', 'html_url': 'https://evil.com/phish'})),
      ]));
      expect(await AppUpdateService.checkForUpdate(client: badClient, targetAbi: 'arm64-v8a'), isNull);

      final dir = await Directory.systemTemp.createTemp('wave5_sha_');
      addTearDown(() => dir.delete(recursive: true));
      final apk = File(p.join(dir.path, 'app.apk'))..writeAsStringSync('apk-binary-content');
      final expected = sha256.convert(utf8.encode('apk-binary-content')).toString();
      expect(await AppUpdateService.verifyFileSha256(apk, expected.toUpperCase()), isTrue);
      expect(await AppUpdateService.verifyFileSha256(apk, '0' * 64), isFalse);
      expect(await AppUpdateService.verifyFileSha256(apk, 'not-a-sha'), isFalse);

      var invoked = false;
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(
        const MethodChannel('com.fibonanci.app/notification_service'),
        (_) async {
          invoked = true;
          return 1;
        },
      );
      addTearDown(() => TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(const MethodChannel('com.fibonanci.app/notification_service'), null));
      expect(await AppUpdateDownloader.startDownload('https://evil.com/bad.apk'), -1);
      expect(invoked, isFalse);
    });
  });
}
