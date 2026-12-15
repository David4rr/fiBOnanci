import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:drift/native.dart';
import 'package:fibonanci_app/bloc/finance/finance_bloc.dart';
import 'package:fibonanci_app/bloc/finance/finance_event.dart';
import 'package:fibonanci_app/bloc/finance/finance_state.dart';
import 'package:fibonanci_app/core/formatters/app_currency.dart';
import 'package:fibonanci_app/core/security/backup_cipher.dart';
import 'package:fibonanci_app/core/services/share_image_service.dart';
import 'package:fibonanci_app/core/storage/profile_preferences_storage.dart';
import 'package:fibonanci_app/data/database/app_database.dart';
import 'package:fibonanci_app/data/repositories/finance_repository.dart';
import 'package:fibonanci_app/domain/services/split_bill_service.dart';
import 'package:fibonanci_app/presentation/modals/kofi_webview_modal.dart';
import 'package:fibonanci_app/presentation/modals/settings/settings_backup_helper.dart';
import 'package:fibonanci_app/presentation/modals/settings/settings_export_sub_page.dart';
import 'package:fibonanci_app/presentation/screens/onboarding/onboarding_import_file_tile.dart';
import 'package:fibonanci_app/presentation/screens/onboarding/onboarding_import_modal.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:webview_flutter/webview_flutter.dart';

class _FakeResponse extends Stream<List<int>> implements HttpClientResponse {
  @override
  final int statusCode;
  final List<List<int>> _chunks;
  _FakeResponse(this.statusCode, this._chunks);

  @override
  StreamSubscription<List<int>> listen(
    void Function(List<int>)? onData, {
    Function? onError,
    void Function()? onDone,
    bool? cancelOnError,
  }) =>
      Stream<List<int>>.fromIterable(_chunks).listen(onData, onError: onError, onDone: onDone, cancelOnError: cancelOnError);

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeRequest implements HttpClientRequest {
  final HttpClientResponse response;
  @override
  bool followRedirects = true;
  @override
  int maxRedirects = 5;
  _FakeRequest(this.response);

  @override
  Future<HttpClientResponse> close() async => response;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeClient implements HttpClient {
  final HttpClientResponse response;
  @override
  Duration? connectionTimeout = const Duration(seconds: 30);
  bool closed = false;
  _FakeRequest? lastRequest;
  _FakeClient(this.response);

  @override
  Future<HttpClientRequest> getUrl(Uri url) async {
    lastRequest = _FakeRequest(response);
    return lastRequest!;
  }

  @override
  void close({bool force = false}) => closed = true;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void main() {
  group('Wave 7 — Cross-Profile Backup, Full Queries & Profile Switch Sync', () {
    late AppDatabase db;
    late DriftFinanceRepository repo;

    setUp(() {
      ProfilePreferencesStorage.resetForTest();
      db = AppDatabase(NativeDatabase.memory());
      repo = DriftFinanceRepository(db);
    });

    tearDown(() async {
      await db.close();
      ProfilePreferencesStorage.resetForTest();
    });

    test('exportFullJsonBackup includes all active profiles and transactions without truncation', () async {
      final p1 = (await repo.getProfiles()).first.id;
      final catId = (await repo.getCategories()).firstWhere((c) => c.type == 'expense').id;
      await repo.addWallet(name: 'P1 Main', type: 'bank', initialBalance: 10000000, colorHex: '#10B981', iconName: 'bank', profileId: p1);
      final w1 = (await repo.getWallets(profileId: p1)).first.id;

      final p2 = await repo.addProfile(username: 'bisnis', fullName: 'Bisnis', setActive: false);
      await repo.addWallet(name: 'P2 Ops', type: 'bank', initialBalance: 5000000, colorHex: '#3B82F6', iconName: 'bank', profileId: p2);
      final w2 = (await repo.getWallets(profileId: p2)).first.id;

      for (var i = 0; i < 55; i++) {
        await repo.addTransaction(walletId: w1, categoryId: catId, amount: 1000, type: 'expense', notes: 'Tx $i', profileId: p1);
      }
      await repo.addTransaction(walletId: w2, categoryId: catId, amount: 25000, type: 'expense', notes: 'P2 Expense', profileId: p2);
      await repo.addSplitTransaction(
        walletId: w2,
        categoryId: catId,
        amount: 60000,
        shares: const [SplitShareDraft(debtorName: 'Budi', amount: 30000)],
        profileId: p2,
      );

      final allP1Tx = await repo.getTransactions(profileId: p1, limit: null);
      expect(allP1Tx.length, 55);

      final backup = await repo.exportFullJsonBackup();
      expect((backup['profiles'] as List).length, 2);
      expect((backup['wallets'] as List).map((w) => (w as Map)['name']), containsAll(['P1 Main', 'P2 Ops']));
      expect((backup['transactions'] as List).length, 57);
      expect((backup['receivables'] as List).length, 1);
      expect(backup['transactionsCount'], 57);
    });

    test('SetActiveProfileEvent updates receivables and loads more than 50 transactions', () async {
      final p1 = (await repo.getProfiles()).first.id;
      final catId = (await repo.getCategories()).firstWhere((c) => c.type == 'expense').id;
      await repo.addWallet(name: 'P1 Wallet', type: 'bank', initialBalance: 10000000, colorHex: '#10B981', iconName: 'bank', profileId: p1);
      final w1 = (await repo.getWallets(profileId: p1)).first.id;
      await repo.addSplitTransaction(
        walletId: w1,
        categoryId: catId,
        amount: 100000,
        shares: const [SplitShareDraft(debtorName: 'Andi', amount: 50000)],
        profileId: p1,
      );

      final p2 = await repo.addProfile(username: 'kedua', fullName: 'Kedua', setActive: false);
      await repo.addWallet(name: 'P2 Wallet', type: 'bank', initialBalance: 10000000, colorHex: '#3B82F6', iconName: 'bank', profileId: p2);
      final w2 = (await repo.getWallets(profileId: p2)).first.id;
      for (var i = 0; i < 55; i++) {
        await repo.addTransaction(walletId: w2, categoryId: catId, amount: 1000, type: 'expense', profileId: p2);
      }

      final bloc = FinanceBloc(repository: repo)..add(const LoadFinanceData());
      addTearDown(bloc.close);
      final s1 = await bloc.stream.firstWhere((s) => s.status == FinanceStatus.success && s.receivables.isNotEmpty);
      expect(s1.receivables.single.debtorName, 'Andi');

      final p2States = <FinanceState>[];
      final sub = bloc.stream.listen((s) {
        if (s.activeProfile?.id == p2) p2States.add(s);
      });
      addTearDown(sub.cancel);

      bloc.add(SetActiveProfileEvent(p2));
      final s2 = await bloc.stream.firstWhere((s) => s.activeProfile?.id == p2 && s.wallets.any((w) => w.name == 'P2 Wallet'));
      expect(p2States.any((s) => s.receivables.any((r) => r.debtorName == 'Andi')), isFalse);
      expect(s2.receivables, isEmpty);
      expect(s2.transactions.length, 55);
    });
  });

  group('Wave 7 — OnboardingImportModal Consent & Error Recovery', () {
    late AppDatabase db;
    late DriftFinanceRepository repo;
    late FinanceBloc bloc;
    late Directory exportDir;

    setUp(() async {
      exportDir = Directory.systemTemp.createTempSync('wave7_imp_');
      SettingsBackupHelper.candidateDirsOverride = () async => [exportDir];
      SettingsBackupHelper.ioRunnerOverride = <T>(fn) async => fn();
      ProfilePreferencesStorage.resetForTest();
      db = AppDatabase(NativeDatabase.memory());
      repo = DriftFinanceRepository(db);
      bloc = FinanceBloc(repository: repo)..add(const LoadFinanceData());
      await bloc.stream.firstWhere((s) => s.status == FinanceStatus.success);
    });

    tearDown(() async {
      SettingsBackupHelper.candidateDirsOverride = null;
      SettingsBackupHelper.ioRunnerOverride = null;
      await bloc.close();
      await db.close();
      if (exportDir.existsSync()) exportDir.deleteSync(recursive: true);
    });

    testWidgets('requires explicit confirmation before importing unencrypted JSON backup', (tester) async {
      var restored = false;
      final plainJson = jsonEncode({
        'wallets': [
          {
            'id': 'w_plain_1',
            'name': 'Dompet Plain',
            'type': 'cash',
            'currency': 'IDR',
            'balance': 100000.0,
            'colorHex': '#10B981',
            'iconName': 'wallet',
            'isSynced': false,
            'isDeleted': false,
            'createdAt': DateTime.now().toUtc().toIso8601String(),
            'updatedAt': DateTime.now().toUtc().toIso8601String(),
          },
        ],
      });

      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: BlocProvider.value(
            value: bloc,
            child: Builder(
              builder: (ctx) => ElevatedButton(
                onPressed: () => OnboardingImportModal.show(ctx, onImportSuccess: () => restored = true, initialJson: plainJson),
                child: const Text('Import'),
              ),
            ),
          ),
        ),
      ));
      await tester.tap(find.text('Import'));
      await tester.pumpAndSettle();

      expect(find.text('Impor Cadangan Tanpa Enkripsi?'), findsOneWidget);
      await tester.tap(find.text('Batal'));
      await tester.pumpAndSettle();
      expect(restored, isFalse);
      final wallets = await tester.runAsync(() => repo.getWallets());
      expect(wallets!.any((w) => w.id == 'w_plain_1'), isFalse);
    });

    testWidgets('surfaces restoreJsonBackup failure with retry instead of sticking on step 2', (tester) async {
      final badEncrypted = jsonEncode(BackupCipher.encrypt({
        'transactions': [
          {'amount': -500, 'type': 'expense'},
        ],
      }, 'secret123'));

      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: BlocProvider.value(
            value: bloc,
            child: Builder(
              builder: (ctx) => ElevatedButton(
                onPressed: () => OnboardingImportModal.show(ctx, onImportSuccess: () {}, initialJson: badEncrypted),
                child: const Text('ImportBad'),
              ),
            ),
          ),
        ),
      ));
      await tester.tap(find.text('ImportBad'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).first, 'secret123');
      await tester.tap(find.text('Buka Kunci & Pulihkan'));
      for (var i = 0; i < 10; i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 15)));
        await tester.pump(const Duration(milliseconds: 30));
      }
      await tester.pumpAndSettle();

      expect(find.text('Gagal Memulihkan Data'), findsOneWidget);
      expect(find.text('Coba Lagi'), findsOneWidget);
    });

    testWidgets('recovers cleanly when encrypted backup has non-list table or non-map profile', (tester) async {
      final malformedEncrypted = jsonEncode(BackupCipher.encrypt({
        'wallets': 'not-a-list',
        'profile': 123,
      }, 'secret123'));

      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: BlocProvider.value(
            value: bloc,
            child: Builder(
              builder: (ctx) => ElevatedButton(
                onPressed: () => OnboardingImportModal.show(ctx, onImportSuccess: () {}, initialJson: malformedEncrypted),
                child: const Text('ImportMalformed'),
              ),
            ),
          ),
        ),
      ));
      await tester.tap(find.text('ImportMalformed'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextField).first, 'secret123');
      await tester.tap(find.text('Buka Kunci & Pulihkan'));
      for (var i = 0; i < 10; i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 15)));
        await tester.pump(const Duration(milliseconds: 30));
      }
      await tester.pumpAndSettle();

      expect(find.text('Gagal Memulihkan Data'), findsOneWidget);
      expect(find.text('Coba Lagi'), findsOneWidget);
    });

    testWidgets('OnboardingImportFileTile rejects symlink files cleanly without leaking raw paths', (tester) async {
      final target = File('${exportDir.path}/real.json')..writeAsStringSync('{"wallets":[]}');
      final link = Link('${exportDir.path}/link.json')..createSync(target.path);
      String? selected;

      await tester.pumpWidget(MaterialApp(
        home: Scaffold(
          body: Column(children: [
            OnboardingImportFileTile(file: File(link.path), onSelected: (raw) => selected = raw),
            OnboardingImportFileTile(file: target, onSelected: (raw) => selected = raw),
          ]),
        ),
      ));
      await tester.tap(find.text('link.json'));
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 30)));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(selected, isNull);
      expect(find.text('Tautan simbolik tidak diizinkan untuk impor cadangan.'), findsOneWidget);

      await tester.tap(find.text('real.json'));
      for (var i = 0; i < 10 && selected == null; i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 15)));
        await tester.pump();
      }
      expect(selected, '{"wallets":[]}');
    });
  });

  group('Wave 7 — Export Escaping, WebView Policy, AppCurrency & ShareImageService', () {
    tearDown(() => AppCurrency.resetRates());

    test('neutralizes leading-whitespace formulas in CSV/XML and strips illegal XML controls', () {
      expect(SettingsExportSubPage.formatCsvCell(" =CMD|'/C calc'!A0"), '"\' =CMD|\'/C calc\'!A0"');
      expect(SettingsExportSubPage.formatCsvCell('\t+1+1'), '"\'\t+1+1"');
      expect(SettingsExportSubPage.formatCsvCell('normal "note"'), '"normal ""note"""');
      expect(SettingsExportSubPage.formatXmlCell('  =SUM(A1:A2)\x00\x0B<x>&'), '&apos;  =SUM(A1:A2)&lt;x&gt;&amp;');
    });

    test('enforces WebView HTTPS host allowlist and hands external HTTPS off safely', () {
      String? openedExternal;
      expect(KofiWebViewModal.isAllowedWebUrl('https://ko-fi.com/david4rr'), isTrue);
      expect(KofiWebViewModal.isAllowedWebUrl('https://github.com/David4rr/fiBOnanci'), isTrue);
      expect(KofiWebViewModal.isAllowedWebUrl('http://ko-fi.com/david4rr'), isFalse);
      expect(KofiWebViewModal.isAllowedWebUrl('https://user@ko-fi.com/david4rr'), isFalse);
      expect(KofiWebViewModal.isAllowedWebUrl('https://evil.com'), isFalse);

      expect(KofiWebViewModal.decideNavigation('https://ko-fi.com/support'), NavigationDecision.navigate);
      expect(
        KofiWebViewModal.decideNavigation('https://paypal.com/checkout', onOpenExternal: (u) => openedExternal = u),
        NavigationDecision.prevent,
      );
      expect(openedExternal, 'https://paypal.com/checkout');

      openedExternal = null;
      expect(
        KofiWebViewModal.decideNavigation('javascript:alert(1)', onOpenExternal: (u) => openedExternal = u),
        NavigationDecision.prevent,
      );
      expect(
        KofiWebViewModal.decideNavigation('http://insecure.example', onOpenExternal: (u) => openedExternal = u),
        NavigationDecision.prevent,
      );
      expect(openedExternal, isNull);
    });

    test('hardens AppCurrency setRate, syncLiveRates bounds, and negative formatCompact', () async {
      AppCurrency.setRate('USD', double.nan);
      AppCurrency.setRate('USD', double.infinity);
      AppCurrency.setRate('USD', -100);
      AppCurrency.setRate('USD', 1e12);
      expect(AppCurrency.rateFor('USD'), 16000.0);

      final extremeClient = _FakeClient(_FakeResponse(200, [
        utf8.encode(jsonEncode({'rates': {'USD': 1e-30, 'EUR': 0, 'SGD': -1}})),
      ]));
      expect(await AppCurrency.syncLiveRates(client: extremeClient), isFalse);
      expect(extremeClient.lastRequest!.followRedirects, isFalse);
      expect(extremeClient.connectionTimeout, const Duration(seconds: 30));
      expect(extremeClient.closed, isFalse);
      expect(AppCurrency.rateFor('USD'), 16000.0);

      final hugeClient = _FakeClient(_FakeResponse(200, [List<int>.filled(AppCurrency.maxResponseBytes + 1, 65)]));
      expect(await AppCurrency.syncLiveRates(client: hugeClient), isFalse);

      final okClient = _FakeClient(_FakeResponse(200, [
        utf8.encode(jsonEncode({'rates': {'USD': 1 / 16250}})),
      ]));
      expect(await AppCurrency.syncLiveRates(client: okClient), isTrue);
      expect(AppCurrency.rateFor('USD'), 16250.0);

      expect(AppCurrency.formatCompact(-1500000, 'IDR'), '-Rp 1.5 Jt');
      expect(AppCurrency.formatCompact(-25000, 'IDR'), '-Rp 25 Rb');
      expect(AppCurrency.formatCompact(double.nan, 'IDR'), 'Rp 0');
    });

    test('sanitizes ShareImageService prefix and rejects traversal tokens', () {
      expect(ShareImageService.sanitizePrefix('fibonanci_user.1'), 'fibonanci_user_1');
      expect(() => ShareImageService.sanitizePrefix('../secret'), throwsArgumentError);
      expect(() => ShareImageService.sanitizePrefix('dir/file'), throwsArgumentError);
      expect(() => ShareImageService.sanitizePrefix('   '), throwsArgumentError);
      expect(() => ShareImageService.sanitizePrefix('___'), throwsArgumentError);
    });
  });
}
