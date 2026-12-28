import 'dart:async';
import 'dart:developer' as developer;
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../data/database/app_database.dart';
import '../../core/formatters/app_currency.dart';
import '../../core/l10n/locale_notifier.dart';
import '../../core/native_bridge/notification_bridge.dart';
import '../../core/notifications/in_app_notification_storage.dart';
import '../../core/notifications/local_notification_service.dart';
import '../../core/notifications/spending_streak_notifier.dart';
import '../../core/services/streak_window_resolver.dart';
import '../../core/storage/daily_budget_snapshot_store.dart';
import '../../core/storage/pocket_image_storage.dart';
import '../../core/storage/profile_preferences_storage.dart';
import '../../data/repositories/finance_repository.dart';
import '../../domain/services/daily_pace_calculator.dart';
import '../../domain/services/safe_to_spend_service.dart';
import 'finance_event.dart';
import 'finance_state.dart';

part 'handlers/transaction_handlers.dart';
part 'handlers/subscription_handlers.dart';
part 'handlers/wallet_handlers.dart';
part 'handlers/pocket_handlers.dart';
part 'handlers/profile_handlers.dart';
part 'handlers/settings_handlers.dart';
part 'handlers/receivable_handlers.dart';
part 'handlers/window_handlers.dart';

class _WalletsUpdated extends FinanceEvent { final List<WalletEntry> wallets; const _WalletsUpdated(this.wallets); }
class _CategoriesUpdated extends FinanceEvent { final List<CategoryEntry> categories; const _CategoriesUpdated(this.categories); }
class _TransactionsUpdated extends FinanceEvent { final List<TransactionEntry> transactions; const _TransactionsUpdated(this.transactions); }
class _TransactionCountUpdated extends FinanceEvent { final int count; final int gen; const _TransactionCountUpdated(this.count, this.gen); }
class _StreakResolved extends FinanceEvent { final int streak; final int gen; const _StreakResolved(this.streak, this.gen); }
class _SubscriptionsUpdated extends FinanceEvent { final List<SubscriptionEntry> subscriptions; const _SubscriptionsUpdated(this.subscriptions); }
class _PocketsUpdated extends FinanceEvent { final List<PocketEntry> pockets; const _PocketsUpdated(this.pockets); }
class _ProfilesUpdated extends FinanceEvent { final List<ProfileEntry> profiles; const _ProfilesUpdated(this.profiles); }
class _ReceivablesUpdated extends FinanceEvent { final List<ReceivableEntry> receivables; const _ReceivablesUpdated(this.receivables); }
class _StreamFailed extends FinanceEvent { final String message; const _StreamFailed(this.message); }

class FinanceBloc extends Bloc<FinanceEvent, FinanceState> {
  static const int defaultWindowDays = 120;
  static DateTime computeWindowStart({DateTime? referenceDate, int days = defaultWindowDays}) {
    final now = (referenceDate ?? DateTime.now()).toLocal();
    return DateTime(now.year, now.month, now.day - days).toUtc();
  }

  final FinanceRepository repository;
  final Map<String, int> _profileCycleDays = {};
  final Map<String, Set<String>?> _profileStsWallets = {};
  int _streamGen = 0;
  String? _activeProfileId;
  DateTime? _activeWindowStart;
  StreamSubscription<List<WalletEntry>>? _walletsSubscription;
  StreamSubscription<List<CategoryEntry>>? _categoriesSubscription;
  StreamSubscription<List<TransactionEntry>>? _transactionsSubscription;
  StreamSubscription<List<SubscriptionEntry>>? _subscriptionsSubscription;
  StreamSubscription<List<PocketEntry>>? _pocketsSubscription;
  StreamSubscription<List<ProfileEntry>>? _profilesSubscription;
  StreamSubscription<List<ReceivableEntry>>? _receivablesSubscription;

  FinanceBloc({required this.repository}) : super(FinanceState()) {
    on<LoadFinanceData>(_onLoadFinanceData);
    on<AddTransactionEvent>(handleAddTransaction); on<TransferCrossProfileEvent>(handleTransferCrossProfile);
    on<UpdateTransactionEvent>(handleUpdateTransaction); on<DeleteTransactionEvent>(handleDeleteTransaction);
    on<AddSubscriptionEvent>(handleAddSubscription); on<UpdateSubscriptionEvent>(handleUpdateSubscription);
    on<DeleteSubscriptionEvent>(handleDeleteSubscription); on<MarkSubscriptionPaidEvent>(handleMarkSubscriptionPaid);
    on<UpdateWalletBalanceEvent>(handleUpdateWalletBalance); on<AddWalletEvent>(handleAddWallet);
    on<DeleteWalletEvent>(handleDeleteWallet); on<BindWalletToPackageEvent>(handleBindWalletToPackage);
    on<UnbindPackageEvent>(handleUnbindPackage); on<AddPocketEvent>(handleAddPocket);
    on<UpdatePocketEvent>(handleUpdatePocket); on<DeletePocketEvent>(handleDeletePocket);
    on<TransferPocketFundsEvent>(handleTransferPocketFunds); on<TriggerDailySurplusSweepEvent>(handleTriggerDailySurplusSweep);
    on<AddProfileEvent>(handleAddProfile); on<UpdateProfileEvent>(handleUpdateProfile);
    on<DeleteProfileEvent>(handleDeleteProfile); on<SetActiveProfileEvent>(handleSetActiveProfile);
    on<OnboardNewProfileEvent>(handleOnboardNewProfile); on<SetSafeToSpendWalletsEvent>(handleSetSafeToSpendWallets);
    on<SetBudgetCycleDayEvent>(handleSetBudgetCycleDay); on<ToggleBalanceVisibilityEvent>(handleToggleBalanceVisibility);
    on<AddCategoryEvent>(handleAddCategory); on<UpdateCategoryEvent>(handleUpdateCategory);
    on<DeleteCategoryEvent>(handleDeleteCategory); on<ClearProfileTransactionsEvent>(handleClearProfileTransactions);
    on<SetExchangeRateEvent>(handleSetExchangeRate); on<SyncExchangeRatesEvent>(handleSyncExchangeRates);
    on<SetHighRefreshRateEvent>(handleSetHighRefreshRate); on<ImportJsonBackupEvent>(handleImportJsonBackup);
    on<AddSplitTransactionEvent>(handleAddSplitTransaction); on<SettleReceivableEvent>(handleSettleReceivable);
    on<SettleReceivableBarterEvent>(handleSettleReceivableBarter); on<DeleteReceivableEvent>(handleDeleteReceivable);

    on<_WalletsUpdated>((event, emit) {
      final safeWallets = state.safeToSpendWalletIds?.intersection(event.wallets.map((w) => w.id).toSet());
      emit(state.copyWith(wallets: event.wallets, safeToSpendWalletIds: safeWallets, clearSafeToSpendWallets: safeWallets == null));
      scheduleWindowMetadataRefresh(state.transactions, _streamGen, checkNotifications: false);
    });
    on<_CategoriesUpdated>((event, emit) => emit(state.copyWith(categories: event.categories)));
    on<_TransactionsUpdated>((event, emit) {
      emit(state.copyWith(transactions: event.transactions, transactionsWindowStart: _activeWindowStart, clearResolvedCurrentStreak: true));
      scheduleWindowMetadataRefresh(event.transactions, _streamGen);
    });
    on<_TransactionCountUpdated>((event, emit) {
      if (event.gen == _streamGen && event.count != state.totalTransactionCount) emit(state.copyWith(totalTransactionCount: event.count));
    });
    on<_StreakResolved>((event, emit) {
      if (event.gen == _streamGen && event.streak != state.resolvedCurrentStreak) emit(state.copyWith(resolvedCurrentStreak: event.streak));
    });
    on<_SubscriptionsUpdated>((event, emit) {
      emit(state.copyWith(subscriptions: event.subscriptions));
      scheduleWindowMetadataRefresh(state.transactions, _streamGen, checkNotifications: false);
      unawaited(LocalNotificationService.instance.syncAllSubscriptionReminders(event.subscriptions)
          .catchError((Object e, StackTrace st) => developer.log('Reminder sync failed', name: 'FinanceBloc', error: e, stackTrace: st)));
    });
    on<_PocketsUpdated>((event, emit) => emit(state.copyWith(pockets: event.pockets)));
    on<_ReceivablesUpdated>((event, emit) {
      emit(state.copyWith(receivables: event.receivables));
      scheduleWindowMetadataRefresh(state.transactions, _streamGen, checkNotifications: false);
    });
    on<_StreamFailed>((event, emit) => emit(state.copyWith(errorMessage: event.message)));
    on<_ProfilesUpdated>((event, emit) async {
      final active = event.profiles.where((p) => p.isActive).firstOrNull ?? event.profiles.firstOrNull;
      if (active != null && active.id != state.activeProfile?.id) {
        await switchAndEmitProfile(active.id, event.profiles, active, emit);
      } else {
        emit(state.copyWith(profiles: event.profiles, activeProfile: active, clearActiveProfile: active == null));
      }
    });
  }

  void _reportStreamError(String source, Object error, StackTrace st, {int? gen}) {
    developer.log('Repository stream error ($source)', name: 'FinanceBloc', error: error, stackTrace: st);
    if (!isClosed && (gen == null || gen == _streamGen)) add(_StreamFailed('Gagal menyinkronkan $source: $error'));
  }

  StreamSubscription<List<T>> _listenScoped<T>(Stream<List<T>> stream, String label, int gen, FinanceEvent Function(List<T>) toEvent) =>
      stream.listen(
        (data) { if (!isClosed && gen == _streamGen) add(toEvent(data)); },
        onError: (Object e, StackTrace st) => _reportStreamError(label, e, st, gen: gen),
      );

  int _initStreamListeners([String? profileId]) {
    final gen = ++_streamGen;
    unawaited(_walletsSubscription?.cancel());
    unawaited(_transactionsSubscription?.cancel());
    unawaited(_subscriptionsSubscription?.cancel());
    unawaited(_pocketsSubscription?.cancel());
    unawaited(_receivablesSubscription?.cancel());
    _activeProfileId = profileId;
    final windowStart = computeWindowStart();
    _activeWindowStart = windowStart;
    _walletsSubscription = _listenScoped(repository.watchWallets(profileId: profileId), 'rekening', gen, _WalletsUpdated.new);
    _transactionsSubscription = _listenScoped(repository.watchTransactionsSince(profileId: profileId, startInclusive: windowStart), 'transaksi', gen, _TransactionsUpdated.new);
    _subscriptionsSubscription = _listenScoped(repository.watchActiveSubscriptions(profileId: profileId), 'langganan', gen, _SubscriptionsUpdated.new);
    _pocketsSubscription = _listenScoped(repository.watchPockets(profileId: profileId), 'kantong', gen, _PocketsUpdated.new);
    _receivablesSubscription = _listenScoped(repository.watchReceivables(profileId: profileId), 'piutang', gen, _ReceivablesUpdated.new);
    _categoriesSubscription ??= repository.watchCategories().listen(
      (c) { if (!isClosed) add(_CategoriesUpdated(c)); },
      onError: (Object e, StackTrace st) => _reportStreamError('kategori', e, st),
    );
    _profilesSubscription ??= repository.watchProfiles().listen(
      (pr) { if (!isClosed) add(_ProfilesUpdated(pr)); },
      onError: (Object e, StackTrace st) => _reportStreamError('profil', e, st),
    );
    return gen;
  }

  Future<void> _onLoadFinanceData(LoadFinanceData event, Emitter<FinanceState> emit) async {
    emit(state.copyWith(status: FinanceStatus.loading, clearErrorMessage: true));
    try {
      await Future.wait([ProfilePreferencesStorage.load(), DailyBudgetSnapshotStore.load()]);
      _profileCycleDays..clear()..addAll(ProfilePreferencesStorage.getAllBudgetCycleDays());
      _profileStsWallets..clear()..addAll(ProfilePreferencesStorage.getAllSafeToSpendWallets());

      final profiles = await repository.getProfiles();
      final activeProfile = profiles.where((p) => p.isActive).firstOrNull ?? profiles.firstOrNull;
      final pId = activeProfile?.id ?? 'default_profile_1';
      _initStreamListeners(pId);
      final windowStart = _activeWindowStart ?? computeWindowStart();
      final results = await Future.wait<Object>([
        repository.getWallets(profileId: pId), repository.getCategories(), repository.getSubscriptions(profileId: pId),
        repository.getTransactionsSince(profileId: pId, startInclusive: windowStart), repository.getPockets(profileId: pId),
        repository.getReceivables(profileId: pId), repository.countActiveTransactions(profileId: pId),
      ]);
      final stsWallets = _profileStsWallets[pId];
      emit(state.copyWith(
        status: FinanceStatus.success, wallets: results[0] as List<WalletEntry>, categories: results[1] as List<CategoryEntry>,
        subscriptions: results[2] as List<SubscriptionEntry>, transactions: results[3] as List<TransactionEntry>,
        pockets: results[4] as List<PocketEntry>, receivables: results[5] as List<ReceivableEntry>,
        totalTransactionCount: results[6] as int, transactionsWindowStart: windowStart, profiles: profiles,
        activeProfile: activeProfile, clearActiveProfile: activeProfile == null, budgetCycleDay: _profileCycleDays[pId] ?? 1,
        safeToSpendWalletIds: stsWallets, clearSafeToSpendWallets: stsWallets == null,
        isBalanceHidden: ProfilePreferencesStorage.getIsBalanceHidden(), clearErrorMessage: true,
      ));
    } on Object catch (e) {
      emit(state.copyWith(status: FinanceStatus.failure, errorMessage: e.toString()));
    }
  }

  @override
  Future<void> close() async {
    _streamGen++;
    final subs = [_walletsSubscription, _categoriesSubscription, _transactionsSubscription, _subscriptionsSubscription, _pocketsSubscription, _profilesSubscription, _receivablesSubscription];
    await Future.wait([for (final sub in subs) if (sub != null) sub.cancel()]);
    return super.close();
  }
}
