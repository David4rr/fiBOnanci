import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../core/formatters/app_currency.dart';
import '../../core/l10n/locale_notifier.dart';
import '../../domain/services/split_bill_service.dart';
import '../theme/app_colors.dart';
import 'transaction_split_rows.dart';

export 'transaction_split_rows.dart' show resolveEffectiveSplitShares;

class TransactionSplitSection extends StatefulWidget {
  final bool enabled, isEqualSplit, includeSelf;
  final TextEditingController amountController;
  final List<SplitShareDraft> debtors;
  final ValueChanged<bool> onToggleEnabled, onModeChanged, onIncludeSelfChanged;
  final ValueChanged<String> onAddDebtor;
  final ValueChanged<int> onRemoveDebtor;
  final void Function(int index, double amount) onCustomAmountChanged;

  const TransactionSplitSection({
    super.key,
    required this.enabled,
    required this.isEqualSplit,
    required this.includeSelf,
    required this.amountController,
    required this.debtors,
    required this.onToggleEnabled,
    required this.onModeChanged,
    required this.onIncludeSelfChanged,
    required this.onAddDebtor,
    required this.onRemoveDebtor,
    required this.onCustomAmountChanged,
  });

  @override
  State<TransactionSplitSection> createState() => _TransactionSplitSectionState();
}

class _TransactionSplitSectionState extends State<TransactionSplitSection> {
  final _nameCtrl = TextEditingController();

  @override
  void dispose() {
    _nameCtrl.dispose();
    super.dispose();
  }

  void _submitName() {
    final name = _nameCtrl.text.trim();
    if (name.isEmpty) return;
    widget.onAddDebtor(name);
    _nameCtrl.clear();
  }

  @override
  Widget build(BuildContext context) {
    final isEn = AppL10n.of(context).localeName.startsWith('en');
    final fmt = AppCurrency.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        GestureDetector(
          key: const Key('tx_split_bill_toggle'),
          behavior: HitTestBehavior.opaque,
          onTap: () => widget.onToggleEnabled(!widget.enabled),
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 2),
            child: Row(
              children: [
                Icon(Icons.group_outlined, size: 17, color: widget.enabled ? AppColors.textAccent : AppColors.textMuted),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    isEn ? 'Split Bill / Reimbursement' : 'Split Bill / Talangan',
                    style: GoogleFonts.plusJakartaSans(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: widget.enabled ? AppColors.textWhite : AppColors.textMuted,
                    ),
                  ),
                ),
                Icon(
                  widget.enabled ? Icons.expand_less_rounded : Icons.expand_more_rounded,
                  size: 19,
                  color: AppColors.textMuted,
                ),
              ],
            ),
          ),
        ),
        AnimatedSize(
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOutCubic,
          alignment: Alignment.topCenter,
          child: !widget.enabled
              ? const SizedBox.shrink()
              : ListenableBuilder(
                  listenable: widget.amountController,
                  builder: (ctx, _) {
                    final total = AppCurrency.parseInputOf(ctx, widget.amountController.text);
                    final resolved = resolveEffectiveSplitShares(
                      totalAmount: total, debtors: widget.debtors,
                      isEqualSplit: widget.isEqualSplit, includeSelf: widget.includeSelf,
                    );
                    final owed = resolved.fold<double>(0.0, (s, d) => s + d.amount);
                    final overflow = total > 0 && owed > total + 0.01;
                    final myShare = (total - owed).clamp(0.0, double.infinity);
                    return Container(
                      margin: const EdgeInsets.only(top: 6),
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(color: AppColors.surfaceSubtle, borderRadius: BorderRadius.circular(16)),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          SplitModeBar(isEn: isEn, isEqualSplit: widget.isEqualSplit, onModeChanged: widget.onModeChanged),
                          if (widget.isEqualSplit)
                            GestureDetector(
                              key: const Key('tx_split_include_self'),
                              behavior: HitTestBehavior.opaque,
                              onTap: () => widget.onIncludeSelfChanged(!widget.includeSelf),
                              child: Padding(
                                padding: const EdgeInsets.only(top: 10, bottom: 2),
                                child: Row(children: [
                                  Icon(widget.includeSelf ? Icons.check_circle_rounded : Icons.radio_button_unchecked_rounded, size: 16, color: widget.includeSelf ? AppColors.textAccent : AppColors.textMuted),
                                  const SizedBox(width: 7),
                                  Text(isEn ? 'Include my share' : 'Termasuk porsi saya', style: GoogleFonts.plusJakartaSans(fontSize: 12, color: AppColors.textMuted)),
                                ]),
                              ),
                            ),
                          const SizedBox(height: 10),
                          Row(children: [
                            Expanded(
                              child: TextField(
                                key: const Key('tx_split_debtor_input'),
                                controller: _nameCtrl,
                                textCapitalization: TextCapitalization.words,
                                textInputAction: TextInputAction.done,
                                onSubmitted: (_) => _submitName(),
                                style: GoogleFonts.plusJakartaSans(fontSize: 13, color: AppColors.textWhite),
                                decoration: InputDecoration(
                                  hintText: isEn ? 'Friend name (e.g. Budi)' : 'Nama teman (mis. Budi)',
                                  hintStyle: GoogleFonts.plusJakartaSans(fontSize: 12.5, color: AppColors.textMuted),
                                  isDense: true, filled: true, fillColor: AppColors.canvasBg,
                                  contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            GestureDetector(
                              key: const Key('tx_split_add_debtor_btn'),
                              onTap: _submitName,
                              child: Container(
                                width: 38, height: 38,
                                decoration: BoxDecoration(color: AppColors.textAccent, borderRadius: BorderRadius.circular(12)),
                                child: Icon(Icons.add_rounded, size: 20, color: AppColors.textDarkPrimary),
                              ),
                            ),
                          ]),
                          for (int i = 0; i < resolved.length; i++)
                            SplitDebtorRow(
                              index: i,
                              share: resolved[i],
                              isEqualSplit: widget.isEqualSplit,
                              formatter: fmt,
                              onCustomAmountChanged: (v) => widget.onCustomAmountChanged(i, v),
                              onRemove: () => widget.onRemoveDebtor(i),
                            ),
                          if (resolved.isNotEmpty)
                            SplitSummaryFooter(isEn: isEn, overflow: overflow, myShare: myShare, owed: owed, formatter: fmt),
                        ],
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }
}
