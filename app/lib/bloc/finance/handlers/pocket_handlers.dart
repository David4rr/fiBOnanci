part of '../finance_bloc.dart';

extension PocketBlocHandlers on FinanceBloc {
  static final Set<String> _sweepingProfiles = <String>{};

  static void _finishAck(Completer<String?>? ack, String? error) {
    if (ack != null && !ack.isCompleted) ack.complete(error);
  }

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
    } on Object catch (e) {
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
        try {
          await PocketImageStorage.deletePocketImage(prev.imagePath);
        } on Object catch (e, st) {
          developer.log('Failed to delete replaced pocket image', name: 'PocketBlocHandlers', error: e, stackTrace: st);
        }
      }
    } on Object catch (e) {
      emit(state.copyWith(errorMessage: 'Gagal memperbarui kantong: $e'));
    }
  }

  /// Soft-deletes a pocket; physical image deletion is deferred to explicit orphan
  /// pruning so soft-deleted records retain recoverability during LWW sync.
  Future<void> handleDeletePocket(DeletePocketEvent event, Emitter<FinanceState> emit) async {
    try {
      await repository.deletePocket(event.pocketId);
      _finishAck(event.onResult, null);
    } on Object catch (e) {
      final msg = 'Gagal menghapus kantong: $e';
      emit(state.copyWith(errorMessage: msg));
      _finishAck(event.onResult, msg);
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
      _finishAck(event.onResult, null);
    } on Object catch (e) {
      final msg = 'Gagal memindahkan dana kantong: $e';
      emit(state.copyWith(errorMessage: msg));
      _finishAck(event.onResult, msg);
    }
  }

  Future<void> handleTriggerDailySurplusSweep(
    TriggerDailySurplusSweepEvent event,
    Emitter<FinanceState> emit,
  ) async {
    final profileId = state.profile.id;
    final lockKey = '${identityHashCode(repository)}:$profileId';
    if (!_sweepingProfiles.add(lockKey)) return;

    try {
      final refDate = event.referenceDate ?? DateTime.now();
      final now = refDate.toLocal();
      final todayKey =
          '${now.year.toString().padLeft(4, '0')}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';

      await ProfilePreferencesStorage.load();
      if (ProfilePreferencesStorage.getLastPocketSweepDate(profileId) == todayKey) return;

      final cycleDay = _profileCycleDays[profileId] ?? ProfilePreferencesStorage.getBudgetCycleDay(profileId);
      final allowedWalletIds = _profileStsWallets[profileId] ?? ProfilePreferencesStorage.getSafeToSpendWallets(profileId);
      final result = await repository.executeDailySurplusSweep(
        profileId: profileId,
        referenceDate: refDate,
        cycleDay: cycleDay,
        allowedWalletIds: allowedWalletIds,
      );
      if (result.status == PocketSweepStatus.executed || result.status == PocketSweepStatus.alreadySweptToday) {
        await ProfilePreferencesStorage.setLastPocketSweepDate(profileId, todayKey);
      }
      if (result.status != PocketSweepStatus.executed || result.records.isEmpty) return;

      final summaries = result.records
          .map((r) => '${r.pocketName} (+Rp ${AppCurrency.formatIdrForInput(r.amount)})')
          .join(', ');
      final notifyUser = result.records.any((r) => r.reminderEnabled);
      try {
        final l10n = AppL10n.current;
        final title = l10n.pocketSweepNotifTitle;
        final body = l10n.pocketSweepNotifBody(summaries);
        if (notifyUser) {
          await LocalNotificationService.instance.showInstantReceipt(
            id: now.millisecondsSinceEpoch.remainder(1000000),
            title: title,
            body: body,
            category: 'pocket',
          );
        } else {
          await InAppNotificationStorage.addNotification(title: title, body: body, category: 'pocket');
        }
      } on Object catch (e, st) {
        developer.log('Pocket sweep notification failed post-commit', name: 'PocketBlocHandlers', error: e, stackTrace: st);
      }
    } on Object catch (e) {
      emit(state.copyWith(errorMessage: 'Gagal sweep sisa kuota harian: $e'));
    } finally {
      _sweepingProfiles.remove(lockKey);
    }
  }
}
