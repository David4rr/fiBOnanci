part of '../finance_event.dart';

class AddSplitTransactionEvent extends FinanceEvent {
  final String walletId;
  final String categoryId;
  final double amount;
  final List<SplitShareDraft> shares;
  final String? notes;
  final DateTime? transactionDate;

  const AddSplitTransactionEvent({
    required this.walletId,
    required this.categoryId,
    required this.amount,
    required this.shares,
    this.notes,
    this.transactionDate,
  });
}

class SettleReceivableEvent extends FinanceEvent {
  final String receivableId;
  final String targetWalletId;

  const SettleReceivableEvent({
    required this.receivableId,
    required this.targetWalletId,
  });
}

class SettleReceivableBarterEvent extends FinanceEvent {
  final String receivableId;
  final String? categoryId;
  final String? note;

  const SettleReceivableBarterEvent({
    required this.receivableId,
    this.categoryId,
    this.note,
  });
}

class DeleteReceivableEvent extends FinanceEvent {
  final String receivableId;

  const DeleteReceivableEvent(this.receivableId);
}
