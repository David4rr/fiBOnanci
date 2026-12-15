import 'dart:convert';
import 'dart:io';

import 'package:fibonanci_app/core/notifications/in_app_notification_storage.dart';
import 'package:fibonanci_app/core/notifications/local_notification_service.dart';
import 'package:fibonanci_app/core/notifications/spending_streak_notifier.dart';
import 'package:fibonanci_app/core/notifications/subscription_due_notifier.dart';
import 'package:fibonanci_app/core/storage/atomic_json_file.dart';
import 'package:fibonanci_app/core/storage/kofi_prompt_storage.dart';
import 'package:fibonanci_app/core/storage/notification_preferences_storage.dart';
import 'package:fibonanci_app/data/database/app_database.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:path/path.dart' as p;

class _FakeLocalPlugin extends Fake implements FlutterLocalNotificationsPlugin {
  int initCalls = 0;
  int showCalls = 0;

  @override
  Future<bool?> initialize({
    required InitializationSettings settings,
    DidReceiveNotificationResponseCallback? onDidReceiveNotificationResponse,
    DidReceiveBackgroundNotificationResponseCallback? onDidReceiveBackgroundNotificationResponse,
  }) async {
    initCalls++;
    await Future<void>.delayed(const Duration(milliseconds: 20));
    return true;
  }

  @override
  T? resolvePlatformSpecificImplementation<T extends FlutterLocalNotificationsPlatform>() => null;

  @override
  Future<void> show({
    required int id,
    String? title,
    String? body,
    NotificationDetails? notificationDetails,
    String? payload,
  }) async {
    showCalls++;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() => initializeDateFormatting('id_ID', null));

  late Directory tmpDir;

  setUp(() async {
    tmpDir = await Directory.systemTemp.createTemp('fibonanci_wave8_');
    AtomicJsonFile.resetForTest();
    NotificationPreferencesStorage.resetForTest();
    KofiPromptStorage.resetForTest();
    InAppNotificationStorage.resetForTest();
    SpendingStreakNotifier.resetStateForTest();
    SubscriptionDueNotifier.resetForTest();
  });

  tearDown(() async {
    AtomicJsonFile.resetForTest();
    NotificationPreferencesStorage.resetForTest();
    KofiPromptStorage.resetForTest();
    InAppNotificationStorage.resetForTest();
    SpendingStreakNotifier.resetStateForTest();
    SubscriptionDueNotifier.resetForTest();
    if (await tmpDir.exists()) await tmpDir.delete(recursive: true);
  });

  group('AtomicJsonFile list helpers', () {
    test('rejects object root and serializes concurrent writes before read', () async {
      final f = File(p.join(tmpDir.path, 'list.json'))..writeAsStringSync('{"bad":true}');
      await expectLater(AtomicJsonFile.readJsonList(f), throwsFormatException);

      await Future.wait([
        AtomicJsonFile.writeJsonListAtomic(f, [1, 2]),
        AtomicJsonFile.writeJsonListAtomic(f, [3, 4, 5]),
      ]);
      expect(await AtomicJsonFile.readJsonList(f), [3, 4, 5]);
    });
  });

  group('NotificationPreferencesStorage', () {
    test('keeps unloaded on corrupt JSON, recovers on valid file, freezes inner maps, skips malformed entries', () async {
      final f = File(p.join(tmpDir.path, 'notif_prefs.json'))..writeAsStringSync('["not","object"]');
      NotificationPreferencesStorage.resetForTest(customFile: f);
      await NotificationPreferencesStorage.load();
      expect(NotificationPreferencesStorage.lastError, 'corrupt_prefs_json');

      await f.writeAsString(jsonEncode({
        'review_first_mode': true,
        'ai_fallback_enabled': false,
        'unmatched': [
          {'id': 'bad-missing-ts', 'package': 'x'},
          {
            'id': 'ok-1',
            'package': 'com.bca',
            'title': 'Info',
            'text': 'Transaksi',
            'timestamp': 1000,
            'reason': 'unmatched',
          },
        ],
      }));
      await Future.wait([NotificationPreferencesStorage.load(), NotificationPreferencesStorage.load()]);
      expect(NotificationPreferencesStorage.lastError, isNull);
      expect(NotificationPreferencesStorage.reviewFirstMode, isTrue);
      expect(NotificationPreferencesStorage.aiFallbackEnabled, isFalse);
      expect(NotificationPreferencesStorage.unmatchedItems.length, 1);
      expect(
        () => NotificationPreferencesStorage.unmatchedItems.first['title'] = 'mutated',
        throwsUnsupportedError,
      );

      await NotificationPreferencesStorage.addUnmatched(
        packageName: 'com.jago',
        title: 'Bayar',
        text: 'Rp 10.000',
        timestampMs: 5000,
        reason: 'no_wallet',
      );
      expect(
        () => NotificationPreferencesStorage.unmatchedItems.first['title'] = 'hack',
        throwsUnsupportedError,
      );
    });
  });

  group('KofiPromptStorage', () {
    test('rejects corrupt/negative payloads, rejects non-positive snooze, persists atomically', () async {
      final f = File(p.join(tmpDir.path, 'kofi.json'))..writeAsStringSync('{"open_count":-5}');
      KofiPromptStorage.setStorageFile(f);
      await KofiPromptStorage.load();
      expect(KofiPromptStorage.lastError, 'corrupt_kofi_json');

      await expectLater(KofiPromptStorage.snooze(days: 0), throwsArgumentError);
      await expectLater(KofiPromptStorage.snooze(days: -2), throwsArgumentError);

      await f.writeAsString(jsonEncode({'open_count': 2, 'dismissed_permanently': false}));
      await KofiPromptStorage.recordAppOpen();
      expect(KofiPromptStorage.shouldShowPrompt(now: DateTime(2026, 12, 15)), isTrue);

      KofiPromptStorage.resetForTest();
      KofiPromptStorage.setStorageFile(f);
      await KofiPromptStorage.load();
      expect(KofiPromptStorage.shouldShowPrompt(now: DateTime(2026, 12, 15)), isTrue);
    });
  });

  group('InAppNotificationStorage', () {
    test('rejects corrupt timestamps without fabricating now, skips bad items, recovers from bad root', () async {
      expect(
        () => InAppNotificationItem.fromJson({
          'id': 'n1',
          'title': 'T',
          'body': 'B',
          'timestamp': 'not-a-date',
        }),
        throwsFormatException,
      );
      expect(
        () => InAppNotificationItem.fromJson({
          'id': '',
          'title': 'T',
          'body': 'B',
          'timestamp': '2026-12-15T08:00:00.000',
        }),
        throwsFormatException,
      );

      final f = File(p.join(tmpDir.path, 'in_app.json'))..writeAsStringSync('{"bad":1}');
      InAppNotificationStorage.setStorageFile(f);
      await InAppNotificationStorage.init();
      expect(InAppNotificationStorage.lastError, 'corrupt_in_app_json');
      expect(InAppNotificationStorage.notifications, isEmpty);

      await f.writeAsString(jsonEncode([
        {'id': 'bad', 'title': 'x', 'body': 'y', 'timestamp': 'invalid'},
        'garbage',
        {
          'id': 'ok1',
          'title': 'Valid',
          'body': 'Body',
          'category': 'bill',
          'timestamp': '2026-12-15T08:00:00.000',
          'isRead': false,
        },
      ]));
      await Future.wait([InAppNotificationStorage.init(), InAppNotificationStorage.init()]);
      expect(InAppNotificationStorage.lastError, isNull);
      expect(InAppNotificationStorage.notifications.length, 1);
      expect(InAppNotificationStorage.notifications.first.id, 'ok1');
    });
  });

  group('LocalNotificationService', () {
    test('maps WIB/WITA/WIT offsets explicitly, deduplicates initialize, returns false on non-Android', () async {
      expect(LocalNotificationService.resolveLocalLocation(const Duration(hours: 7))?.name, 'Asia/Jakarta');
      expect(LocalNotificationService.resolveLocalLocation(const Duration(hours: 8))?.name, 'Asia/Makassar');
      expect(LocalNotificationService.resolveLocalLocation(const Duration(hours: 9))?.name, 'Asia/Jayapura');

      final plugin = _FakeLocalPlugin();
      final service = LocalNotificationService.forTest(plugin);
      final results = await Future.wait([service.initialize(), service.initialize()]);
      expect(results, [true, true]);
      expect(plugin.initCalls, 1);

      if (!Platform.isAndroid) {
        AtomicJsonFile.diskIoDisabledResolver = () => false;
        expect(await service.canScheduleExactAlarms(), isFalse);
        expect(await service.requestExactAlarmsPermission(), isFalse);
      }
    });
  });

  group('SpendingStreakNotifier & SubscriptionDueNotifier parity', () {
    test('guards NaN, excludes pocket/reimbursement/deleted, subtracts split shares, caps session keys', () async {
      expect(SpendingStreakNotifier.evaluateAlert(todayExpense: 100, dailySafePace: double.nan, streak: 1), isNull);
      expect(SpendingStreakNotifier.evaluateAlert(todayExpense: double.infinity, dailySafePace: 100, streak: 1), isNull);

      final fakePlugin = _FakeLocalPlugin();
      final service = LocalNotificationService.forTest(fakePlugin);
      await service.initialize();
      LocalNotificationService.instanceForTest = service;

      final localDay = DateTime(2026, 12, 15, 10, 0);
      TransactionEntry tx(String id, double amt, {String type = 'expense', String? ref, bool deleted = false, String source = 'manual'}) =>
          TransactionEntry(
            id: id, amount: amt, type: type, categoryId: 'c1', walletId: 'w1',
            transactionDate: localDay.toUtc(), externalRef: ref, source: source,
            createdAt: localDay, updatedAt: localDay, isSynced: false, isDeleted: deleted,
          );

      final receivables = [
        ReceivableEntry(
          id: 'r1', transactionId: 'split1', debtorName: 'Budi', amount: 60000,
          isSettled: false, createdAt: localDay, updatedAt: localDay, isSynced: false, isDeleted: false,
        ),
      ];

      // Only 40k personal expense survives (split1 100k - 60k receivable); pocket/reimburse/NaN/deleted ignored.
      final notified = await SpendingStreakNotifier.checkAndNotify(
        transactions: [
          tx('del', 500000, deleted: true),
          tx('nan', double.nan),
          tx('pk', 500000, ref: 'pocket_in_1'),
          tx('rb', 500000, source: 'reimbursement'),
          tx('split1', 100000),
        ],
        receivables: receivables,
        dailySafePace: 100000,
        currentStreak: 3,
        referenceDate: localDay,
      );
      expect(notified, isFalse);

      var sent = 0;
      Future<void> capture({required int id, required String title, required String body, String? payload, String category = 'bill'}) async {
        sent++;
      }

      final badSub = SubscriptionEntry(
        id: 'bad', title: 'Bad', cost: double.nan, billingCycle: 'monthly', dueDay: 15,
        walletId: 'w1', categoryId: 'c1', autoDeduct: false, status: 'active',
        isInstallment: false, totalCycles: 0, paidCycles: 0, nextDueDate: localDay,
        createdAt: localDay, updatedAt: localDay, isSynced: false, isDeleted: false,
      );
      expect(await SubscriptionDueNotifier.notifyDueIfMissed(badSub, showReceipt: capture, referenceDate: localDay, reminderDaysBefore: const {0}), isFalse);

      for (var i = 0; i < SubscriptionDueNotifier.maxSessionKeys + 25; i++) {
        final sub = badSub.copyWith(id: 'sub_$i', cost: 10000);
        await SubscriptionDueNotifier.notifyDueIfMissed(sub, showReceipt: capture, referenceDate: localDay, reminderDaysBefore: const {0});
      }
      expect(sent, SubscriptionDueNotifier.maxSessionKeys + 25);
      expect(SubscriptionDueNotifier.sessionKeyCount, SubscriptionDueNotifier.maxSessionKeys);
      SubscriptionDueNotifier.resetForTest();
      expect(SubscriptionDueNotifier.sessionKeyCount, 0);
    });

    test('subscription_auto_deduct_runner is relocated out of lib/domain/services', () {
      expect(File('lib/domain/services/subscription_auto_deduct_runner.dart').existsSync(), isFalse);
      expect(File('lib/core/services/subscription_auto_deduct_runner.dart').existsSync(), isTrue);
    });
  });
}
