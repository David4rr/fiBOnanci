import 'package:flutter_test/flutter_test.dart';
import 'package:fibonanci_app/core/notifications/subscription_due_notifier.dart';
import 'package:fibonanci_app/data/database/app_database.dart';

void main() {
  group('SubscriptionDueNotifier', () {
    SubscriptionEntry makeSub({
      required String id,
      required DateTime nextDueDate,
      DateTime? lastPaidDate,
      bool autoDeduct = false,
      bool isInstallment = false,
      int? totalCycles,
      int paidCycles = 0,
    }) {
      final now = DateTime.now();
      return SubscriptionEntry(
        id: id,
        profileId: 'p1',
        title: 'Cicilan Laptop',
        cost: 500000,
        billingCycle: 'monthly',
        dueDay: nextDueDate.day,
        nextDueDate: nextDueDate,
        lastPaidDate: lastPaidDate,
        walletId: 'w1',
        categoryId: 'c1',
        autoDeduct: autoDeduct,
        isInstallment: isInstallment,
        totalCycles: totalCycles,
        paidCycles: paidCycles,
        status: 'active',
        createdAt: now,
        updatedAt: now,
        isSynced: false,
        isDeleted: false,
      );
    }

    test('fires immediate reminder once when unpaid installment is due today past 08:00', () async {
      final dueToday = DateTime(2026, 12, 5);
      final nowEvening = DateTime(2026, 12, 5, 21, 20);
      final sub = makeSub(id: 'sub-due-1', nextDueDate: dueToday, isInstallment: true, totalCycles: 6, paidCycles: 1);

      var callCount = 0;
      String? lastTitle;
      final first = await SubscriptionDueNotifier.notifyDueIfMissed(
        sub,
        referenceDate: nowEvening,
        showReceipt: ({required int id, required String title, required String body, String? payload, String category = 'bill'}) async {
          callCount++;
          lastTitle = title;
        },
      );
      expect(first, isTrue);
      expect(callCount, 1);
      expect(lastTitle, contains('Cicilan Laptop'));

      final second = await SubscriptionDueNotifier.notifyDueIfMissed(
        sub,
        referenceDate: nowEvening.add(const Duration(minutes: 5)),
        showReceipt: ({required int id, required String title, required String body, String? payload, String category = 'bill'}) async {
          callCount++;
        },
      );
      expect(second, isFalse);
      expect(callCount, 1);
    });

    test('skips if already paid for current due month', () async {
      final dueToday = DateTime(2026, 12, 5);
      final nowEvening = DateTime(2026, 12, 5, 21, 20);
      final sub = makeSub(id: 'sub-paid-1', nextDueDate: dueToday, lastPaidDate: DateTime(2026, 12, 5, 10, 0));

      var called = false;
      final res = await SubscriptionDueNotifier.notifyDueIfMissed(
        sub,
        referenceDate: nowEvening,
        showReceipt: ({required int id, required String title, required String body, String? payload, String category = 'bill'}) async {
          called = true;
        },
      );
      expect(res, isFalse);
      expect(called, isFalse);
    });

    test('fires H-1 catch-up reminder if opened on H-1 past 09:00', () async {
      final dueTomorrow = DateTime(2026, 12, 6);
      final nowH1Afternoon = DateTime(2026, 12, 5, 14, 0);
      final sub = makeSub(id: 'sub-h1-1', nextDueDate: dueTomorrow);

      var callCount = 0;
      final res = await SubscriptionDueNotifier.notifyDueIfMissed(
        sub,
        referenceDate: nowH1Afternoon,
        reminderDaysBefore: {3, 1, 0},
        showReceipt: ({required int id, required String title, required String body, String? payload, String category = 'bill'}) async {
          callCount++;
        },
      );
      expect(res, isTrue);
      expect(callCount, 1);
    });
  });
}
