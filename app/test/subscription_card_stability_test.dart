import 'package:drift/drift.dart' as drift;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';

import 'package:fibonanci_app/bloc/finance/finance_bloc.dart';
import 'package:fibonanci_app/bloc/finance/finance_event.dart';
import 'package:fibonanci_app/data/database/app_database.dart';
import 'package:fibonanci_app/data/repositories/finance_repository.dart';
import 'package:fibonanci_app/presentation/screens/subscription_screen.dart';
import 'package:fibonanci_app/presentation/widgets/modernist_card_painter.dart';
import 'package:fibonanci_app/presentation/widgets/subscription_card.dart';

void main() {
  setUpAll(() async {
    await initializeDateFormatting('id_ID', null);
  });

  group('Subscription Card Visual Stability Tests', () {
    late AppDatabase db;
    late DriftFinanceRepository repo;
    late String walletId;
    late String catId;

    setUp(() async {
      db = AppDatabase(NativeDatabase.memory());
      repo = DriftFinanceRepository(db);
      final wallets = await repo.getWallets();
      final categories = await repo.getCategories();
      walletId = wallets.first.id;
      catId = categories.first.id;
    });

    tearDown(() async {
      await db.close();
    });

    ({Color bg, ModernistCardTheme theme, CardBadgeType badge, int idx}) snapshotCard(
      WidgetTester tester,
      String title,
    ) {
      final cardFinder = find.byWidgetPredicate(
        (w) => w is SubscriptionCard && w.subscription.title == title,
      );
      expect(cardFinder, findsOneWidget);
      final containerFinder = find.descendant(
        of: cardFinder,
        matching: find.byType(Container),
      );
      final container = tester.widget<Container>(containerFinder.first);
      final bg = (container.decoration as BoxDecoration).color!;
      final painterFinder = find.descendant(
        of: cardFinder,
        matching: find.byWidgetPredicate(
          (w) => w is CustomPaint && w.painter is ModernistCardPainter,
        ),
      );
      final painter = tester.widget<CustomPaint>(painterFinder).painter as ModernistCardPainter;
      final sub = tester.widget<SubscriptionCard>(cardFinder).subscription;
      final cfg = SubscriptionCardResolver.resolveConfig(subscription: sub);
      return (bg: bg, theme: painter.theme, badge: cfg.badgeType, idx: sub.cardThemeIndex!);
    }

    test('Persists unique cardThemeIndex on creation, survives edits and deletions without shifting', () async {
      final now = DateTime.now();
      await repo.addSubscription(
        title: 'Zebra Streaming',
        cost: 150000,
        dueDay: 25,
        nextDueDate: DateTime(now.year, now.month, 25),
        walletId: walletId,
        categoryId: catId,
      );
      await repo.addSubscription(
        title: 'Internet Fiber',
        cost: 350000,
        dueDay: 15,
        nextDueDate: DateTime(now.year, now.month, 15),
        walletId: walletId,
        categoryId: catId,
      );
      await repo.addSubscription(
        title: 'Alpha Cicilan',
        cost: 500000,
        dueDay: 3,
        nextDueDate: DateTime(now.year, now.month, 3),
        walletId: walletId,
        categoryId: catId,
        isInstallment: true,
        totalCycles: 12,
      );

      final subs1 = await repo.getSubscriptions();
      final byTitle1 = {for (final s in subs1) s.title: s};
      expect(byTitle1['Zebra Streaming']!.cardThemeIndex, 0);
      expect(byTitle1['Internet Fiber']!.cardThemeIndex, 1);
      expect(byTitle1['Alpha Cicilan']!.cardThemeIndex, 2);

      // Update title, cost, dueDay, wallet, and cycle: theme index must stay locked
      await repo.updateSubscription(
        subscriptionId: byTitle1['Zebra Streaming']!.id,
        title: 'Renamed Streaming',
        cost: 299000,
        dueDay: 1,
        nextDueDate: DateTime(now.year, now.month, 1),
        walletId: walletId,
        categoryId: catId,
        billingCycle: 'yearly',
      );
      // Delete middle card: other cards must NOT shift slots
      await repo.deleteSubscription(byTitle1['Internet Fiber']!.id);

      final subs2 = await repo.getSubscriptions();
      final byTitle2 = {for (final s in subs2) s.title: s};
      expect(byTitle2['Renamed Streaming']!.cardThemeIndex, 0);
      expect(byTitle2['Alpha Cicilan']!.cardThemeIndex, 2);

      // Adding a new card reuses freed slot 1 without disturbing slots 0 and 2
      await repo.addSubscription(
        title: 'Gym Pass',
        cost: 400000,
        dueDay: 2,
        nextDueDate: DateTime(now.year, now.month, 2),
        walletId: walletId,
        categoryId: catId,
      );
      final subs3 = await repo.getSubscriptions();
      final byTitle3 = {for (final s in subs3) s.title: s};
      expect(byTitle3['Renamed Streaming']!.cardThemeIndex, 0);
      expect(byTitle3['Gym Pass']!.cardThemeIndex, 1);
      expect(byTitle3['Alpha Cicilan']!.cardThemeIndex, 2);
    });

    test('Completed subscription retains its theme slot until deleted', () async {
      final now = DateTime.now();
      await repo.addSubscription(
        title: 'Cicilan HP',
        cost: 1000000,
        dueDay: 10,
        nextDueDate: DateTime(now.year, now.month, 10),
        walletId: walletId,
        categoryId: catId,
        isInstallment: true,
        totalCycles: 1,
      );
      final first = (await repo.getSubscriptions()).single;
      expect(first.cardThemeIndex, 0);

      await repo.markSubscriptionAsPaid(first.id, paymentDate: now);
      await repo.addSubscription(
        title: 'Tagihan Baru',
        cost: 50000,
        dueDay: 5,
        nextDueDate: DateTime(now.year, now.month, 5),
        walletId: walletId,
        categoryId: catId,
      );

      final all = await db.watchActiveSubscriptions().first;
      final byTitle = {for (final s in all) s.title: s};
      expect(byTitle['Cicilan HP']!.status, 'completed');
      expect(byTitle['Cicilan HP']!.cardThemeIndex, 0);
      expect(byTitle['Tagihan Baru']!.cardThemeIndex, 1);
    });

    test('Profiles isolate card theme slots independently', () async {
      final now = DateTime.now();
      final secondProfileId = await repo.addProfile(username: 'bisnis', fullName: 'Profil Bisnis');
      await repo.addWallet(
        name: 'Kas Bisnis',
        type: 'bank',
        initialBalance: 5000000,
        colorHex: '#3B82F6',
        iconName: 'wallet',
        profileId: secondProfileId,
      );
      final secondWalletId = (await repo.getWallets(profileId: secondProfileId)).single.id;

      await repo.addSubscription(
        title: 'Personal Sub',
        cost: 100000,
        dueDay: 10,
        nextDueDate: DateTime(now.year, now.month, 10),
        walletId: walletId,
        categoryId: catId,
        profileId: 'default_profile_1',
      );
      await repo.addSubscription(
        title: 'Business Sub',
        cost: 200000,
        dueDay: 10,
        nextDueDate: DateTime(now.year, now.month, 10),
        walletId: secondWalletId,
        categoryId: catId,
        profileId: secondProfileId,
      );

      final p1 = await repo.getSubscriptions(profileId: 'default_profile_1');
      final p2 = await repo.getSubscriptions(profileId: secondProfileId);
      expect(p1.single.cardThemeIndex, 0);
      expect(p2.single.cardThemeIndex, 0);
    });

    test('backfillSubscriptionCardThemeIndexes assigns deterministically by created_at ASC, id ASC', () async {
      final base = DateTime.utc(2026, 1, 1);
      await db.into(db.subscriptions).insert(SubscriptionsCompanion.insert(
            id: 'sub-b',
            walletId: walletId,
            categoryId: catId,
            title: 'B',
            cost: 10000,
            dueDay: 5,
            nextDueDate: base,
            createdAt: base.add(const Duration(minutes: 1)),
            updatedAt: base,
          ));
      await db.into(db.subscriptions).insert(SubscriptionsCompanion.insert(
            id: 'sub-a',
            walletId: walletId,
            categoryId: catId,
            title: 'A',
            cost: 20000,
            dueDay: 25,
            nextDueDate: base,
            createdAt: base,
            updatedAt: base,
          ));
      await db.into(db.subscriptions).insert(SubscriptionsCompanion.insert(
            id: 'sub-c',
            walletId: walletId,
            categoryId: catId,
            title: 'C',
            cost: 30000,
            dueDay: 1,
            nextDueDate: base,
            createdAt: base.add(const Duration(minutes: 1)),
            updatedAt: base,
            cardThemeIndex: const drift.Value(2),
          ));

      await db.backfillSubscriptionCardThemeIndexes();

      final rows = await repo.getSubscriptions();
      final byId = {for (final r in rows) r.id: r};
      expect(byId['sub-a']!.cardThemeIndex, 0);
      expect(byId['sub-b']!.cardThemeIndex, 1);
      expect(byId['sub-c']!.cardThemeIndex, 2);
    });

    test('restoreJsonBackup backfills legacy null cardThemeIndex and rejects invalid values', () async {
      final now = DateTime.utc(2026, 5, 1);
      final baseBackup = {
        'profiles': [
          {
            'id': 'default_profile_1',
            'username': 'user',
            'fullName': 'User',
            'currency': 'IDR',
            'isActive': true,
            'createdAt': now.toIso8601String(),
            'updatedAt': now.toIso8601String(),
            'isSynced': false,
            'isDeleted': false,
          }
        ],
        'subscriptions': [
          {
            'id': 'legacy-1',
            'profileId': 'default_profile_1',
            'walletId': walletId,
            'categoryId': catId,
            'title': 'Legacy 1',
            'cost': 100000.0,
            'billingCycle': 'monthly',
            'dueDay': 20,
            'nextDueDate': now.toIso8601String(),
            'autoDeduct': false,
            'status': 'active',
            'isInstallment': false,
            'paidCycles': 0,
            'createdAt': now.toIso8601String(),
            'updatedAt': now.toIso8601String(),
            'isSynced': false,
            'isDeleted': false,
          },
          {
            'id': 'kept-5',
            'profileId': 'default_profile_1',
            'walletId': walletId,
            'categoryId': catId,
            'title': 'Kept 5',
            'cost': 200000.0,
            'billingCycle': 'monthly',
            'dueDay': 5,
            'nextDueDate': now.toIso8601String(),
            'autoDeduct': false,
            'status': 'active',
            'isInstallment': false,
            'paidCycles': 0,
            'cardThemeIndex': 5,
            'createdAt': now.add(const Duration(minutes: 1)).toIso8601String(),
            'updatedAt': now.toIso8601String(),
            'isSynced': false,
            'isDeleted': false,
          },
        ],
      };

      await db.restoreJsonBackup(baseBackup);
      final restored = {for (final s in await repo.getSubscriptions()) s.id: s};
      expect(restored['legacy-1']!.cardThemeIndex, 0);
      expect(restored['kept-5']!.cardThemeIndex, 5);

      for (final badVal in [-1, 1.5, 'zero', true]) {
        final badBackup = {
          'subscriptions': [
            {
              'id': 'bad-1',
              'profileId': 'default_profile_1',
              'walletId': walletId,
              'categoryId': catId,
              'title': 'Bad',
              'cost': 10000.0,
              'billingCycle': 'monthly',
              'dueDay': 5,
              'nextDueDate': now.toIso8601String(),
              'autoDeduct': false,
              'status': 'active',
              'isInstallment': false,
              'paidCycles': 0,
              'cardThemeIndex': badVal,
              'createdAt': now.toIso8601String(),
              'updatedAt': now.toIso8601String(),
              'isSynced': false,
              'isDeleted': false,
            }
          ],
        };
        await expectLater(db.restoreJsonBackup(badBackup), throwsA(isA<FormatException>()));
      }
    });

    test('Resolver handles extreme indices deterministically without hash drift', () {
      final now = DateTime.utc(2026, 5, 1);
      SubscriptionEntry makeSub(String id, int? cardThemeIndex) => SubscriptionEntry(
            id: id,
            walletId: 'w-1',
            categoryId: 'c-1',
            title: 'Plan',
            cost: 10000,
            billingCycle: 'monthly',
            dueDay: 10,
            nextDueDate: now,
            autoDeduct: false,
            status: 'active',
            isInstallment: true,
            totalCycles: 12,
            paidCycles: 0,
            cardThemeIndex: cardThemeIndex,
            createdAt: now,
            updatedAt: now,
            isSynced: false,
            isDeleted: false,
          );

      // Persisted index beats display indexOverride and allSubscriptions
      final locked = makeSub('id-locked', 4);
      final c1 = SubscriptionCardResolver.resolveConfig(subscription: locked, index: 0);
      final c2 = SubscriptionCardResolver.resolveConfig(subscription: locked, index: 19, allSubscriptions: [makeSub('other', 0), locked]);
      expect(c1.backgroundColor, equals(c2.backgroundColor));
      expect(c1.badgeType, equals(c2.badgeType));

      // Negative & max-int safety
      final neg = makeSub('id-neg', -99);
      expect(SubscriptionCardResolver.resolveEffectiveIndex(neg), greaterThanOrEqualTo(0));
      final huge = makeSub('id-huge', 9223372036854775807);
      final hugeCfg = SubscriptionCardResolver.resolveConfig(subscription: huge);
      expect(hugeCfg.backgroundColor.a, 1.0);

      // FNV-1a determinism for dynamic golden-hue cards (>= 20)
      final high = makeSub('uuid-stable-25', 25);
      final h1 = SubscriptionCardResolver.resolveConfig(subscription: high);
      final h2 = SubscriptionCardResolver.resolveConfig(subscription: high);
      expect(h1.backgroundColor, equals(h2.backgroundColor));
      expect(stableCardSeedHash('uuid-stable-25'), equals(stableCardSeedHash('uuid-stable-25')));
    });

    testWidgets('Existing card appearance in SubscriptionScreen never shifts when adding earlier due-date bill or deleting another', (tester) async {
      tester.view.physicalSize = const Size(400 * 2, 900 * 2);
      tester.view.devicePixelRatio = 2.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final now = DateTime.now();
      await repo.addSubscription(
        title: 'Tagihan Akhir Bulan',
        cost: 250000,
        dueDay: 28,
        nextDueDate: DateTime(now.year, now.month, 28),
        walletId: walletId,
        categoryId: catId,
      );

      final bloc = FinanceBloc(repository: repo)..add(const LoadFinanceData());
      addTearDown(bloc.close);

      await tester.pumpWidget(
        BlocProvider<FinanceBloc>.value(
          value: bloc,
          child: const MaterialApp(home: SubscriptionScreen()),
        ),
      );
      await tester.pumpAndSettle();

      final initialSnap = snapshotCard(tester, 'Tagihan Akhir Bulan');

      // Insert a new installment sorting BEFORE 'Tagihan Akhir Bulan'
      await repo.addSubscription(
        title: 'Cicilan Awal Bulan',
        cost: 750000,
        dueDay: 1,
        nextDueDate: DateTime(now.year, now.month, 1),
        walletId: walletId,
        categoryId: catId,
        isInstallment: true,
        totalCycles: 6,
      );
      await tester.pumpAndSettle();

      final afterAddSnap = snapshotCard(tester, 'Tagihan Akhir Bulan');
      expect(afterAddSnap, equals(initialSnap));

      // Delete the newly added bill; original card still unchanged
      final newSub = (await repo.getSubscriptions()).firstWhere((s) => s.title == 'Cicilan Awal Bulan');
      await repo.deleteSubscription(newSub.id);
      await tester.pumpAndSettle();

      final afterDeleteSnap = snapshotCard(tester, 'Tagihan Akhir Bulan');
      expect(afterDeleteSnap, equals(initialSnap));
    });
  });
}
