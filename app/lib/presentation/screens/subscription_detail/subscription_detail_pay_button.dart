import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../bloc/finance/finance_bloc.dart';
import '../../../bloc/finance/finance_event.dart';
import '../../../core/formatters/app_currency.dart';
import '../../../core/l10n/locale_notifier.dart';
import '../../../data/database/app_database.dart';
import '../../../domain/services/subscription_payment_matcher.dart';
import '../../theme/app_colors.dart';
import '../../widgets/common/common_widgets.dart';
import 'subscription_promo_card.dart';

class SubscriptionDetailPayButton extends StatefulWidget {
  final SubscriptionEntry subscription;
  final WalletEntry wallet;
  final Widget? trailingButton;

  const SubscriptionDetailPayButton({
    super.key,
    required this.subscription,
    required this.wallet,
    this.trailingButton,
  });

  @override
  State<SubscriptionDetailPayButton> createState() => _SubscriptionDetailPayButtonState();
}

class _SubscriptionDetailPayButtonState extends State<SubscriptionDetailPayButton> with SingleTickerProviderStateMixin {
  late final AnimationController _morphController;
  late final TextEditingController _customAmountCtrl;
  bool _isMorphed = false;
  bool _useCustomAmount = false;
  bool? _linkNotifTx;
  int? _selectedPresetPct;

  @override
  void initState() {
    super.initState();
    _customAmountCtrl = TextEditingController(text: AppCurrency.formatInputOf(context, widget.subscription.cost));
    _morphController = AnimationController(vsync: this, duration: const Duration(milliseconds: 950))
      ..addStatusListener((status) {
        if (status != AnimationStatus.completed || !mounted) return;
        final l10n = AppL10n.of(context);
        final messenger = ScaffoldMessenger.of(context);
        Navigator.of(context).maybePop();
        AppSnackBar.showWithMessenger(
          messenger,
          title: l10n.subPaySnackTitle(widget.subscription.title),
          message: l10n.subPaySnackMsg(widget.wallet.name),
          tag: l10n.subBadgePaid,
        );
      });
  }

  @override
  void dispose() {
    _customAmountCtrl.dispose();
    _morphController.dispose();
    super.dispose();
  }

  void _applyPreset(int? pct) {
    HapticFeedback.selectionClick();
    final target = pct == null ? widget.subscription.cost : (widget.subscription.cost * (100 - pct) / 100).roundToDouble();
    setState(() { _selectedPresetPct = pct; _customAmountCtrl.text = AppCurrency.formatInputOf(context, target); });
  }

  void _toggleDiscount() {
    HapticFeedback.selectionClick();
    setState(() {
      _useCustomAmount = !_useCustomAmount;
      if (!_useCustomAmount) {
        _selectedPresetPct = null;
        _customAmountCtrl.text = AppCurrency.formatInputOf(context, widget.subscription.cost);
      }
    });
  }

  void _handlePay(String? existingTxId) {
    if (_isMorphed) return;
    final parsed = _useCustomAmount ? AppCurrency.parseInputOf(context, _customAmountCtrl.text) : 0.0;
    setState(() => _isMorphed = true);
    HapticFeedback.mediumImpact();
    context.read<FinanceBloc>().add(MarkSubscriptionPaidEvent(
          widget.subscription.id,
          actualAmount: parsed > 0 ? parsed : null,
          existingTransactionId: existingTxId,
        ));
    _morphController.forward();
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final sub = widget.subscription;
    final isPaidThisMonth = sub.lastPaidDate != null &&
        sub.lastPaidDate!.year == now.year &&
        sub.lastPaidDate!.month == now.month;
    final totalCycles = sub.totalCycles ?? 0;
    final isCompleted = sub.status == 'completed' ||
        (sub.isInstallment && totalCycles > 0 && sub.paidCycles >= totalCycles);

    if ((isPaidThisMonth || isCompleted) && !_isMorphed) {
      final paidBanner = Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        decoration: BoxDecoration(
          color: AppColors.canvasCardSurface,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: AppColors.neoChartreuse.withValues(alpha: 0.28)),
        ),
        child: Row(children: [
          Container(
            width: 28, height: 28,
            decoration: const BoxDecoration(shape: BoxShape.circle, color: AppColors.neoChartreuse),
            child: const Icon(Icons.check_rounded, color: AppColors.textDarkPrimary, size: 17),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              isCompleted ? AppL10n.of(context).subPayCompletedMsg : AppL10n.of(context).subPayPeriodDoneMsg,
              style: GoogleFonts.plusJakartaSans(color: AppColors.textWhite, fontSize: 12.5, fontWeight: FontWeight.w600, height: 1.35),
            ),
          ),
        ]),
      );
      if (widget.trailingButton == null) return SizedBox(width: double.infinity, child: paidBanner);
      return Row(children: [Expanded(child: paidBanner), const SizedBox(width: 8), widget.trailingButton!]);
    }

    return ValueListenableBuilder<TextEditingValue>(
      valueListenable: _customAmountCtrl,
      builder: (context, value, _) {
        final l10n = AppL10n.of(context);
        final fmt = AppCurrency.of(context);
        final parsed = _useCustomAmount ? AppCurrency.parseInputOf(context, value.text) : sub.cost;
        final effectiveCost = parsed > 0 ? parsed : sub.cost;
        final baseLabel = sub.isInstallment
            ? l10n.subPayInstallmentBtn(sub.paidCycles + 1, totalCycles > 0 ? '$totalCycles' : '?')
            : l10n.subPayMarkPaidBtn;
        final buttonText = (_useCustomAmount && (effectiveCost - sub.cost).abs() > 0.01)
            ? l10n.subPayCustomBtn(fmt.format(effectiveCost))
            : baseLabel;

        var allTxs = const <TransactionEntry>[];
        try { allTxs = context.watch<FinanceBloc>().state.transactions; } on ProviderNotFoundException { allTxs = const []; }
        final titleMatchedTx = SubscriptionPaymentMatcher.findMatchingAutoTx(sub: sub, effectiveCost: effectiveCost, transactions: allTxs, now: now);
        final candidateTx = titleMatchedTx ?? SubscriptionPaymentMatcher.findMatchingAutoTx(sub: sub, effectiveCost: effectiveCost, transactions: allTxs, now: now, requireTitleMatch: false);
        final shouldLink = candidateTx != null && (_linkNotifTx ?? (titleMatchedTx != null || now.difference(candidateTx.transactionDate).abs() <= const Duration(minutes: 30)));

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SubscriptionPromoCard(
              subscription: sub, controller: _customAmountCtrl, isExpanded: _useCustomAmount,
              onToggle: _toggleDiscount, selectedPresetPct: _selectedPresetPct, onSelectPreset: _applyPreset,
            ),
            if (candidateTx != null)
              GestureDetector(
                key: const Key('sub_link_notif_tx_toggle'),
                onTap: () { HapticFeedback.selectionClick(); setState(() => _linkNotifTx = !shouldLink); },
                child: Container(
                  margin: const EdgeInsets.only(bottom: 12),
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  decoration: BoxDecoration(
                    color: shouldLink ? AppColors.neoChartreuse.withValues(alpha: 0.12) : AppColors.canvasInputSearch,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: shouldLink ? AppColors.neoChartreuse.withValues(alpha: 0.5) : AppColors.borderSubtle),
                  ),
                  child: Row(children: [
                    Icon(shouldLink ? Icons.check_circle_rounded : Icons.notifications_active_outlined, size: 17, color: shouldLink ? AppColors.textAccent : AppColors.textMuted),
                    const SizedBox(width: 8),
                    Expanded(child: Text(
                      'Terdeteksi notif "${candidateTx.notes?.isNotEmpty == true ? candidateTx.notes : widget.wallet.name}" • Jangan catat ganda',
                      style: GoogleFonts.plusJakartaSans(fontSize: 11.5, fontWeight: FontWeight.w600, color: AppColors.textWhite), maxLines: 2, overflow: TextOverflow.ellipsis,
                    )),
                  ]),
                ),
              ),
            Row(children: [
              Expanded(
                child: PrimaryActionButton(
                  text: _isMorphed ? l10n.subPaySuccessBtn : buttonText,
                  icon: _isMorphed ? Icons.check_circle_rounded : Icons.check_circle_outline,
                  backgroundColor: _isMorphed ? AppColors.neoMint : AppColors.neoChartreuse,
                  onPressed: () => _handlePay(shouldLink ? candidateTx.id : null),
                ),
              ),
              if (widget.trailingButton != null) ...[const SizedBox(width: 8), widget.trailingButton!],
            ]),
          ],
        );
      },
    );
  }
}
