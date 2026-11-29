import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:intl/intl.dart';

import '../../bloc/finance/finance_bloc.dart';
import '../../bloc/finance/finance_event.dart';
import '../../core/l10n/locale_notifier.dart';
import '../../data/database/app_database.dart';
import '../theme/app_colors.dart';
import '../theme/app_typography.dart';
import 'common/common_widgets.dart';

class TransactionDetailComponents {
  static Widget buildWalletDropdown({
    required List<WalletEntry> wallets,
    required String? selectedId,
    required ValueChanged<String?> onChanged,
  }) {
    final fmt = NumberFormat.compactSimpleCurrency(locale: 'id_ID');
    return AppDropdownField<String>(
      value: selectedId,
      hintText: '',
      borderColor: AppColors.neoChartreuse.withValues(alpha: 0.6),
      onChanged: onChanged,
      options: wallets.map((w) {
        final dotColor = Color(int.parse(w.colorHex.replaceFirst('#', '0xFF')));
        return AppDropdownOption<String>(
          value: w.id,
          label: '${w.name} • ${fmt.format(w.balance)}',
          accentColor: dotColor,
          leading: Container(width: 12, height: 12, decoration: BoxDecoration(color: dotColor, shape: BoxShape.circle)),
        );
      }).toList(),
    );
  }

  static Widget buildActionButtons({
    required BuildContext context,
    required VoidCallback onSave,
    VoidCallback? onCancel,
  }) {
    final l10n = AppL10n.of(context);
    return Row(
      children: [
        Expanded(
          flex: 1,
          child: SizedBox(
            height: 52,
            child: OutlinedButton(
              style: OutlinedButton.styleFrom(side: BorderSide(color: AppColors.canvasBorder), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16))),
              onPressed: onCancel ?? () => Navigator.pop(context),
              child: Text(l10n.txCancel, style: AppTypography.listTitle.copyWith(color: AppColors.textMuted, fontWeight: FontWeight.w600)),
            ),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          flex: 2,
          child: SizedBox(
            height: 52,
            child: ElevatedButton(
              style: ElevatedButton.styleFrom(backgroundColor: AppColors.neoChartreuse, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)), elevation: 0),
              onPressed: onSave,
              child: Text(l10n.txSaveChanges, style: AppTypography.listTitle.copyWith(color: AppColors.textDarkPrimary, fontWeight: FontWeight.w800)),
            ),
          ),
        ),
      ],
    );
  }
  static void executeDelete(BuildContext context, String transactionId, {VoidCallback? onDeleted}) {
    final l10n = AppL10n.of(context);
    context.read<FinanceBloc>().add(DeleteTransactionEvent(transactionId));
    if (onDeleted != null) {
      onDeleted();
    } else {
      Navigator.pop(context);
    }
    AppSnackBar.showError(
      context,
      l10n.txDeletedSnackTitle,
      message: l10n.txDeletedSnackMsg,
      tag: l10n.txDeleteConfirm.toUpperCase(),
    );
  }

  static void showDeleteDialog(BuildContext context, String transactionId, {VoidCallback? onDeleted}) {
    final l10n = AppL10n.of(context);
    AppConfirmationDialog.show(
      context,
      title: l10n.txDeleteDialogTitle,
      content: l10n.txDeleteDialogContent,
      confirmText: l10n.txDeleteConfirm,
      confirmColor: AppColors.neoCoral,
      onConfirm: () => executeDelete(context, transactionId, onDeleted: onDeleted),
    );
  }
}
