import 'dart:io';
import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:path/path.dart' as p;

import 'package:fibonanci_app/bloc/finance/finance_bloc.dart';
import 'package:fibonanci_app/bloc/finance/finance_event.dart';
import 'package:fibonanci_app/bloc/finance/finance_state.dart';
import 'package:fibonanci_app/core/storage/pocket_image_storage.dart';
import 'package:fibonanci_app/core/storage/profile_preferences_storage.dart';
import 'package:fibonanci_app/data/database/app_database.dart';
import 'package:fibonanci_app/data/repositories/finance_repository.dart';
import 'package:fibonanci_app/domain/services/pocket_ledger_matcher.dart';
import 'package:fibonanci_app/domain/services/pocket_surplus_sweep_service.dart';
import 'package:fibonanci_app/domain/services/pocket_trend_service.dart';
import 'package:fibonanci_app/presentation/modals/pocket/pocket_transfer_form.dart';

void main() {
  setUpAll(() async {
    await initializeDateFormatting('id_ID', null);
  });

  late AppDatabase db;
  late DriftFinanceRepository repo;
  final now = DateTime.utc(2026, 12, 10, 8, 0);

  setUp(() {
    ProfilePreferencesStorage.resetForTest();
    db = AppDatabase(NativeDatabase.memory());
    repo = DriftFinanceRepository(db);
  });

  tearDown(() async {
    PocketImageStorage.setBaseDirForTest(null);
    await db.close();
  });

  Future<String> insertProfile(String id, String username) async {
    await db.into(db.profiles).insert(ProfilesCompanion.insert(
          id: id,
          username: Value(username),
          fullName: Value('User $username'),
          createdAt: now,
          updatedAt: now,
        ));
    return id;
  }

  Future<String> insertWallet(String id, String profileId, {double balance = 1000000}) async {
    await db.into(db.wallets).insert(WalletsCompanion.insert(
          id: id,
          profileId: Value(profileId),
          name: 'Wallet $id',
          type: 'bank',
          balance: Value(balance),
          colorHex: const Value('#0066AE'),
          iconName: const Value('account_balance'),
          createdAt: now,
          updatedAt: now,
        ));
    return id;
  }

  group('Wave 3 — Pocket mutations & repository integrity', () {
    test('transferPocketFunds rejects NaN/Infinity/cross-profile, writes unified transfer type, and reverses accurately', () async {
      await db.getProfiles();
      await insertProfile('p2', 'second');
      final w1 = await insertWallet('w1', 'default_profile_1', balance: 500000);
      final w2 = await insertWallet('w2', 'p2', balance: 500000);

      await repo.addPocket(
        name: 'Dana Liburan',
        type: 'goal',
        initialAmount: 200000,
        colorHex: '#26D9D9',
        iconName: 'flag',
        linkedWalletId: w1,
        profileId: 'default_profile_1',
      );
      final pk = (await repo.getPockets(profileId: 'default_profile_1')).single;

      for (final bad in [0.0, -10.0, double.nan, double.infinity]) {
        await expectLater(
          db.transferPocketFunds(pocketId: pk.id, walletId: w1, amount: bad, isDepositToPocket: true),
          throwsArgumentError,
        );
      }
      await expectLater(
        db.transferPocketFunds(pocketId: pk.id, walletId: w2, amount: 50000, isDepositToPocket: true),
        throwsStateError,
      );

      await db.transferPocketFunds(pocketId: pk.id, walletId: w1, amount: 80000, isDepositToPocket: false);
      final txs = await repo.getTransactions(profileId: 'default_profile_1');
      final depTx = txs.singleWhere((t) => t.externalRef == PocketLedgerMatcher.depositRef(pk.id));
      final wdrTx = txs.singleWhere((t) => t.externalRef == PocketLedgerMatcher.withdrawRef(pk.id));
      expect(depTx.type, 'transfer');
      expect(wdrTx.type, 'transfer');
      expect((await (db.select(db.wallets)..where((w) => w.id.equals(w1))).getSingle()).balance, 380000);
      expect((await (db.select(db.pockets)..where((p) => p.id.equals(pk.id))).getSingle()).currentAmount, 120000);

      // Reversing withdrawal debits wallet back and restores pocket balance
      await db.deleteTransactionWithBalanceReversal(wdrTx.id);
      expect((await (db.select(db.wallets)..where((w) => w.id.equals(w1))).getSingle()).balance, 300000);
      expect((await (db.select(db.pockets)..where((p) => p.id.equals(pk.id))).getSingle()).currentAmount, 200000);
    });

    test('deletePocket logs transfer close refund, prevents replay double-refund, and blocks cross-profile refund', () async {
      await db.getProfiles();
      await insertProfile('p2', 'second');
      final w1 = await insertWallet('w1', 'default_profile_1', balance: 500000);
      final w2 = await insertWallet('w2', 'p2', balance: 500000);

      await repo.addPocket(
        name: 'Darurat',
        type: 'emergency',
        initialAmount: 150000,
        colorHex: '#7DF24E',
        iconName: 'shield',
        linkedWalletId: w1,
        profileId: 'default_profile_1',
      );
      final pk = (await repo.getPockets(profileId: 'default_profile_1')).single;
      await db.deletePocket(pk.id);
      await db.deletePocket(pk.id); // replay must no-op

      expect((await (db.select(db.wallets)..where((w) => w.id.equals(w1))).getSingle()).balance, 500000);
      final closeTx = (await repo.getTransactions(profileId: 'default_profile_1'))
          .singleWhere((t) => t.externalRef == PocketLedgerMatcher.closeRef(pk.id));
      expect(closeTx.type, 'transfer');

      // Pocket whose profile has zero active wallets must throw instead of leaking to p2 or destroying funds
      await db.into(db.wallets).insertOnConflictUpdate(
            (await (db.select(db.wallets)..where((w) => w.id.equals(w1))).getSingle()).copyWith(isDeleted: false),
          );
      await repo.addPocket(
        name: 'Terkunci',
        type: 'savings',
        initialAmount: 100000,
        colorHex: '#A855F7',
        iconName: 'savings',
        linkedWalletId: w1,
        profileId: 'default_profile_1',
      );
      final pk2 = (await repo.getPockets(profileId: 'default_profile_1')).single;
      await (db.update(db.wallets)..where((w) => w.profileId.equals('default_profile_1')))
          .write(const WalletsCompanion(isDeleted: Value(true)));

      await expectLater(db.deletePocket(pk2.id), throwsStateError);
      expect((await (db.select(db.wallets)..where((w) => w.id.equals(w2))).getSingle()).balance, 500000);
      expect((await (db.select(db.pockets)..where((p) => p.id.equals(pk2.id))).getSingle()).currentAmount, 100000);
    });

    test('addPocket validates inputs/linkedWallet/overdraft and updatePocket preserves omitted booleans', () async {
      await db.getProfiles();
      await insertProfile('p2', 'second');
      final w1 = await insertWallet('w1', 'default_profile_1', balance: 50000);
      final w2 = await insertWallet('w2', 'p2', balance: 500000);

      await expectLater(repo.addPocket(name: '  ', type: 'goal', colorHex: '#FFFFFF', iconName: 'flag'), throwsArgumentError);
      await expectLater(repo.addPocket(name: 'X', type: 'invalid', colorHex: '#FFFFFF', iconName: 'flag'), throwsArgumentError);
      await expectLater(repo.addPocket(name: 'X', type: 'goal', initialAmount: double.nan, colorHex: '#FFFFFF', iconName: 'flag'), throwsArgumentError);
      await expectLater(repo.addPocket(name: 'X', type: 'goal', targetAmount: -1, colorHex: '#FFFFFF', iconName: 'flag'), throwsArgumentError);
      await expectLater(repo.addPocket(name: 'X', type: 'goal', initialAmount: 10000, colorHex: '#FFFFFF', iconName: 'flag'), throwsArgumentError);
      await expectLater(
        repo.addPocket(name: 'X', type: 'goal', initialAmount: 10000, linkedWalletId: w2, profileId: 'default_profile_1', colorHex: '#FFFFFF', iconName: 'flag'),
        throwsStateError,
      );
      await expectLater(
        repo.addPocket(name: 'X', type: 'goal', initialAmount: 90000, linkedWalletId: w1, profileId: 'default_profile_1', colorHex: '#FFFFFF', iconName: 'flag'),
        throwsStateError,
      );
      expect(await repo.getPockets(profileId: 'default_profile_1'), isEmpty);

      await repo.addPocket(
        name: 'Targetku',
        type: 'goal',
        colorHex: '#26D9D9',
        iconName: 'flag',
        profileId: 'default_profile_1',
        autoSweepSurplus: true,
        reminderEnabled: false,
      );
      final pk = (await repo.getPockets(profileId: 'default_profile_1')).single;
      await repo.updatePocket(pocketId: pk.id, name: 'Target Baru', type: 'goal', colorHex: '#26D9D9', iconName: 'flag');
      final updated = (await repo.getPockets(profileId: 'default_profile_1')).single;
      expect(updated.autoSweepSurplus, isTrue);
      expect(updated.reminderEnabled, isFalse);
    });
  });

  group('Wave 3 — Atomic sweep, image storage isolation & trend service', () {
    test('executeDailySurplusSweepMutation respects allowedWalletIds, linked shortfall, and DB same-day idempotency', () async {
      await db.getProfiles();
      await (db.update(db.wallets)..where((w) => w.profileId.equals('default_profile_1')))
          .write(const WalletsCompanion(isDeleted: Value(true)));
      final wSpend = await insertWallet('w_spend', 'default_profile_1', balance: 1500000);
      final wVault = await insertWallet('w_vault', 'default_profile_1', balance: 9000000);
      final wShort = await insertWallet('w_short', 'default_profile_1', balance: 1000);

      await repo.addPocket(
        name: 'ShortLinked',
        type: 'goal',
        colorHex: '#26D9D9',
        iconName: 'flag',
        linkedWalletId: wShort,
        autoSweepSurplus: true,
        profileId: 'default_profile_1',
      );
      await repo.addPocket(
        name: 'FreeGoal',
        type: 'goal',
        colorHex: '#26D9D9',
        iconName: 'flag',
        autoSweepSurplus: true,
        profileId: 'default_profile_1',
      );

      final res1 = await db.executeDailySurplusSweepMutation(
        profileId: 'default_profile_1',
        referenceDate: DateTime(2026, 12, 10, 9, 0),
        cycleDay: 1,
        allowedWalletIds: {wSpend, wShort},
      );
      expect(res1.status, PocketSweepStatus.executed);
      expect(res1.records.map((r) => r.pocketName), ['FreeGoal']);
      expect((await (db.select(db.wallets)..where((w) => w.id.equals(wVault))).getSingle()).balance, 9000000);
      expect((await (db.select(db.wallets)..where((w) => w.id.equals(wShort))).getSingle()).balance, 1000);

      // Even without prefs cache, SQLite blocks same-day replay
      final res2 = await db.executeDailySurplusSweepMutation(
        profileId: 'default_profile_1',
        referenceDate: DateTime(2026, 12, 10, 18, 0),
        cycleDay: 1,
        allowedWalletIds: {wSpend, wShort},
      );
      expect(res2.status, PocketSweepStatus.alreadySweptToday);
    });

    test('PocketSurplusSweepService ignores non-finite pocket amounts and water-fills remainder', () {
      PocketEntry mk(String id, double cur, double? tgt) => PocketEntry(
            id: id,
            name: id,
            type: 'goal',
            colorHex: '#FFFFFF',
            iconName: 'flag',
            currentAmount: cur,
            targetAmount: tgt,
            autoSweepSurplus: true,
            reminderEnabled: true,
            createdAt: now,
            updatedAt: now,
            isSynced: false,
            isDeleted: false,
          );
      final allocs = PocketSurplusSweepService.calculateSweep(
        leftoverSurplus: 1000,
        pockets: [mk('nan', double.nan, 5000), mk('small', 900, 1000), mk('big', 0, null)],
      );
      expect(allocs.length, 2);
      expect(allocs[0].amount, 100);
      expect(allocs[1].amount, 900);
    });

    test('PocketImageStorage isolates profiles, rejects traversal/symlinks, and throws on missing source', () async {
      final base = Directory.systemTemp.createTempSync('fibonanci_pk_img_');
      addTearDown(() {
        if (base.existsSync()) base.deleteSync(recursive: true);
      });
      PocketImageStorage.setBaseDirForTest(base);

      final srcA = File(p.join(base.path, 'a.jpg'))..writeAsBytesSync([1, 2, 3]);
      final srcB = File(p.join(base.path, 'b.png'))..writeAsBytesSync([4, 5, 6]);
      final outside = File(p.join(base.path, 'secret.txt'))..writeAsStringSync('keep');

      final savedA = (await PocketImageStorage.savePocketImage(srcA.path, profileId: 'prof_a'))!;
      final savedB = (await PocketImageStorage.savePocketImage(srcB.path, profileId: 'prof_b'))!;
      expect(File(savedA).existsSync(), isTrue);
      expect(File(savedB).existsSync(), isTrue);

      await PocketImageStorage.pruneOrphanImages(const [], profileId: 'prof_a');
      expect(File(savedA).existsSync(), isFalse);
      expect(File(savedB).existsSync(), isTrue);

      await expectLater(PocketImageStorage.savePocketImage(srcA.path, profileId: '../escape'), throwsArgumentError);
      await expectLater(PocketImageStorage.savePocketImage(p.join(base.path, 'missing.jpg'), profileId: 'prof_a'), throwsA(isA<FileSystemException>()));
      await expectLater(PocketImageStorage.deletePocketImage(outside.path), throwsArgumentError);

      final sym = Link(p.join(base.path, 'app_pockets', 'prof_b', 'evil.jpg'))..createSync(outside.path);
      await expectLater(PocketImageStorage.deletePocketImage(sym.path), throwsArgumentError);
      expect(outside.existsSync(), isTrue);
    });

    test('PocketTrendService uses externalRef strictly, drops deleted/future rows, rejects bad filter, returns null pct from zero', () {
      TransactionEntry tx(String id, {String? ref, double amt = 100000, DateTime? dt, bool deleted = false, String? notes}) =>
          TransactionEntry(
            id: id,
            walletId: 'w1',
            categoryId: '11111111-1111-4111-8111-111111111111',
            amount: amt,
            type: 'transfer',
            notes: notes,
            externalRef: ref,
            transactionDate: dt ?? DateTime(2026, 12, 10, 10, 0),
            source: 'pocket_auto_sweep',
            createdAt: now,
            updatedAt: now,
            isSynced: false,
            isDeleted: deleted,
          );

      final res = PocketTrendService.computePocketTrendSeries(
        currentTotal: 70000,
        filter: '1M',
        referenceDate: DateTime(2026, 12, 10, 12, 0),
        transactions: [
          tx('sweep', ref: 'pocket_in_p1', amt: 100000, notes: 'Sweep Sisa Kuota Harian'),
          tx('withdraw', ref: 'pocket_out_p1', amt: 30000, notes: 'Tarik'),
          tx('deleted', ref: 'pocket_in_p1', amt: 500000, deleted: true),
          tx('unrelated', ref: null, amt: 999999, notes: 'Beli kantong plastik'),
          tx('future', ref: 'pocket_in_p1', amt: 400000, dt: DateTime(2026, 12, 12)),
        ],
      );
      expect(res.initialBalance, 0.0);
      expect(res.delta, 70000.0);
      expect(res.percentChange, isNull);
      expect(
        () => PocketTrendService.computePocketTrendSeries(currentTotal: 0, transactions: const [], filter: 'INVALID'),
        throwsArgumentError,
      );
    });

    testWidgets('PocketTransferForm stays open and displays error when persistence fails', (tester) async {
      await db.getProfiles();
      final w1 = await insertWallet('w_ui', 'default_profile_1', balance: 500000);
      await repo.addPocket(name: 'UI Goal', type: 'goal', colorHex: '#26D9D9', iconName: 'flag', linkedWalletId: w1);
      final pk = (await repo.getPockets()).single;
      final bloc = FinanceBloc(repository: repo);
      bloc.add(const LoadFinanceData());
      await bloc.stream.firstWhere((s) => s.status == FinanceStatus.success && s.pockets.isNotEmpty);
      addTearDown(() async {
        await bloc.close();
      });

      // Soft-delete pocket directly in DB so UI check passes while persistence rejects
      await (db.update(db.pockets)..where((p) => p.id.equals(pk.id))).write(const PocketsCompanion(isDeleted: Value(true)));
      var succeeded = false;
      await tester.pumpWidget(
        BlocProvider<FinanceBloc>.value(
          value: bloc,
          child: MaterialApp(
            home: Scaffold(
              body: PocketTransferForm(pocket: pk, isDeposit: true, onSuccess: () => succeeded = true),
            ),
          ),
        ),
      );
      await tester.enterText(find.byType(TextField), '50000');
      await tester.tap(find.text('Konfirmasi'));
      await tester.pumpAndSettle();

      expect(succeeded, isFalse);
      expect(find.textContaining('Gagal memindahkan dana kantong'), findsOneWidget);
    });
  });
}
