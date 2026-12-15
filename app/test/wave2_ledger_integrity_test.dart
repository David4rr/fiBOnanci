import 'package:drift/drift.dart' hide isNotNull, isNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:fibonanci_app/bloc/finance/finance_bloc.dart';
import 'package:fibonanci_app/bloc/finance/finance_event.dart';
import 'package:fibonanci_app/bloc/finance/finance_state.dart';
import 'package:fibonanci_app/data/database/app_database.dart';
import 'package:fibonanci_app/data/repositories/finance_repository.dart';
import 'package:fibonanci_app/domain/services/split_bill_service.dart';
import 'package:fibonanci_app/core/services/subscription_auto_deduct_runner.dart';
import 'package:fibonanci_app/domain/services/subscription_payment_matcher.dart';
import 'package:fibonanci_app/domain/services/subscription_schedule_service.dart';

const _catFood = '11111111-1111-4111-8111-111111111101';

void main() {
  late AppDatabase db;
  late DriftFinanceRepository repo;
  final now = DateTime.utc(2026, 10, 10, 8, 0);

  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    repo = DriftFinanceRepository(db);
  });

  tearDown(() async {
    await db.close();
  });

  Future<String> insertWallet({
    required String id,
    required String profileId,
    String name = 'BCA Utama',
    double balance = 1000000,
    bool isDeleted = false,
  }) async {
    await db.into(db.wallets).insert(WalletsCompanion.insert(
          id: id,
          profileId: Value(profileId),
          name: name,
          type: 'bank',
          balance: Value(balance),
          colorHex: const Value('#0066AE'),
          iconName: const Value('account_balance'),
          createdAt: now,
          updatedAt: now,
          isDeleted: Value(isDeleted),
        ));
    return id;
  }

  Future<String> insertProfile({
    required String id,
    required String username,
    bool isActive = false,
  }) async {
    await db.into(db.profiles).insert(ProfilesCompanion.insert(
          id: id,
          username: Value(username),
          fullName: Value('User $username'),
          isActive: Value(isActive),
          createdAt: now,
          updatedAt: now,
        ));
    return id;
  }

  Future<String> insertSub({
    required String id,
    required String profileId,
    required String walletId,
    String title = 'Netflix',
    double cost = 100000,
    String billingCycle = 'monthly',
    String status = 'active',
    DateTime? nextDueDate,
    DateTime? lastPaidDate,
    int paidCycles = 0,
  }) async {
    await db.into(db.subscriptions).insert(SubscriptionsCompanion.insert(
          id: id,
          profileId: Value(profileId),
          walletId: walletId,
          categoryId: _catFood,
          title: title,
          cost: cost,
          billingCycle: Value(billingCycle),
          dueDay: 10,
          nextDueDate: nextDueDate ?? DateTime(2026, 10, 10),
          lastPaidDate: Value(lastPaidDate),
          paidCycles: Value(paidCycles),
          status: Value(status),
          autoDeduct: const Value(true),
          createdAt: now,
          updatedAt: now,
        ));
    return id;
  }

  group('Wave 2 — Database repair & backup', () {
    test('repairAndMigrateProfiles never hijacks another profile bank wallets and backfills receivables', () async {
      await db.getProfiles();
      await (db.update(db.wallets)..where((w) => w.profileId.equals('default_profile_1')))
          .write(const WalletsCompanion(isDeleted: Value(true)));
      await insertProfile(id: 'p_other', username: 'other');
      await insertWallet(id: 'w_bca_other', profileId: 'p_other', name: 'BCA Utama', balance: 5000000);
      await db.into(db.receivables).insert(ReceivablesCompanion.insert(
            id: 'rec_orphan',
            profileId: const Value(null),
            transactionId: 'tx_dummy',
            debtorName: 'Budi',
            amount: 50000,
            createdAt: now,
            updatedAt: now,
          ));

      await db.repairAndMigrateProfiles();

      final otherWallet = await (db.select(db.wallets)..where((w) => w.id.equals('w_bca_other'))).getSingle();
      expect(otherWallet.profileId, 'p_other');
      final rec = await (db.select(db.receivables)..where((r) => r.id.equals('rec_orphan'))).getSingle();
      expect(rec.profileId, 'default_profile_1');
    });

    test('restoreJsonBackup round-trips receivables and rejects malformed payloads', () async {
      await db.getProfiles();
      final recEntry = ReceivableEntry(
        id: 'rec_b1',
        profileId: 'default_profile_1',
        transactionId: 'tx_1',
        debtorName: 'Siti',
        amount: 75000,
        isSettled: false,
        createdAt: now,
        updatedAt: now,
        isSynced: false,
        isDeleted: false,
      );
      await db.restoreJsonBackup({'receivables': [recEntry.toJson()]});
      final loaded = await db.getActiveReceivables(profileId: 'default_profile_1');
      expect(loaded.map((r) => r.id), contains('rec_b1'));

      await expectLater(db.restoreJsonBackup({'unknown': []}), throwsA(isA<FormatException>()));
      await expectLater(db.restoreJsonBackup({'wallets': 'not-a-list'}), throwsA(isA<FormatException>()));
      await expectLater(db.restoreJsonBackup({'wallets': ['not-a-map']}), throwsA(isA<FormatException>()));
      await expectLater(
        db.restoreJsonBackup({'transactions': [{'amount': -10, 'type': 'expense'}]}),
        throwsA(isA<FormatException>()),
      );
      await expectLater(
        db.restoreJsonBackup({'transactions': [{'amount': 100, 'type': 'hacked'}]}),
        throwsA(isA<FormatException>()),
      );
    });
  });

  group('Wave 2 — Ledger, cross-profile, and receivable mutations', () {
    test('logTransactionWithBalanceMutation rejects invalid amounts, types, profiles, wallets, and transfers', () async {
      await db.getProfiles();
      await insertProfile(id: 'p2', username: 'second');
      final w1 = await insertWallet(id: 'w1', profileId: 'default_profile_1');
      final wDel = await insertWallet(id: 'w_del', profileId: 'default_profile_1', isDeleted: true);
      final w2 = await insertWallet(id: 'w2', profileId: 'p2');

      TransactionsCompanion makeTx({
        String walletId = 'w1',
        String? destId,
        String? profileId = 'default_profile_1',
        double amount = 10000,
        String type = 'expense',
      }) =>
          TransactionsCompanion.insert(
            id: 'tx_${DateTime.now().microsecondsSinceEpoch}',
            walletId: walletId,
            destinationWalletId: Value(destId),
            profileId: Value(profileId),
            categoryId: _catFood,
            amount: amount,
            type: type,
            transactionDate: now,
            createdAt: now,
            updatedAt: now,
          );

      for (final bad in [0.0, -500.0, double.nan, double.infinity]) {
        await expectLater(db.logTransactionWithBalanceMutation(tx: makeTx(amount: bad)), throwsArgumentError);
      }
      await expectLater(db.logTransactionWithBalanceMutation(tx: makeTx(type: 'bogus')), throwsArgumentError);
      await expectLater(db.logTransactionWithBalanceMutation(tx: makeTx(profileId: 'p2')), throwsStateError);
      await expectLater(db.logTransactionWithBalanceMutation(tx: makeTx(walletId: wDel)), throwsStateError);
      await expectLater(db.logTransactionWithBalanceMutation(tx: makeTx(type: 'transfer', destId: null)), throwsArgumentError);
      await expectLater(db.logTransactionWithBalanceMutation(tx: makeTx(type: 'transfer', destId: w1)), throwsArgumentError);
      await expectLater(db.logTransactionWithBalanceMutation(tx: makeTx(type: 'transfer', destId: 'missing')), throwsStateError);
      await expectLater(db.logTransactionWithBalanceMutation(tx: makeTx(type: 'transfer', destId: w2)), throwsStateError);
    });

    test('updateTransactionWithWalletReassignment guards deleted, cross-profile, linked, and split parent rows', () async {
      await db.getProfiles();
      await insertProfile(id: 'p2', username: 'second');
      final w1 = await insertWallet(id: 'w1', profileId: 'default_profile_1');
      final w2 = await insertWallet(id: 'w2', profileId: 'p2');

      await db.logCrossProfileTransferMutation(sourceWalletId: w1, destinationWalletId: w2, amount: 50000);
      final xferTx = (await repo.getTransactions(profileId: 'default_profile_1')).first;
      await expectLater(
        db.updateTransactionWithWalletReassignment(
          txId: xferTx.id, newWalletId: w1, newAmount: 90000, newType: 'expense', newCategoryId: _catFood,
        ),
        throwsStateError,
      );

      final splitTxId = await db.logSplitExpenseWithReceivables(
        tx: TransactionsCompanion.insert(
          id: 'tx_split',
          walletId: w1,
          profileId: const Value('default_profile_1'),
          categoryId: _catFood,
          amount: 100000,
          type: 'expense',
          transactionDate: now,
          createdAt: now,
          updatedAt: now,
        ),
        shares: const [SplitShareDraft(debtorName: 'Andi', amount: 60000)],
      );
      await expectLater(
        db.updateTransactionWithWalletReassignment(
          txId: splitTxId, newWalletId: w1, newAmount: 40000, newType: 'expense', newCategoryId: _catFood,
        ),
        throwsArgumentError,
      );
      await expectLater(
        db.updateTransactionWithWalletReassignment(
          txId: splitTxId, newWalletId: w2, newAmount: 100000, newType: 'expense', newCategoryId: _catFood,
        ),
        throwsStateError,
      );

      await db.deleteTransactionWithBalanceReversal(splitTxId);
      await expectLater(
        db.updateTransactionWithWalletReassignment(
          txId: splitTxId, newWalletId: w1, newAmount: 100000, newType: 'expense', newCategoryId: _catFood,
        ),
        throwsStateError,
      );
      await expectLater(db.restoreTransactionWithBalanceMutation(splitTxId), throwsStateError);
      await db.deleteTransactionWithBalanceReversal(xferTx.id);
      await expectLater(db.restoreTransactionWithBalanceMutation(xferTx.id), throwsStateError);
    });

    test('logCrossProfileTransferMutation rejects invalid amount, self-transfer, same-profile, and deleted wallets', () async {
      await db.getProfiles();
      await insertProfile(id: 'p2', username: 'second');
      final w1 = await insertWallet(id: 'w1', profileId: 'default_profile_1');
      final w1b = await insertWallet(id: 'w1b', profileId: 'default_profile_1');
      final w2Del = await insertWallet(id: 'w2_del', profileId: 'p2', isDeleted: true);

      await expectLater(db.logCrossProfileTransferMutation(sourceWalletId: w1, destinationWalletId: w2Del, amount: double.nan), throwsArgumentError);
      await expectLater(db.logCrossProfileTransferMutation(sourceWalletId: w1, destinationWalletId: w2Del, amount: double.infinity), throwsArgumentError);
      await expectLater(db.logCrossProfileTransferMutation(sourceWalletId: w1, destinationWalletId: w1, amount: 10000), throwsArgumentError);
      await expectLater(db.logCrossProfileTransferMutation(sourceWalletId: w1, destinationWalletId: w1b, amount: 10000), throwsArgumentError);
      await expectLater(db.logCrossProfileTransferMutation(sourceWalletId: w1, destinationWalletId: w2Del, amount: 10000), throwsStateError);
    });

    test('settleReceivableMutation blocks cross-profile wallet and deleteProfile tombstones receivables', () async {
      await db.getProfiles();
      await insertProfile(id: 'p2', username: 'second');
      final w1 = await insertWallet(id: 'w1', profileId: 'default_profile_1');
      final w2 = await insertWallet(id: 'w2', profileId: 'p2');
      await db.logSplitExpenseWithReceivables(
        tx: TransactionsCompanion.insert(
          id: 'tx_s2',
          walletId: w1,
          profileId: const Value('default_profile_1'),
          categoryId: _catFood,
          amount: 80000,
          type: 'expense',
          transactionDate: now,
          createdAt: now,
          updatedAt: now,
        ),
        shares: const [SplitShareDraft(debtorName: 'Rina', amount: 40000)],
      );
      final rec = (await db.getActiveReceivables(profileId: 'default_profile_1')).single;
      await expectLater(db.settleReceivableMutation(receivableId: rec.id, targetWalletId: w2), throwsStateError);

      await db.deleteProfile('default_profile_1');
      final leaked = await (db.select(db.receivables)..where((r) => r.id.equals(rec.id))).getSingle();
      expect(leaked.isDeleted, isTrue);
    });

    test('deleting historical subscription tx preserves latest state and deleteSubscription is profile/ref isolated', () async {
      await db.getProfiles();
      await insertProfile(id: 'p2', username: 'second');
      final w1 = await insertWallet(id: 'w1', profileId: 'default_profile_1');
      final w2 = await insertWallet(id: 'w2', profileId: 'p2');
      final s1 = await insertSub(id: 'sub1', profileId: 'default_profile_1', walletId: w1, title: 'Spotify', nextDueDate: DateTime(2026, 9, 10));
      final s2 = await insertSub(id: 'sub2', profileId: 'p2', walletId: w2, title: 'Spotify', nextDueDate: DateTime(2026, 9, 10));

      final octPay = DateTime.utc(2026, 9, 10);
      final novPay = DateTime.utc(2026, 10, 10);
      await db.markSubscriptionAsPaid(s1, paymentDate: octPay);
      await db.markSubscriptionAsPaid(s1, paymentDate: novPay);
      await db.markSubscriptionAsPaid(s2, paymentDate: novPay);
      await (db.update(db.subscriptions)..where((s) => s.id.equals(s1))).write(const SubscriptionsCompanion(status: Value('paused')));

      final s1Txs = (await repo.getTransactions(profileId: 'default_profile_1'))
        ..sort((a, b) => a.transactionDate.compareTo(b.transactionDate));
      final beforeSub = await (db.select(db.subscriptions)..where((s) => s.id.equals(s1))).getSingle();
      await db.deleteTransactionWithBalanceReversal(s1Txs.first.id);

      final afterSub = await (db.select(db.subscriptions)..where((s) => s.id.equals(s1))).getSingle();
      expect(afterSub.paidCycles, 1);
      expect(afterSub.lastPaidDate?.toUtc(), novPay);
      expect(afterSub.nextDueDate, beforeSub.nextDueDate);
      expect(afterSub.status, 'paused');

      await expectLater(db.restoreTransactionWithBalanceMutation(s1Txs.first.id), throwsStateError);
      await expectLater(db.markSubscriptionAsPaid(s1, actualAmount: -100), throwsArgumentError);
      await expectLater(db.markSubscriptionAsPaid(s1, actualAmount: double.nan), throwsArgumentError);
      await expectLater(db.markSubscriptionAsPaid(s1, existingTransactionId: 'missing_tx'), throwsStateError);

      final s2Tx = (await repo.getTransactions(profileId: 'p2')).single;
      await expectLater(db.markSubscriptionAsPaid(s1, existingTransactionId: s2Tx.id), throwsStateError);

      await db.deleteSubscription(s1);
      final p2Remaining = await repo.getTransactions(profileId: 'p2');
      expect(p2Remaining.length, 1);
    });
  });

  group('Wave 2 — Schedule, matcher, auto-deduct, split bill, BLoC, profile repo', () {
    test('schedule normalizes UTC instants, validates billingCycle, and auto-deduct allows current cycle after overdue catch-up', () {
      final utcInstant = DateTime.utc(2026, 10, 10, 20, 0);
      final expectedLocal = utcInstant.toLocal();
      expect(
        SubscriptionScheduleService.dateOnly(utcInstant),
        DateTime(expectedLocal.year, expectedLocal.month, expectedLocal.day),
      );
      expect(
        () => SubscriptionScheduleService.advanceNextDueDate(
          currentNextDueDate: DateTime(2026, 10, 10),
          dueDay: 10,
          billingCycle: 'quarterly',
        ),
        throwsArgumentError,
      );
      final sub = SubscriptionEntry(
        id: 's1',
        profileId: 'default_profile_1',
        walletId: 'w1',
        categoryId: _catFood,
        title: 'IndiHome',
        cost: 300000,
        billingCycle: 'monthly',
        dueDay: 10,
        nextDueDate: DateTime(2026, 10, 10),
        lastPaidDate: DateTime(2026, 10, 2),
        autoDeduct: true,
        status: 'active',
        isInstallment: false,
        paidCycles: 1,
        createdAt: now,
        updatedAt: now,
        isSynced: false,
        isDeleted: false,
      );
      expect(SubscriptionAutoDeductRunner.isDueForAutoDeduct(sub, referenceDate: DateTime(2026, 10, 10)), isTrue);
    });

    test('matcher rejects non-finite costs, isolates profiles, enforces weekly ±3d window, and picks closest match', () {
      final sub = SubscriptionEntry(
        id: 's1',
        profileId: 'p1',
        walletId: 'w1',
        categoryId: _catFood,
        title: 'Gym',
        cost: 50000,
        billingCycle: 'weekly',
        dueDay: 6,
        nextDueDate: DateTime(2026, 10, 10),
        autoDeduct: true,
        status: 'active',
        isInstallment: false,
        paidCycles: 0,
        createdAt: now,
        updatedAt: now,
        isSynced: false,
        isDeleted: false,
      );
      TransactionEntry tx(String id, String profileId, DateTime dt, String notes) => TransactionEntry(
            id: id,
            profileId: profileId,
            walletId: 'w1',
            categoryId: _catFood,
            amount: 50000,
            type: 'expense',
            notes: notes,
            transactionDate: dt,
            source: 'notification_auto',
            createdAt: now,
            updatedAt: now,
            isSynced: false,
            isDeleted: false,
          );
      final list = [
        tx('wrong_profile', 'p2', now, 'Bayar Gym'),
        tx('too_old', 'p1', now.subtract(const Duration(days: 5)), 'Bayar Gym'),
        tx('farther', 'p1', now.subtract(const Duration(days: 2)), 'Bayar Gym'),
        tx('closest', 'p1', now.subtract(const Duration(hours: 2)), 'Bayar Gym'),
      ];
      expect(SubscriptionPaymentMatcher.findMatchingAutoTx(sub: sub, effectiveCost: double.nan, transactions: list, now: now), isNull);
      final match = SubscriptionPaymentMatcher.findMatchingAutoTx(sub: sub, effectiveCost: 50000, transactions: list, now: now);
      expect(match?.id, 'closest');
    });

    test('SplitBillService floors fractional totals and rejects > 64 runes', () {
      final parts = SplitBillService.splitEqually(totalAmount: 100.6, debtorCount: 2, includeSelf: false);
      expect(parts.fold<double>(0, (a, b) => a + b), lessThanOrEqualTo(100.6));
      final longName = '😀' * 65;
      expect(
        () => SplitBillService.validateShares(
          totalAmount: 10000,
          shares: [SplitShareDraft(debtorName: longName, amount: 5000)],
        ),
        throwsArgumentError,
      );
    });

    test('FinanceState clearErrorMessage and FinanceBloc profile switch preserve null safeToSpendWalletIds', () async {
      final errState = FinanceState(errorMessage: 'boom');
      expect(errState.copyWith(clearErrorMessage: true).errorMessage, isNull);

      final p2Id = await repo.addProfile(username: 'bisnis', fullName: 'Akun Bisnis');
      final w1 = await insertWallet(id: 'w_p1', profileId: 'default_profile_1');
      await insertWallet(id: 'w_p2', profileId: p2Id);

      final bloc = FinanceBloc(repository: repo);
      addTearDown(bloc.close);
      bloc.add(const LoadFinanceData());
      await bloc.stream.firstWhere((s) => s.status == FinanceStatus.success);
      bloc.add(SetSafeToSpendWalletsEvent({w1}));
      await bloc.stream.firstWhere((s) => s.safeToSpendWalletIds?.contains(w1) == true);

      bloc.add(SetActiveProfileEvent(p2Id));
      final switched = await bloc.stream.firstWhere((s) => s.activeProfile?.id == p2Id && s.wallets.any((w) => w.id == 'w_p2'));
      expect(switched.safeToSpendWalletIds, isNull);
    });

    test('DriftProfileRepository validates inputs and preserves avatarPath when omitted in updateProfile', () async {
      await expectLater(repo.addProfile(username: '   ', fullName: 'Valid'), throwsArgumentError);
      await expectLater(repo.addProfile(username: 'valid', fullName: '  '), throwsArgumentError);
      await expectLater(repo.addProfile(username: 'valid', fullName: 'Valid', monthlyIncomeTarget: -1), throwsArgumentError);

      final id = await repo.addProfile(username: 'alice', fullName: 'Alice', avatarPath: 'preset:avatar_5');
      await repo.updateProfile(profileId: id, username: 'alice', fullName: 'Alice Updated');
      final updated = (await repo.getProfiles()).firstWhere((p) => p.id == id);
      expect(updated.avatarPath, 'preset:avatar_5');
      expect(updated.fullName, 'Alice Updated');
    });
  });
}
