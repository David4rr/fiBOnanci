part of '../finance_bloc.dart';

extension ReceivableBlocHandlers on FinanceBloc {
  Future<void> handleAddSplitTransaction(AddSplitTransactionEvent event, Emitter<FinanceState> emit) async {
    try {
      await repository.addSplitTransaction(
        walletId: event.walletId,
        categoryId: event.categoryId,
        amount: event.amount,
        shares: event.shares,
        notes: event.notes,
        transactionDate: event.transactionDate,
        profileId: state.profile.id,
      );
    } catch (e) {
      emit(state.copyWith(errorMessage: 'Gagal menyimpan split bill: $e'));
    }
  }

  Future<void> handleSettleReceivable(SettleReceivableEvent event, Emitter<FinanceState> emit) async {
    try {
      await repository.settleReceivable(
        receivableId: event.receivableId,
        targetWalletId: event.targetWalletId,
      );
    } catch (e) {
      emit(state.copyWith(errorMessage: 'Gagal melunasi piutang: $e'));
    }
  }

  Future<void> handleSettleReceivableBarter(SettleReceivableBarterEvent event, Emitter<FinanceState> emit) async {
    try {
      await repository.settleReceivableBarter(
        receivableId: event.receivableId,
        categoryId: event.categoryId,
        note: event.note,
      );
    } catch (e) {
      emit(state.copyWith(errorMessage: 'Gagal memproses impas piutang: $e'));
    }
  }

  Future<void> handleDeleteReceivable(DeleteReceivableEvent event, Emitter<FinanceState> emit) async {
    try {
      await repository.deleteReceivable(event.receivableId);
    } catch (e) {
      emit(state.copyWith(errorMessage: 'Gagal menghapus piutang: $e'));
    }
  }
}
