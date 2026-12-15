part of '../finance_event.dart';

class AddPocketEvent extends FinanceEvent {
  final String name;
  final String type;
  final double? targetAmount;
  final double initialAmount;
  final String colorHex;
  final String iconName;
  final DateTime? targetDate;
  final String? linkedWalletId;
  final String? notes;
  final String? imagePath;
  final bool autoSweepSurplus;
  final bool reminderEnabled;

  const AddPocketEvent({
    required this.name,
    required this.type,
    this.targetAmount,
    this.initialAmount = 0.0,
    required this.colorHex,
    required this.iconName,
    this.targetDate,
    this.linkedWalletId,
    this.notes,
    this.imagePath,
    this.autoSweepSurplus = false,
    this.reminderEnabled = true,
  });
}

class UpdatePocketEvent extends FinanceEvent {
  final String pocketId;
  final String name;
  final String type;
  final double? targetAmount;
  final String colorHex;
  final String iconName;
  final DateTime? targetDate;
  final String? linkedWalletId;
  final String? notes;
  final String? imagePath;
  final bool autoSweepSurplus;
  final bool reminderEnabled;

  const UpdatePocketEvent({
    required this.pocketId,
    required this.name,
    required this.type,
    this.targetAmount,
    required this.colorHex,
    required this.iconName,
    this.targetDate,
    this.linkedWalletId,
    this.notes,
    this.imagePath,
    this.autoSweepSurplus = false,
    this.reminderEnabled = true,
  });
}

class DeletePocketEvent extends FinanceEvent {
  final String pocketId;
  final Completer<String?>? onResult;

  const DeletePocketEvent(this.pocketId, {this.onResult});
}

class TransferPocketFundsEvent extends FinanceEvent {
  final String pocketId;
  final String walletId;
  final double amount;
  final bool isDepositToPocket;
  final String? notes;
  final Completer<String?>? onResult;

  const TransferPocketFundsEvent({
    required this.pocketId,
    required this.walletId,
    required this.amount,
    required this.isDepositToPocket,
    this.notes,
    this.onResult,
  });
}

class TriggerDailySurplusSweepEvent extends FinanceEvent {
  final DateTime? referenceDate;

  const TriggerDailySurplusSweepEvent({this.referenceDate});
}
