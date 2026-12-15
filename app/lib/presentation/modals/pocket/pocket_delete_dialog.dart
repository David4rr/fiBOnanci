import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../bloc/finance/finance_bloc.dart';
import '../../../bloc/finance/finance_event.dart';
import '../../../core/l10n/locale_notifier.dart';
import '../../../data/database/app_database.dart';
import '../../widgets/common/common_widgets.dart';

Future<void> executeDeletePocket(BuildContext context, PocketEntry pocket) async {
  final bloc = context.read<FinanceBloc>();
  final navigator = Navigator.of(context);
  final parentContext = navigator.context;
  final l10n = AppL10n.of(context);
  final isEn = l10n.localeName.startsWith('en');
  final hasBalance = pocket.currentAmount.isFinite && pocket.currentAmount > 0;
  final deletedTitle = l10n.pocketDeletedTitle;
  final failTitle = isEn ? 'Delete Failed' : 'Gagal Menghapus';
  final successMsg = hasBalance
      ? (isEn
          ? 'Pocket "${pocket.name}" deleted and balance refunded to your account.'
          : 'Kantong "${pocket.name}" dihapus & saldo dikembalikan ke rekening.')
      : (isEn ? 'Pocket "${pocket.name}" deleted.' : 'Kantong "${pocket.name}" berhasil dihapus.');
  final tag = isEn ? 'DELETE' : 'HAPUS';

  final ack = Completer<String?>();
  bloc.add(DeletePocketEvent(pocket.id, onResult: ack));
  final error = await ack.future;
  if (error != null) {
    if (context.mounted) {
      AppSnackBar.showError(context, failTitle, message: error, tag: tag);
    }
    return;
  }
  if (navigator.canPop()) navigator.pop();
  if (parentContext.mounted) {
    AppSnackBar.showError(parentContext, deletedTitle, message: successMsg, tag: tag);
  }
}

Future<void> showPocketDeleteDialog(BuildContext context, PocketEntry pocket) async {
  final l10n = AppL10n.of(context);
  final isEn = l10n.localeName.startsWith('en');
  final hasBalance = pocket.currentAmount.isFinite && pocket.currentAmount > 0;
  final content = hasBalance
      ? (isEn
          ? 'Delete "${pocket.name}"? Its remaining balance will be refunded to your active account.'
          : 'Hapus kantong "${pocket.name}"? Sisa saldo akan dikembalikan ke rekening aktif pada profil ini.')
      : (isEn
          ? 'Delete "${pocket.name}"? This action cannot be undone directly.'
          : 'Hapus kantong "${pocket.name}"? Tindakan ini akan menonaktifkan kantong.');

  final confirmed = await AppConfirmationDialog.show(
    context,
    title: '${l10n.pocketDeleteLabel}?',
    content: content,
    confirmText: l10n.txDeleteConfirm,
    cancelText: l10n.catCancelBtn,
  );
  if (confirmed != true || !context.mounted) return;
  await executeDeletePocket(context, pocket);
}
