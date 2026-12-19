import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../bloc/finance/finance_bloc.dart';
import '../../bloc/finance/finance_event.dart';
import '../../core/formatters/app_currency.dart';
import '../../core/l10n/locale_notifier.dart';
import 'common/common_widgets.dart';
import 'smart_input_fallback_sheet.dart';
import 'transaction_modal.dart';

Future<void> runQuickVoiceCapture(BuildContext hostCtx) async {
  final state = hostCtx.read<FinanceBloc>().state;
  final result = await SmartInputFallbackSheet.showConfirm(
    hostCtx,
    profileId: state.profile.id,
    wallets: state.wallets,
    categories: state.categories,
    recentTransactions: state.transactions,
  );
  if (!hostCtx.mounted || result == null) return;
  final d = result.draft;
  if (result.openFullEditor) {
    TransactionModal.show(hostCtx, initialDraft: d);
    return;
  }
  if (d.amount == null || d.walletId == null || d.categoryId == null) return;
  if (d.type == 'transfer' && (d.destinationWalletId == null || d.destinationWalletId == d.walletId)) return;
  hostCtx.read<FinanceBloc>().add(AddTransactionEvent(
        walletId: d.walletId!,
        categoryId: d.categoryId!,
        amount: d.amount!,
        type: d.type,
        destinationWalletId: d.destinationWalletId,
        notes: d.notes,
        source: 'voice',
      ));
  final walletName = state.wallets.where((w) => w.id == d.walletId).map((w) => w.name).firstOrNull ?? '';
  final destName = d.destinationWalletId == null
      ? null
      : state.wallets.where((w) => w.id == d.destinationWalletId).map((w) => w.name).firstOrNull;
  final target = destName != null ? '$walletName → $destName' : walletName;
  AppSnackBar.showSuccess(hostCtx, AppL10n.of(hostCtx).voiceRecordedTitle, message: '${AppCurrency.of(hostCtx).format(d.amount!)} · $target');
}
