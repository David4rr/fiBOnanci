import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';

import '../../core/formatters/app_currency.dart';
import '../../core/formatters/rupiah_input_formatter.dart';
import '../../core/l10n/locale_notifier.dart';
import '../../domain/services/split_bill_service.dart';
import '../theme/app_colors.dart';
import 'transaction_split_rows.dart';

/// Displays the editable actual wallet debit (for direct-paid splits or rounding/fee
/// differences) plus the concise reconciliation summary footer.
class SplitCheckoutSummaryBar extends StatefulWidget {
  final bool allowDebitOverride;
  final String? walletName;
  final SplitCheckoutSummary summary;
  final double? actualDebitOverride;
  final double alreadySettledTotal;
  final NumberFormat formatter;
  final ValueChanged<double?>? onActualDebitOverrideChanged;

  const SplitCheckoutSummaryBar({
    super.key, required this.allowDebitOverride, this.walletName,
    required this.summary, required this.actualDebitOverride, required this.alreadySettledTotal,
    required this.formatter, this.onActualDebitOverrideChanged,
  });

  @override
  State<SplitCheckoutSummaryBar> createState() => _SplitCheckoutSummaryBarState();
}

class _SplitCheckoutSummaryBarState extends State<SplitCheckoutSummaryBar> {
  final _ctrl = TextEditingController();
  final _focus = FocusNode();
  bool _manualOpen = false;

  bool get _showDebitField =>
      widget.allowDebitOverride && widget.onActualDebitOverrideChanged != null &&
      (widget.summary.hasDirectPaid || widget.actualDebitOverride != null || _manualOpen);

  @override
  void initState() {
    super.initState();
    _syncText(widget.actualDebitOverride ?? widget.summary.expectedWalletDebit);
  }

  @override
  void didUpdateWidget(covariant SplitCheckoutSummaryBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!widget.summary.hasDirectPaid && widget.actualDebitOverride == null && oldWidget.actualDebitOverride != null) {
      _manualOpen = false;
    }
    if (!_focus.hasFocus) {
      final target = widget.actualDebitOverride ?? widget.summary.expectedWalletDebit;
      if (target >= 0 && target.isFinite) _syncText(target);
    }
  }

  void _syncText(double amt) {
    final text = amt > 0 ? AppCurrency.formatInputOf(context, amt) : '';
    if (_ctrl.text != text) {
      _ctrl.value = TextEditingValue(text: text, selection: TextSelection.collapsed(offset: text.length));
    }
  }

  @override
  void dispose() {
    _focus.dispose();
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppL10n.of(context);
    final s = widget.summary;
    final fmt = widget.formatter;
    final wLabel = (widget.walletName ?? '').trim().isNotEmpty ? widget.walletName!.trim() : l10n.splitWalletFallback;
    final hasError = !s.isValid && s.error != SplitCheckoutError.emptyShares;
    final owedDisplay = s.owedTotal + widget.alreadySettledTotal;
    final myShareDisplay = s.error == SplitCheckoutError.emptyShares
        ? s.billTotal.clamp(0.0, double.infinity)
        : s.myShare.clamp(0.0, double.infinity);
    final varianceLabel = !s.hasVariance ? null : '(${s.debitVariance > 0 ? '+' : '-'}${fmt.format(s.debitVariance.abs())})';

    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Padding(padding: const EdgeInsets.symmetric(vertical: 10), child: Container(height: 0.6, color: AppColors.dividerSubtle)),
      if (_showDebitField) ...[
        Row(children: [
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(l10n.splitPaidFromWallet(wLabel),
                  style: GoogleFonts.plusJakartaSans(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.textWhite),
                  overflow: TextOverflow.ellipsis),
              if (varianceLabel != null)
                Text(l10n.splitDiffVsBill(varianceLabel),
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 10.5, fontWeight: FontWeight.w600,
                      color: s.debitVariance > 0 ? AppColors.neoCoral : AppColors.textIncome,
                      fontFeatures: const [FontFeature.tabularFigures()],
                    )),
            ]),
          ),
          if (widget.actualDebitOverride != null || _manualOpen)
            Padding(
              padding: const EdgeInsets.only(right: 6),
              child: InkWell(
                key: const Key('tx_split_reset_debit_btn'),
                borderRadius: BorderRadius.circular(8),
                onTap: () {
                  HapticFeedback.selectionClick();
                  setState(() => _manualOpen = false);
                  _focus.unfocus();
                  widget.onActualDebitOverrideChanged?.call(null);
                  _syncText(s.expectedWalletDebit);
                },
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
                  child: Text(l10n.splitReset, style: GoogleFonts.plusJakartaSans(fontSize: 11, fontWeight: FontWeight.w700, color: AppColors.textMuted)),
                ),
              ),
            ),
          SizedBox(
            width: 118,
            child: TextField(
              key: const Key('tx_split_actual_debit_field'),
              controller: _ctrl, focusNode: _focus, keyboardType: TextInputType.number,
              textAlign: TextAlign.end, inputFormatters: [RupiahInputFormatter()],
              onChanged: (v) => widget.onActualDebitOverrideChanged?.call(v.trim().isEmpty ? null : AppCurrency.parseInputOf(context, v)),
              style: GoogleFonts.plusJakartaSans(fontSize: 12.5, fontWeight: FontWeight.w700, color: AppColors.textWhite, fontFeatures: const [FontFeature.tabularFigures()]),
              decoration: InputDecoration(
                hintText: '0', hintStyle: TextStyle(color: AppColors.textMuted, fontSize: 12),
                isDense: true, filled: true, fillColor: AppColors.canvasBg,
                contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide.none),
              ),
            ),
          ),
        ]),
        const SizedBox(height: 8),
      ] else if (widget.allowDebitOverride && widget.onActualDebitOverrideChanged != null)
        Align(
          alignment: Alignment.centerLeft,
          child: InkWell(
            key: const Key('tx_split_adjust_debit_btn'),
            borderRadius: BorderRadius.circular(8),
            onTap: () {
              HapticFeedback.selectionClick();
              setState(() => _manualOpen = true);
              _syncText(s.expectedWalletDebit);
            },
            child: Padding(
              padding: const EdgeInsets.only(bottom: 8, top: 2, right: 6),
              child: Text(
                l10n.splitAdjustPaid,
                style: GoogleFonts.plusJakartaSans(fontSize: 11, fontWeight: FontWeight.w600, color: AppColors.textAccent),
              ),
            ),
          ),
        ),
      Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
        Flexible(
          child: Text(
            hasError
                ? localizedSplitCheckoutError(s, fmt, l10n)
                : '${l10n.splitYourShare(fmt.format(myShareDisplay))}${(!_showDebitField && varianceLabel != null) ? ' $varianceLabel' : ''}',
            style: GoogleFonts.plusJakartaSans(
              fontSize: 11.5, fontWeight: FontWeight.w600,
              color: hasError ? AppColors.neoCoral : AppColors.textWhite,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
            overflow: TextOverflow.ellipsis,
          ),
        ),
        const SizedBox(width: 8),
        Text(l10n.splitOwedTotal(fmt.format(owedDisplay)),
            style: GoogleFonts.plusJakartaSans(fontSize: 11.5, fontWeight: FontWeight.w600, color: AppColors.textAccent, fontFeatures: const [FontFeature.tabularFigures()])),
      ]),
      if (s.hasDirectPaid)
        Padding(
          padding: const EdgeInsets.only(top: 3),
          child: Text(l10n.splitDirectPaidTotal(fmt.format(s.directPaidTotal)),
              style: GoogleFonts.plusJakartaSans(fontSize: 10.5, fontWeight: FontWeight.w500, color: AppColors.textIncome, fontFeatures: const [FontFeature.tabularFigures()])),
        ),
    ]);
  }
}
