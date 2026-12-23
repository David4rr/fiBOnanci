import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../core/formatters/app_currency.dart';
import '../../core/l10n/locale_notifier.dart';
import '../../domain/services/split_bill_service.dart';
import '../theme/app_colors.dart';
import 'transaction_split_checkout_bar.dart';
import 'transaction_split_rows.dart';

export 'transaction_split_rows.dart' show extractRecentDebtorNames, localizedSplitCheckoutError, resolveEffectiveSplitShares;

class TransactionSplitSection extends StatefulWidget {
  final bool enabled, isEqualSplit, includeSelf, allowDebitOverride;
  final String? walletName;
  final double? actualDebitOverride;
  final TextEditingController amountController;
  final List<SplitShareDraft> debtors;
  final List<String> recentDebtors;
  final double alreadySettledTotal;
  final List<Widget> settledHeaderRows;
  final ValueChanged<bool> onToggleEnabled, onModeChanged, onIncludeSelfChanged;
  final ValueChanged<String> onAddDebtor;
  final ValueChanged<int> onRemoveDebtor;
  final ValueChanged<int>? onTogglePaidDirect;
  final ValueChanged<double?>? onActualDebitOverrideChanged;
  final void Function(int index, double amount) onCustomAmountChanged;

  const TransactionSplitSection({
    super.key, required this.enabled, required this.isEqualSplit, required this.includeSelf,
    this.allowDebitOverride = false, this.walletName, this.actualDebitOverride,
    required this.amountController, required this.debtors, this.recentDebtors = const [],
    this.alreadySettledTotal = 0.0, this.settledHeaderRows = const [],
    required this.onToggleEnabled, required this.onModeChanged, required this.onIncludeSelfChanged,
    required this.onAddDebtor, required this.onRemoveDebtor, this.onTogglePaidDirect,
    this.onActualDebitOverrideChanged, required this.onCustomAmountChanged,
  });

  @override
  State<TransactionSplitSection> createState() => _TransactionSplitSectionState();
}

class _TransactionSplitSectionState extends State<TransactionSplitSection> {
  final _nameCtrl = TextEditingController();
  final _nameFocus = FocusNode();

  @override
  void dispose() {
    _nameFocus.dispose();
    _nameCtrl.dispose();
    super.dispose();
  }

  void _submitName([String? quickName]) {
    final name = (quickName ?? _nameCtrl.text).trim();
    if (name.isEmpty) return;
    HapticFeedback.selectionClick();
    widget.onAddDebtor(name);
    if (quickName == null) {
      _nameCtrl.clear();
      _nameFocus.requestFocus();
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppL10n.of(context);
    final fmt = AppCurrency.of(context);
    final suggestions = extractRecentDebtorNames(widget.recentDebtors, exclude: widget.debtors.map((d) => d.debtorName));

    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      GestureDetector(
        key: const Key('tx_split_bill_toggle'), behavior: HitTestBehavior.opaque,
        onTap: () { HapticFeedback.selectionClick(); widget.onToggleEnabled(!widget.enabled); },
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 2),
          child: Row(children: [
            Icon(Icons.group_outlined, size: 18, color: widget.enabled ? (AppColors.isDark ? AppColors.textAccent : AppColors.textIncome) : AppColors.textMuted),
            const SizedBox(width: 8),
            Expanded(child: Text(l10n.splitSectionTitle,
                style: GoogleFonts.plusJakartaSans(fontSize: 13.5, fontWeight: FontWeight.w600, color: widget.enabled ? AppColors.textWhite : AppColors.textMuted))),
            if (widget.debtors.isNotEmpty && !widget.enabled)
              Padding(padding: const EdgeInsets.only(right: 6), child: Text('${widget.debtors.length}', style: GoogleFonts.plusJakartaSans(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.isDark ? AppColors.textAccent : AppColors.textIncome))),
            Icon(widget.enabled ? Icons.expand_less_rounded : Icons.expand_more_rounded, size: 22, color: AppColors.textMuted),
          ]),
        ),
      ),
      AnimatedSize(
        duration: const Duration(milliseconds: 200), curve: Curves.easeOutCubic, alignment: Alignment.topCenter,
        child: !widget.enabled ? const SizedBox.shrink() : ListenableBuilder(
          listenable: widget.amountController,
          builder: (ctx, _) {
            final fullTotal = AppCurrency.parseInputOf(ctx, widget.amountController.text);
            final avail = (fullTotal - widget.alreadySettledTotal).clamp(0.0, double.infinity);
            final resolved = resolveEffectiveSplitShares(totalAmount: avail, debtors: widget.debtors, isEqualSplit: widget.isEqualSplit, includeSelf: widget.includeSelf);
            final enteredTotal = resolved.fold<double>(0.0, (s, d) => s + d.amount);
            final summary = SplitCheckoutCalculator.evaluate(billTotal: avail, shares: resolved, actualWalletDebitOverride: widget.actualDebitOverride);
            final splitCount = widget.debtors.length + (widget.includeSelf ? 1 : 0);

            return Container(
              margin: const EdgeInsets.only(top: 4), padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(color: AppColors.surfaceSubtle, borderRadius: BorderRadius.circular(16)),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                ...widget.settledHeaderRows,
                SplitModeBar(isEqualSplit: widget.isEqualSplit, onModeChanged: widget.onModeChanged),
                if (widget.isEqualSplit)
                  GestureDetector(
                    key: const Key('tx_split_include_self'), behavior: HitTestBehavior.opaque,
                    onTap: () { HapticFeedback.selectionClick(); widget.onIncludeSelfChanged(!widget.includeSelf); },
                    child: Padding(
                      padding: const EdgeInsets.only(top: 10, bottom: 4),
                      child: Row(children: [
                        Icon(widget.includeSelf ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded, size: 18, color: widget.includeSelf ? (AppColors.isDark ? AppColors.textAccent : AppColors.textIncome) : AppColors.textMuted),
                        const SizedBox(width: 8),
                        Text('${l10n.splitIncludeSelf}${splitCount > 0 ? ' (÷$splitCount)' : ''}',
                            style: GoogleFonts.plusJakartaSans(fontSize: 12.5, color: AppColors.textMuted)),
                      ]),
                    ),
                  ),
                const SizedBox(height: 10),
                Row(children: [
                  Expanded(
                    child: TextField(
                      key: const Key('tx_split_debtor_input'), controller: _nameCtrl, focusNode: _nameFocus,
                      textCapitalization: TextCapitalization.words, textInputAction: TextInputAction.done,
                      onSubmitted: (_) => _submitName(),
                      style: GoogleFonts.plusJakartaSans(fontSize: 13.5, color: AppColors.textWhite),
                      decoration: InputDecoration(
                        hintText: l10n.splitFriendHint,
                        hintStyle: GoogleFonts.plusJakartaSans(fontSize: 12.5, color: AppColors.textMuted),
                        isDense: true, filled: true, fillColor: AppColors.canvasBg,
                        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Material(
                    color: AppColors.palette.neoChartreuse, borderRadius: BorderRadius.circular(12),
                    child: InkWell(
                      key: const Key('tx_split_add_debtor_btn'), borderRadius: BorderRadius.circular(12), onTap: _submitName,
                      child: SizedBox(width: 42, height: 42, child: Icon(Icons.add_rounded, size: 22, color: AppColors.textDarkPrimary)),
                    ),
                  ),
                ]),
                if (suggestions.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(children: [
                      for (var i = 0; i < suggestions.length; i++) ...[
                        if (i > 0) const SizedBox(width: 6),
                        InkWell(
                          key: Key('tx_split_suggest_$i'), borderRadius: BorderRadius.circular(999), onTap: () => _submitName(suggestions[i]),
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                            decoration: BoxDecoration(color: AppColors.canvasBg, borderRadius: BorderRadius.circular(999)),
                            child: Text('+ ${suggestions[i]}', style: GoogleFonts.plusJakartaSans(fontSize: 11.5, fontWeight: FontWeight.w600, color: AppColors.textWhite)),
                          ),
                        ),
                      ],
                    ]),
                  ),
                ],
                for (var i = 0; i < resolved.length; i++)
                  SplitDebtorRow(
                    key: ValueKey('split_row_${i}_${resolved[i].debtorName}'),
                    index: i, share: resolved[i], isEqualSplit: widget.isEqualSplit,
                    remainingForRow: (avail - enteredTotal + resolved[i].amount).clamp(0.0, double.infinity),
                    formatter: fmt, onCustomAmountChanged: (v) => widget.onCustomAmountChanged(i, v),
                    onRemove: () => widget.onRemoveDebtor(i),
                    onTogglePaidDirect: widget.onTogglePaidDirect == null ? null : () => widget.onTogglePaidDirect!(i),
                  ),
                if (resolved.isNotEmpty || widget.alreadySettledTotal > 0)
                  SplitCheckoutSummaryBar(
                    allowDebitOverride: widget.allowDebitOverride, walletName: widget.walletName,
                    summary: summary, actualDebitOverride: widget.actualDebitOverride,
                    alreadySettledTotal: widget.alreadySettledTotal, formatter: fmt,
                    onActualDebitOverrideChanged: widget.onActualDebitOverrideChanged,
                  ),
              ]),
            );
          },
        ),
      ),
    ]);
  }
}
