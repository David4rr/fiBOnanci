import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';
import '../../../bloc/finance/finance_bloc.dart';
import '../../../bloc/finance/finance_event.dart';
import '../../../bloc/finance/finance_state.dart';
import '../../../core/formatters/app_currency.dart';
import '../../../core/l10n/locale_notifier.dart';
import '../../../data/database/app_database.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_typography.dart';
import '../../widgets/common/common_widgets.dart';

class PocketTransferForm extends StatefulWidget {
  final PocketEntry pocket;
  final bool isDeposit;
  final VoidCallback onSuccess;

  const PocketTransferForm({super.key, required this.pocket, required this.isDeposit, required this.onSuccess});

  @override
  State<PocketTransferForm> createState() => _PocketTransferFormState();
}

class _PocketTransferFormState extends State<PocketTransferForm> {
  final _amountController = TextEditingController();
  String? _selectedWalletId, _errorMessage;
  bool _isSubmitting = false;
  NumberFormat get _currencyFormatter => AppCurrency.of(context);

  @override
  void didUpdateWidget(PocketTransferForm oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.isDeposit != widget.isDeposit || oldWidget.pocket.id != widget.pocket.id) {
      _amountController.clear();
      _errorMessage = null;
      _selectedWalletId = null;
      _isSubmitting = false;
    }
  }

  @override
  void dispose() { _amountController.dispose(); super.dispose(); }

  Future<void> _submit(PocketEntry pocket, List<WalletEntry> activeWallets, String? effectiveWalletId) async {
    if (_isSubmitting) return;
    final l10n = AppL10n.of(context);
    final fmt = AppCurrency.read(context);
    final amount = AppCurrency.parseInputOf(context, _amountController.text);
    if (!amount.isFinite || amount <= 0) {
      return setState(() => _errorMessage = l10n.pocketErrAmountZero(fmt.format(0)));
    }
    if (effectiveWalletId == null) return setState(() => _errorMessage = l10n.pocketErrSelectWallet);
    final selectedWallet = activeWallets.where((w) => w.id == effectiveWalletId).firstOrNull;
    if (selectedWallet == null) return setState(() => _errorMessage = l10n.pocketErrInvalidWallet);
    if (widget.isDeposit && (!selectedWallet.balance.isFinite || amount > selectedWallet.balance)) {
      return setState(() => _errorMessage = l10n.pocketErrWalletInsufficient(selectedWallet.name, fmt.format(selectedWallet.balance)));
    }
    if (!widget.isDeposit && (!pocket.currentAmount.isFinite || amount > pocket.currentAmount)) {
      return setState(() => _errorMessage = l10n.pocketErrPocketInsufficient(fmt.format(pocket.currentAmount)));
    }

    setState(() { _isSubmitting = true; _errorMessage = null; });
    final ack = Completer<String?>();
    context.read<FinanceBloc>().add(TransferPocketFundsEvent(
      pocketId: pocket.id, walletId: effectiveWalletId, amount: amount,
      isDepositToPocket: widget.isDeposit, onResult: ack,
    ));
    final error = await ack.future;
    if (!mounted) return;
    if (error != null) {
      setState(() { _isSubmitting = false; _errorMessage = error; });
      return;
    }
    _amountController.clear();
    setState(() { _isSubmitting = false; _errorMessage = null; });
    widget.onSuccess();
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<FinanceBloc, FinanceState>(
      builder: (context, state) {
        final pocket = state.pockets.firstWhere((p) => p.id == widget.pocket.id, orElse: () => widget.pocket);
        final activeWallets = state.wallets.where((w) => !w.isDeleted && w.balance.isFinite).toList();
        final linked = pocket.linkedWalletId;
        final defaultId = (linked != null && activeWallets.any((w) => w.id == linked))
            ? linked
            : (activeWallets.isNotEmpty ? activeWallets.first.id : null);
        final effectiveWalletId = activeWallets.any((w) => w.id == _selectedWalletId) ? _selectedWalletId : defaultId;
        final safeCurrent = pocket.currentAmount.isFinite && pocket.currentAmount > 0 ? pocket.currentAmount : 0.0;
        final actionColor = AppColors.isDark
            ? (widget.isDeposit ? AppColors.neoMint : AppColors.neoCoral)
            : (widget.isDeposit ? AppColors.textAccent : AppColors.statusDeficit);
        final errorColor = AppColors.isDark ? AppColors.neoCoral : AppColors.statusDeficit;
        final l10n = AppL10n.of(context);
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (activeWallets.isNotEmpty) ...[
              Text(widget.isDeposit ? l10n.pocketSourceAccount : l10n.pocketDestAccount, style: AppTypography.listSubtitle),
              const SizedBox(height: 6),
              AppDropdownField<String>(
                value: effectiveWalletId,
                hintText: widget.isDeposit ? l10n.pocketSourceAccount : l10n.pocketDestAccount,
                borderRadius: 14,
                onChanged: _isSubmitting ? (_) {} : (val) => setState(() { _selectedWalletId = val; _errorMessage = null; }),
                options: activeWallets
                    .map((w) => AppDropdownOption<String>(
                          value: w.id,
                          label: '${w.name} (${_currencyFormatter.format(w.balance)})',
                          accentColor: actionColor,
                          leading: Icon(Icons.account_balance_wallet_outlined, size: 18, color: actionColor),
                        ))
                    .toList(),
              ),
              const SizedBox(height: 16),
            ] else ...[
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(color: errorColor.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(12)),
                child: Text(l10n.pocketNoActiveAccounts, style: GoogleFonts.plusJakartaSans(color: errorColor, fontSize: 12)),
              ),
              const SizedBox(height: 16),
            ],
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(widget.isDeposit ? l10n.pocketDepositAmount : l10n.pocketWithdrawAmount, style: AppTypography.listSubtitle),
                if (!widget.isDeposit)
                  GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: safeCurrent > 0
                        ? () {
                            _amountController.text = AppCurrency.formatInputOf(context, safeCurrent);
                            if (_errorMessage != null) setState(() => _errorMessage = null);
                          }
                        : null,
                    child: Text(
                      l10n.pocketWithdrawAll(_currencyFormatter.format(safeCurrent)),
                      style: GoogleFonts.plusJakartaSans(
                        color: safeCurrent > 0 ? actionColor : AppColors.textMuted,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  )
                else
                  Text(
                    l10n.pocketBalanceLabel(_currencyFormatter.format(safeCurrent)),
                    style: GoogleFonts.plusJakartaSans(color: AppColors.textMuted, fontSize: 11.5, fontWeight: FontWeight.w600),
                  ),
              ],
            ),
            const SizedBox(height: 6),
            CurrencyAmountField(
              controller: _amountController,
              labelText: l10n.pocketAmountLabel,
              prefixColor: actionColor,
              hintText: '0',
              onChanged: (_) { if (_errorMessage != null) setState(() => _errorMessage = null); },
            ),
            if (_errorMessage != null) ...[
              const SizedBox(height: 10),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(color: errorColor.withValues(alpha: 0.12), borderRadius: BorderRadius.circular(8)),
                child: Row(
                  children: [
                    Icon(Icons.error_outline_rounded, color: errorColor, size: 14),
                    const SizedBox(width: 6),
                    Expanded(child: Text(_errorMessage!, style: GoogleFonts.plusJakartaSans(color: errorColor, fontSize: 11.5, fontWeight: FontWeight.w600))),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 20),
            PrimaryActionButton(
              text: l10n.pocketConfirmBtn,
              isLoading: _isSubmitting,
              backgroundColor: widget.isDeposit ? AppColors.neoMint : AppColors.neoCoral,
              foregroundColor: AppColors.textDarkPrimary,
              onPressed: (_isSubmitting || activeWallets.isEmpty || (!widget.isDeposit && safeCurrent <= 0))
                  ? null
                  : () => _submit(pocket, activeWallets, effectiveWalletId),
            ),
          ],
        );
      },
    );
  }
}
