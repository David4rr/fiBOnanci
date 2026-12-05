import 'package:drift/drift.dart' show Value;
import 'package:drift/native.dart';
import 'package:fibonanci_app/data/database/app_database.dart';
import 'package:fibonanci_app/domain/services/subscription_deck_sorter.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late AppDatabase db;
  late SubscriptionEntry template;

  setUp(() async {
    db = AppDatabase(NativeDatabase.memory());
    final wallets = await db.select(db.wallets).get();
    final cats = await db.select(db.categories).get();
    final now = DateTime(2026, 12, 4);
    await db.into(db.subscriptions).insert(
          SubscriptionsCompanion.insert(
            id: 'sub_tpl',
            profileId: const Value('default_profile_1'),
            walletId: wallets.first.id,
            categoryId: cats.first.id,
            title: 'Template',
            cost: 100000,
            dueDay: 10,
            nextDueDate: now,
            createdAt: now,
            updatedAt: now,
          ),
        );
    template = (await db.select(db.subscriptions).get()).first;
  });

  tearDown(() async {
    await db.close();
  });

  test('places paid/completed at top, nearest unpaid at focusIndex, upcoming unpaid below', () {
    final now = DateTime(2026, 12, 4);
    final completedInstallment = template.copyWith(
      id: 's1',
      title: 'Cicilan Lunas',
      dueDay: 1,
      status: 'completed',
      isInstallment: true,
      totalCycles: const Value(6),
      paidCycles: 6,
      nextDueDate: DateTime(2026, 12, 1),
    );
    final paidThisMonth = template.copyWith(
      id: 's2',
      title: 'Netflix Sudah Bayar',
      dueDay: 2,
      lastPaidDate: Value(DateTime(2026, 12, 2)),
      nextDueDate: DateTime(2027, 1, 2),
    );
    final unpaidNearest = template.copyWith(
      id: 's3',
      title: 'Listrik PLN',
      dueDay: 6,
      nextDueDate: DateTime(2026, 12, 6),
    );
    final unpaidLater = template.copyWith(
      id: 's4',
      title: 'Internet Biznet',
      dueDay: 20,
      nextDueDate: DateTime(2026, 12, 20),
    );

    final result = SubscriptionDeckSorter.sortForDeck(
      [unpaidLater, completedInstallment, unpaidNearest, paidThisMonth],
      referenceDate: now,
    );

    expect(result.focusIndex, 2);
    expect(result.items[0].id, 's1'); // top: completed
    expect(result.items[1].id, 's2'); // top: paid this month
    expect(result.items[2].id, 's3'); // center: nearest unpaid
    expect(result.items[3].id, 's4'); // bottom: later unpaid
  });

  test('focuses last card when all subscriptions are paid or completed', () {
    final now = DateTime(2026, 12, 4);
    final s1 = template.copyWith(
      id: 's1',
      status: 'completed',
      nextDueDate: DateTime(2026, 12, 1),
    );
    final s2 = template.copyWith(
      id: 's2',
      lastPaidDate: Value(DateTime(2026, 12, 3)),
      nextDueDate: DateTime(2027, 1, 3),
    );

    final result = SubscriptionDeckSorter.sortForDeck([s2, s1], referenceDate: now);
    expect(result.focusIndex, 1);
    expect(result.items.map((e) => e.id).toList(), ['s1', 's2']);
  });

  test('handles empty list safely', () {
    final result = SubscriptionDeckSorter.sortForDeck(const []);
    expect(result.items, isEmpty);
    expect(result.focusIndex, 0);
  });
}
