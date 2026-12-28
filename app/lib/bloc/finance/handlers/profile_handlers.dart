part of '../finance_bloc.dart';

extension ProfileBlocHandlers on FinanceBloc {
  Future<void> handleAddProfile(AddProfileEvent event, Emitter<FinanceState> emit) async {
    try {
      await repository.addProfile(
        username: event.username,
        fullName: event.fullName,
        email: event.email,
        phone: event.phone,
        avatarPath: event.avatarPath,
        occupation: event.occupation,
        bio: event.bio,
        currency: event.currency,
        monthlyIncomeTarget: event.monthlyIncomeTarget,
        setActive: event.setActive,
      );
    } catch (e) {
      emit(state.copyWith(errorMessage: 'Gagal menambah profil: $e'));
    }
  }

  Future<void> handleUpdateProfile(UpdateProfileEvent event, Emitter<FinanceState> emit) async {
    try {
      final pId = (event.profileId.isNotEmpty && event.profileId != 'default_fallback')
          ? event.profileId
          : (state.activeProfile?.id ?? 'default_profile_1');
      await repository.updateProfile(
        profileId: pId,
        username: event.username,
        fullName: event.fullName,
        email: event.email,
        phone: event.phone,
        avatarPath: event.avatarPath,
        occupation: event.occupation,
        bio: event.bio,
        currency: event.currency,
        monthlyIncomeTarget: event.monthlyIncomeTarget,
      );
    } catch (e) {
      emit(state.copyWith(errorMessage: 'Gagal memperbarui profil: $e'));
    }
  }

  Future<void> switchAndEmitProfile(
    String pId,
    List<ProfileEntry> profiles,
    ProfileEntry? active,
    Emitter<FinanceState> emit,
  ) async {
    final gen = _initStreamListeners(pId);
    final windowStart = _activeWindowStart ?? FinanceBloc.computeWindowStart();
    final snap = await Future.wait<Object>([
      repository.getWallets(profileId: pId),
      repository.getTransactionsSince(profileId: pId, startInclusive: windowStart),
      repository.getSubscriptions(profileId: pId),
      repository.getPockets(profileId: pId),
      repository.getReceivables(profileId: pId),
      repository.countActiveTransactions(profileId: pId),
    ]);
    if (emit.isDone || gen != _streamGen) return;
    final wallets = snap[0] as List<WalletEntry>;
    final transactions = snap[1] as List<TransactionEntry>;
    final subscriptions = snap[2] as List<SubscriptionEntry>;
    final pockets = snap[3] as List<PocketEntry>;
    final receivables = snap[4] as List<ReceivableEntry>;
    final totalCount = snap[5] as int;
    final cycleDay = _profileCycleDays[pId] ?? ProfilePreferencesStorage.getBudgetCycleDay(pId);
    final stsWallets = _profileStsWallets[pId] ?? ProfilePreferencesStorage.getSafeToSpendWallets(pId);
    final metrics = SafeToSpendService.calculate(wallets: wallets, subscriptions: subscriptions, selectedWalletIds: stsWallets, cycleDay: cycleDay);
    emit(state.copyWith(
      activeProfile: active, clearActiveProfile: active == null, profiles: profiles, wallets: wallets,
      transactions: transactions, totalTransactionCount: totalCount, transactionsWindowStart: windowStart,
      subscriptions: subscriptions, pockets: pockets, receivables: receivables,
      budgetCycleDay: cycleDay, safeToSpendWalletIds: stsWallets, clearSafeToSpendWallets: stsWallets == null, metrics: metrics,
    ));
  }

  Future<void> handleDeleteProfile(DeleteProfileEvent event, Emitter<FinanceState> emit) async {
    try {
      _profileCycleDays.remove(event.profileId);
      _profileStsWallets.remove(event.profileId);
      await ProfilePreferencesStorage.removeProfile(event.profileId);
      await DailyBudgetSnapshotStore.removeProfile(event.profileId);
      await repository.deleteProfile(event.profileId);
      final profiles = await repository.getProfiles();
      final active = profiles.where((p) => p.isActive).firstOrNull ?? profiles.firstOrNull;
      await switchAndEmitProfile(active?.id ?? 'default_profile_1', profiles, active, emit);
    } catch (e) {
      emit(state.copyWith(errorMessage: 'Gagal menghapus profil: $e'));
    }
  }

  Future<void> handleSetActiveProfile(SetActiveProfileEvent event, Emitter<FinanceState> emit) async {
    try {
      await repository.setActiveProfile(event.profileId);
      final profiles = await repository.getProfiles();
      final active = profiles.where((p) => p.id == event.profileId).firstOrNull ?? state.activeProfile;
      await switchAndEmitProfile(event.profileId, profiles, active, emit);
    } catch (e) {
      emit(state.copyWith(errorMessage: 'Gagal mengganti profil aktif: $e'));
    }
  }

  Future<void> handleOnboardNewProfile(
    OnboardNewProfileEvent event,
    Emitter<FinanceState> emit,
  ) async {
    try {
      final newProfileId = await repository.addProfile(
        username: event.username,
        fullName: event.fullName,
        occupation: event.occupation,
        monthlyIncomeTarget: event.monthlyIncomeTarget,
        avatarPath: event.avatarPath,
        currency: event.currency,
        setActive: true,
      );
      await repository.addWallet(
        name: event.walletName,
        type: event.walletType,
        initialBalance: event.initialBalance,
        colorHex: event.colorHex,
        iconName: event.iconName,
        profileId: newProfileId,
        createInitialTransaction: event.createInitialTransaction,
      );
      _initStreamListeners(newProfileId);
      final windowStart = _activeWindowStart ?? FinanceBloc.computeWindowStart();
      final profiles = await repository.getProfiles();
      final active = profiles.where((p) => p.id == newProfileId).firstOrNull;
      final wallets = await repository.getWallets(profileId: newProfileId);
      final transactions = await repository.getTransactionsSince(profileId: newProfileId, startInclusive: windowStart);
      final totalCount = await repository.countActiveTransactions(profileId: newProfileId);
      final subscriptions = await repository.getSubscriptions(profileId: newProfileId);
      final pockets = await repository.getPockets(profileId: newProfileId);
      final receivables = await repository.getReceivables(profileId: newProfileId);
      final metrics = SafeToSpendService.calculate(wallets: wallets, subscriptions: subscriptions);
      emit(state.copyWith(
        activeProfile: active,
        profiles: profiles,
        wallets: wallets,
        transactions: transactions,
        totalTransactionCount: totalCount,
        transactionsWindowStart: windowStart,
        subscriptions: subscriptions,
        pockets: pockets,
        receivables: receivables,
        budgetCycleDay: 1,
        clearSafeToSpendWallets: true,
        metrics: metrics,
      ));
    } catch (e) {
      emit(state.copyWith(errorMessage: 'Gagal membuat profil baru: $e'));
    }
  }
}
