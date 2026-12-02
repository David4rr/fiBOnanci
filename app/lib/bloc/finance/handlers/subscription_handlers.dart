part of '../finance_bloc.dart';

extension SubscriptionBlocHandlers on FinanceBloc {
  Future<void> handleAddSubscription(AddSubscriptionEvent event, Emitter<FinanceState> emit) async {
    try {
      await repository.addSubscription(
        title: event.title,
        cost: event.cost,
        dueDay: event.dueDay,
        nextDueDate: event.nextDueDate,
        walletId: event.walletId,
        categoryId: event.categoryId,
        autoDeduct: event.autoDeduct,
        billingCycle: event.billingCycle,
        isInstallment: event.isInstallment,
        totalCycles: event.totalCycles,
        deadlineDate: event.deadlineDate,
        profileId: state.profile.id,
      );
    } catch (e) {
      emit(state.copyWith(errorMessage: 'Gagal menambah langganan: $e'));
    }
  }

  Future<void> handleUpdateSubscription(UpdateSubscriptionEvent event, Emitter<FinanceState> emit) async {
    try {
      await repository.updateSubscription(
        subscriptionId: event.subscriptionId,
        title: event.title,
        cost: event.cost,
        dueDay: event.dueDay,
        nextDueDate: event.nextDueDate,
        walletId: event.walletId,
        categoryId: event.categoryId,
        autoDeduct: event.autoDeduct,
        billingCycle: event.billingCycle,
        status: event.status,
        isInstallment: event.isInstallment,
        totalCycles: event.totalCycles,
        paidCycles: event.paidCycles,
        deadlineDate: event.deadlineDate,
      );
    } catch (e) {
      emit(state.copyWith(errorMessage: 'Gagal update langganan: $e'));
    }
  }

  Future<void> handleDeleteSubscription(DeleteSubscriptionEvent event, Emitter<FinanceState> emit) async {
    try {
      await LocalNotificationService.instance.cancelSubscriptionReminders(event.subscriptionId);
      await repository.deleteSubscription(event.subscriptionId);
    } catch (e) {
      emit(state.copyWith(errorMessage: 'Gagal hapus langganan: $e'));
    }
  }

  Future<void> handleMarkSubscriptionPaid(MarkSubscriptionPaidEvent event, Emitter<FinanceState> emit) async {
    try {
      await repository.markSubscriptionAsPaid(event.subscriptionId, actualAmount: event.actualAmount, existingTransactionId: event.existingTransactionId);
    } catch (e) {
      emit(state.copyWith(errorMessage: 'Gagal menandai lunas: $e'));
    }
  }
}
