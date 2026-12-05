part of '../finance_bloc.dart';

extension PocketBlocHandlers on FinanceBloc {
  Future<void> handleAddPocket(AddPocketEvent event, Emitter<FinanceState> emit) async {
    try {
      await repository.addPocket(
        name: event.name,
        type: event.type,
        targetAmount: event.targetAmount,
        initialAmount: event.initialAmount,
        colorHex: event.colorHex,
        iconName: event.iconName,
        targetDate: event.targetDate,
        linkedWalletId: event.linkedWalletId,
        notes: event.notes,
        profileId: state.profile.id,
        imagePath: event.imagePath,
        autoSweepSurplus: event.autoSweepSurplus,
        reminderEnabled: event.reminderEnabled,
      );
    } catch (e) {
      emit(state.copyWith(errorMessage: 'Gagal menambah kantong: $e'));
    }
  }

  Future<void> handleUpdatePocket(UpdatePocketEvent event, Emitter<FinanceState> emit) async {
    try {
      final prev = state.pockets.where((p) => p.id == event.pocketId).firstOrNull;
      await repository.updatePocket(
        pocketId: event.pocketId,
        name: event.name,
        type: event.type,
        targetAmount: event.targetAmount,
        colorHex: event.colorHex,
        iconName: event.iconName,
        targetDate: event.targetDate,
        linkedWalletId: event.linkedWalletId,
        notes: event.notes,
        imagePath: event.imagePath,
        autoSweepSurplus: event.autoSweepSurplus,
        reminderEnabled: event.reminderEnabled,
      );
      if (prev?.imagePath != null && prev!.imagePath != event.imagePath) {
        await PocketImageStorage.deletePocketImage(prev.imagePath);
      }
    } catch (e) {
      emit(state.copyWith(errorMessage: 'Gagal memperbarui kantong: $e'));
    }
  }

  Future<void> handleDeletePocket(DeletePocketEvent event, Emitter<FinanceState> emit) async {
    try {
      final prev = state.pockets.where((p) => p.id == event.pocketId).firstOrNull;
      await repository.deletePocket(event.pocketId);
      if (prev?.imagePath != null) {
        await PocketImageStorage.deletePocketImage(prev!.imagePath);
      }
    } catch (e) {
      emit(state.copyWith(errorMessage: 'Gagal menghapus kantong: $e'));
    }
  }

  Future<void> handleTransferPocketFunds(TransferPocketFundsEvent event, Emitter<FinanceState> emit) async {
    try {
      await repository.transferPocketFunds(
        pocketId: event.pocketId,
        walletId: event.walletId,
        amount: event.amount,
        isDepositToPocket: event.isDepositToPocket,
        notes: event.notes,
      );
    } catch (e) {
      emit(state.copyWith(errorMessage: 'Gagal memindahkan dana kantong: $e'));
    }
  }

  Future<void> handleTriggerDailySurplusSweep(
    TriggerDailySurplusSweepEvent event,
    Emitter<FinanceState> emit,
  ) async {
    try {
      final profileId = state.profile.id;
      final now = (event.referenceDate ?? DateTime.now()).toLocal();
      final todayKey =
          '${now.year.toString().padLeft(4, '0')}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';

      await ProfilePreferencesStorage.load();
      if (ProfilePreferencesStorage.getLastPocketSweepDate(profileId) == todayKey) return;

      final dailyPace = state.metrics.safeToSpendDaily;
      if (dailyPace <= 0) {
        await ProfilePreferencesStorage.setLastPocketSweepDate(profileId, todayKey);
        return;
      }

      final yesterday = DateTime(now.year, now.month, now.day).subtract(const Duration(days: 1));
      final yesterdayExpense = state.transactions.where((tx) {
        if (tx.isDeleted || tx.type != 'expense') return false;
        final d = tx.transactionDate.toLocal();
        return d.year == yesterday.year && d.month == yesterday.month && d.day == yesterday.day;
      }).fold<double>(0.0, (sum, tx) => sum + tx.amount);

      final leftover = (dailyPace - yesterdayExpense).floorToDouble();
      final allocations = PocketSurplusSweepService.calculateSweep(
        leftoverSurplus: leftover,
        pockets: state.pockets,
      );
      if (allocations.isEmpty) {
        await ProfilePreferencesStorage.setLastPocketSweepDate(profileId, todayKey);
        return;
      }

      final activeWallets = state.wallets.where((w) => !w.isDeleted && w.balance > 0).toList()
        ..sort((a, b) => b.balance.compareTo(a.balance));
      final remainingBalances = <String, double>{for (final w in activeWallets) w.id: w.balance};
      final sweptSummaries = <String>[];
      var notifyUser = false;

      for (final alloc in allocations) {
        WalletEntry? src;
        if (alloc.pocket.linkedWalletId != null) {
          final linkedBal = remainingBalances[alloc.pocket.linkedWalletId!] ?? 0.0;
          if (linkedBal >= alloc.amount) {
            src = activeWallets.firstWhere((w) => w.id == alloc.pocket.linkedWalletId);
          }
        }
        src ??= activeWallets
            .where((w) => (remainingBalances[w.id] ?? 0.0) >= alloc.amount)
            .firstOrNull;
        if (src == null) continue;

        remainingBalances[src.id] = (remainingBalances[src.id] ?? 0.0) - alloc.amount;
        await repository.transferPocketFunds(
          pocketId: alloc.pocket.id,
          walletId: src.id,
          amount: alloc.amount,
          isDepositToPocket: true,
          notes: 'Sweep Sisa Kuota Harian',
        );
        final amtLabel = 'Rp ${AppCurrency.formatIdrForInput(alloc.amount)}';
        sweptSummaries.add('${alloc.pocket.name} (+$amtLabel)');
        if (alloc.pocket.reminderEnabled) notifyUser = true;
      }

      if (sweptSummaries.isNotEmpty) {
        final l10n = AppL10n.current;
        final title = l10n.pocketSweepNotifTitle;
        final body = l10n.pocketSweepNotifBody(sweptSummaries.join(', '));
        if (notifyUser) {
          await LocalNotificationService.instance.showInstantReceipt(
            id: now.millisecondsSinceEpoch.remainder(1000000),
            title: title,
            body: body,
            category: 'pocket',
          );
        } else {
          await InAppNotificationStorage.addNotification(
            title: title,
            body: body,
            category: 'pocket',
          );
        }
      }

      await ProfilePreferencesStorage.setLastPocketSweepDate(profileId, todayKey);
    } catch (e) {
      emit(state.copyWith(errorMessage: 'Gagal sweep sisa kuota harian: $e'));
    }
  }
}
