import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';

import '../../core/formatters/app_currency.dart';
import '../../core/formatters/rupiah_input_formatter.dart';
import '../../core/l10n/locale_notifier.dart';
import '../../domain/services/split_bill_service.dart';
import '../theme/app_colors.dart';

/// Debtor row with synced [TextEditingController], 1-tap "Sisa" fill, optional
/// "Paid direct" toggle, and a 40×40 tap target for the remove (`X`) button.
class SplitDebtorRow extends StatefulWidget {
  final int index;
  final SplitShareDraft share;
  final bool isEqualSplit;
  final double remainingForRow;
  final NumberFormat formatter;
  final ValueChanged<double> onCustomAmountChanged;
  final VoidCallback onRemove;
  final VoidCallback? onTogglePaidDirect;

  const SplitDebtorRow({
    super.key, required this.index, required this.share, required this.isEqualSplit,
    required this.remainingForRow, required this.formatter, required this.onCustomAmountChanged,
    required this.onRemove, this.onTogglePaidDirect,
  });

  @override
  State<SplitDebtorRow> createState() => _SplitDebtorRowState();
}

class _SplitDebtorRowState extends State<SplitDebtorRow> {
  late final TextEditingController _amountCtrl;
  final _focusNode = FocusNode();

  @override
  void initState() {
    super.initState();
    _amountCtrl = TextEditingController();
    _syncControllerFromAmount(widget.share.amount);
  }

  @override
  void didUpdateWidget(covariant SplitDebtorRow oldWidget) {
    super.didUpdateWidget(oldWidget);
    final changedDebtor = oldWidget.share.debtorName != widget.share.debtorName;
    final switchedToCustom = oldWidget.isEqualSplit && !widget.isEqualSplit;
    final externalAmtChange = (oldWidget.share.amount - widget.share.amount).abs() > 0.01 && !_focusNode.hasFocus;
    if (changedDebtor || switchedToCustom || externalAmtChange) {
      _syncControllerFromAmount(widget.share.amount);
    }
  }

  void _syncControllerFromAmount(double amt) {
    final text = amt > 0 ? AppCurrency.formatInputOf(context, amt) : '';
    if (_amountCtrl.text != text) {
      _amountCtrl.value = TextEditingValue(text: text, selection: TextSelection.collapsed(offset: text.length));
    }
  }

  @override
  void dispose() {
    _focusNode.dispose();
    _amountCtrl.dispose();
    super.dispose();
  }

  void _fillRemaining() {
    HapticFeedback.selectionClick();
    final rem = widget.remainingForRow;
    if (rem <= 0) return;
    _syncControllerFromAmount(rem);
    widget.onCustomAmountChanged(rem);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppL10n.of(context);
    final showFillSisa = !widget.isEqualSplit && widget.remainingForRow > 0 && (widget.remainingForRow - widget.share.amount).abs() > 0.5;
    final direct = widget.share.isPaidDirect;
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(
            child: Text(widget.share.debtorName, overflow: TextOverflow.ellipsis,
                style: GoogleFonts.plusJakartaSans(fontSize: 13.5, fontWeight: FontWeight.w600, color: direct ? AppColors.textMuted : AppColors.textWhite)),
          ),
          if (widget.isEqualSplit)
            Text(widget.formatter.format(widget.share.amount),
                style: GoogleFonts.plusJakartaSans(fontSize: 13, fontWeight: FontWeight.w600,
                    color: direct ? AppColors.textIncome : AppColors.textMuted, fontFeatures: const [FontFeature.tabularFigures()]))
          else ...[
            if (showFillSisa)
              Padding(
                padding: const EdgeInsets.only(right: 6),
                child: InkWell(
                  key: Key('tx_split_fill_rem_${widget.index}'), borderRadius: BorderRadius.circular(8), onTap: _fillRemaining,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 6),
                    child: Text(l10n.splitFillRest, style: GoogleFonts.plusJakartaSans(fontSize: 11, fontWeight: FontWeight.w700, color: AppColors.textAccent)),
                  ),
                ),
              ),
            SizedBox(
              width: 112,
              child: TextField(
                key: Key('tx_split_custom_amount_${widget.index}'),
                controller: _amountCtrl, focusNode: _focusNode, keyboardType: TextInputType.number,
                textAlign: TextAlign.end, inputFormatters: [RupiahInputFormatter()],
                onChanged: (v) => widget.onCustomAmountChanged(AppCurrency.parseInputOf(context, v)),
                style: GoogleFonts.plusJakartaSans(fontSize: 12.5, fontWeight: FontWeight.w600, color: AppColors.textWhite, fontFeatures: const [FontFeature.tabularFigures()]),
                decoration: InputDecoration(
                  hintText: '0', hintStyle: TextStyle(color: AppColors.textMuted, fontSize: 12),
                  isDense: true, filled: true, fillColor: AppColors.canvasBg,
                  contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide.none),
                ),
              ),
            ),
          ],
          const SizedBox(width: 2),
          Material(
            color: Colors.transparent,
            child: InkWell(
              key: Key('tx_split_remove_${widget.index}'), borderRadius: BorderRadius.circular(999),
              onTap: () { HapticFeedback.selectionClick(); widget.onRemove(); },
              child: SizedBox(width: 40, height: 40, child: Icon(Icons.close_rounded, size: 19, color: AppColors.textMuted)),
            ),
          ),
        ]),
        if (widget.onTogglePaidDirect != null)
          Padding(
            padding: const EdgeInsets.only(bottom: 2),
            child: InkWell(
              key: Key('tx_split_direct_${widget.index}'), borderRadius: BorderRadius.circular(999),
              onTap: () { HapticFeedback.selectionClick(); widget.onTogglePaidDirect!(); },
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                decoration: BoxDecoration(color: direct ? AppColors.textIncome.withValues(alpha: 0.14) : AppColors.canvasBg, borderRadius: BorderRadius.circular(999)),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  Icon(direct ? Icons.check_circle_rounded : Icons.schedule_rounded, size: 12.5, color: direct ? AppColors.textIncome : AppColors.textMuted),
                  const SizedBox(width: 5),
                  Text(
                    direct ? l10n.splitPaidDirect : l10n.splitOwedToYou,
                    style: GoogleFonts.plusJakartaSans(fontSize: 10.5, fontWeight: FontWeight.w600, color: direct ? AppColors.textIncome : AppColors.textMuted),
                  ),
                ]),
              ),
            ),
          ),
      ]),
    );
  }
}
