import 'dart:async';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../data/database/app_database.dart';
import '../../core/formatters/app_currency.dart';
import '../../core/l10n/locale_notifier.dart';
import '../../core/native_bridge/notification_bridge.dart';
import '../../core/notifications/in_app_notification_storage.dart';
import '../../core/notifications/local_notification_service.dart';
import '../../core/notifications/spending_streak_notifier.dart';
import '../../core/storage/pocket_image_storage.dart';
import '../../core/storage/profile_preferences_storage.dart';
import '../../data/repositories/finance_repository.dart';
import '../../domain/services/pocket_surplus_sweep_service.dart';
import '../../domain/services/safe_to_spend_service.dart';
import 'finance_event.dart';
import 'finance_state.dart';

part 'handlers/transaction_handlers.dart';
part 'handlers/subscription_handlers.dart';
part 'handlers/wallet_handlers.dart';
part 'handlers/pocket_handlers.dart';
part 'handlers/profile_handlers.dart';
part 'handlers/settings_handlers.dart';

class _WalletsUpdated extends FinanceEvent { final List<WalletEntry> wallets; const _WalletsUpdated(this.wallets); }
class _CategoriesUpdated extends FinanceEvent { final List<CategoryEntry> categories; const _CategoriesUpdated(this.categories); }
class _TransactionsUpdated extends FinanceEvent { final List<TransactionEntry> transactions; const _TransactionsUpdated(this.transactions); }
class _SubscriptionsUpdated extends FinanceEvent { final List<SubscriptionEntry> subscriptions; const _SubscriptionsUpdated(this.subscriptions); }
class _PocketsUpdated extends FinanceEvent { final List<PocketEntry> pockets; const _PocketsUpdated(this.pockets); }
class _ProfilesUpdated extends FinanceEvent { final List<ProfileEntry> profiles; const _ProfilesUpdated(this.profiles); }

class FinanceBloc extends Bloc<FinanceEvent, FinanceState> {
  final FinanceRepository repository;
  final Map<String, int> _profileCycleDays = {};
  final Map<String, Set<String>?> _profileStsWallets = {};
  StreamSubscription? _walletsSubscription, _categoriesSubscription, _transactionsSubscription;
  StreamSubscription? _subscriptionsSubscription, _pocketsSubscription, _profilesSubscription;

  FinanceBloc({required this.repository}) : super(FinanceState()) {
    on<LoadFinanceData>(_onLoadFinanceData);
    on<AddTransactionEvent>(handleAddTransaction);
    on<TransferCrossProfileEvent>(handleTransferCrossProfile);
    on<UpdateTransactionEvent>(handleUpdateTransaction);
    on<DeleteTransactionEvent>(handleDeleteTransaction);
    on<AddSubscriptionEvent>(handleAddSubscription);
    on<UpdateSubscriptionEvent>(handleUpdateSubscription);
    on<DeleteSubscriptionEvent>(handleDeleteSubscription);
    on<MarkSubscriptionPaidEvent>(handleMarkSubscriptionPaid);
    on<UpdateWalletBalanceEvent>(handleUpdateWalletBalance);
    on<AddWalletEvent>(handleAddWallet);
    on<DeleteWalletEvent>(handleDeleteWallet);
    on<BindWalletToPackageEvent>(handleBindWalletToPackage);
    on<UnbindPackageEvent>(handleUnbindPackage);
    on<AddPocketEvent>(handleAddPocket);
    on<UpdatePocketEvent>(handleUpdatePocket);
    on<DeletePocketEvent>(handleDeletePocket);
    on<TransferPocketFundsEvent>(handleTransferPocketFunds);
    on<TriggerDailySurplusSweepEvent>(handleTriggerDailySurplusSweep);
    on<AddProfileEvent>(handleAddProfile);
    on<UpdateProfileEvent>(handleUpdateProfile);
    on<DeleteProfileEvent>(handleDeleteProfile);
    on<SetActiveProfileEvent>(handleSetActiveProfile);
    on<OnboardNewProfileEvent>(handleOnboardNewProfile);
    on<SetSafeToSpendWalletsEvent>(handleSetSafeToSpendWallets);
    on<SetBudgetCycleDayEvent>(handleSetBudgetCycleDay);
    on<ToggleBalanceVisibilityEvent>(handleToggleBalanceVisibility);
    on<AddCategoryEvent>(handleAddCategory);
    on<UpdateCategoryEvent>(handleUpdateCategory);
    on<DeleteCategoryEvent>(handleDeleteCategory);
    on<ClearProfileTransactionsEvent>(handleClearProfileTransactions);
    on<SetExchangeRateEvent>(handleSetExchangeRate);
    on<SyncExchangeRatesEvent>(handleSyncExchangeRates);
    on<SetHighRefreshRateEvent>(handleSetHighRefreshRate);
    on<ImportJsonBackupEvent>(handleImportJsonBackup);

    on<_WalletsUpdated>((event, emit) {
      Set<String>? safeWallets = state.safeToSpendWalletIds;
      if (safeWallets != null) {
        safeWallets = safeWallets.intersection(event.wallets.map((w) => w.id).toSet());
      }
      final metrics = SafeToSpendService.calculate(
        wallets: event.wallets,
        subscriptions: state.subscriptions,
        selectedWalletIds: safeWallets,
        cycleDay: state.budgetCycleDay,
      );
      emit(state.copyWith(wallets: event.wallets, safeToSpendWalletIds: safeWallets, metrics: metrics));
    });
    on<_CategoriesUpdated>((event, emit) => emit(state.copyWith(categories: event.categories)));
    on<_TransactionsUpdated>((event, emit) {
      emit(state.copyWith(transactions: event.transactions));
      SpendingStreakNotifier.checkAndNotify(transactions: event.transactions, dailySafePace: state.metrics.safeToSpendDaily);
    });
    on<_SubscriptionsUpdated>((event, emit) {
      final metrics = SafeToSpendService.calculate(
        wallets: state.wallets,
        subscriptions: event.subscriptions,
        selectedWalletIds: state.safeToSpendWalletIds,
        cycleDay: state.budgetCycleDay,
      );
      emit(state.copyWith(subscriptions: event.subscriptions, metrics: metrics));
      LocalNotificationService.instance.syncAllSubscriptionReminders(event.subscriptions);
    });
    on<_PocketsUpdated>((event, emit) => emit(state.copyWith(pockets: event.pockets)));
    on<_ProfilesUpdated>((event, emit) {
      final active = event.profiles.where((p) => p.isActive).firstOrNull ?? event.profiles.firstOrNull;
      final prevId = state.activeProfile?.id;
      emit(state.copyWith(profiles: event.profiles, activeProfile: active));
      if (active != null && active.id != prevId) _initStreamListeners(active.id);
    });

    _initStreamListeners();
  }

  void _initStreamListeners([String? profileId]) {
    _walletsSubscription?.cancel();
    _transactionsSubscription?.cancel();
    _subscriptionsSubscription?.cancel();
    _pocketsSubscription?.cancel();

    _walletsSubscription = repository.watchWallets(profileId: profileId).listen((w) => add(_WalletsUpdated(w)));
    _categoriesSubscription ??= repository.watchCategories().listen((c) => add(_CategoriesUpdated(c)));
    _transactionsSubscription = repository.watchRecentTransactions(profileId: profileId, limit: 5000).listen((t) => add(_TransactionsUpdated(t)));
    _subscriptionsSubscription = repository.watchActiveSubscriptions(profileId: profileId).listen((s) => add(_SubscriptionsUpdated(s)));
    _pocketsSubscription = repository.watchPockets(profileId: profileId).listen((p) => add(_PocketsUpdated(p)));
    _profilesSubscription ??= repository.watchProfiles().listen((pr) => add(_ProfilesUpdated(pr)));
  }

  Future<void> _onLoadFinanceData(LoadFinanceData event, Emitter<FinanceState> emit) async {
    emit(state.copyWith(status: FinanceStatus.loading));
    try {
      await ProfilePreferencesStorage.load();
      _profileCycleDays.addAll(ProfilePreferencesStorage.getAllBudgetCycleDays());
      _profileStsWallets.addAll(ProfilePreferencesStorage.getAllSafeToSpendWallets());

      final profiles = await repository.getProfiles();
      final activeProfile = profiles.where((p) => p.isActive).firstOrNull ?? profiles.firstOrNull;
      final pId = activeProfile?.id ?? 'default_profile_1';
      _initStreamListeners(pId);
      final wallets = await repository.getWallets(profileId: pId);
      final categories = await repository.getCategories();
      final subscriptions = await repository.getSubscriptions(profileId: pId);
      final transactions = await repository.getTransactions(profileId: pId, limit: 5000);
      final pockets = await repository.getPockets(profileId: pId);

      final cycleDay = _profileCycleDays[pId] ?? 1;
      final stsWallets = _profileStsWallets[pId];

      final metrics = SafeToSpendService.calculate(
        wallets: wallets,
        subscriptions: subscriptions,
        selectedWalletIds: stsWallets,
        cycleDay: cycleDay,
      );

      emit(state.copyWith(
        status: FinanceStatus.success,
        wallets: wallets,
        categories: categories,
        subscriptions: subscriptions,
        transactions: transactions,
        pockets: pockets,
        profiles: profiles,
        activeProfile: activeProfile,
        budgetCycleDay: cycleDay,
        safeToSpendWalletIds: stsWallets,
        clearSafeToSpendWallets: stsWallets == null,
        isBalanceHidden: ProfilePreferencesStorage.getIsBalanceHidden(),
        metrics: metrics,
      ));
    } catch (e) {
      emit(state.copyWith(status: FinanceStatus.failure, errorMessage: e.toString()));
    }
  }

  @override
  Future<void> close() {
    _walletsSubscription?.cancel();
    _categoriesSubscription?.cancel();
    _transactionsSubscription?.cancel();
    _subscriptionsSubscription?.cancel();
    _pocketsSubscription?.cancel();
    _profilesSubscription?.cancel();
    return super.close();
  }
}
