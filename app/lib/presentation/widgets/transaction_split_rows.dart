import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';

import '../../core/formatters/app_currency.dart';
import '../../core/formatters/rupiah_input_formatter.dart';
import '../../domain/services/split_bill_service.dart';
import '../theme/app_colors.dart';

List<SplitShareDraft> resolveEffectiveSplitShares({
  required double totalAmount,
  required List<SplitShareDraft> debtors,
  required bool isEqualSplit,
  required bool includeSelf,
}) {
  if (!isEqualSplit || debtors.isEmpty) return debtors;
  final parts = SplitBillService.splitEqually(
    totalAmount: totalAmount,
    debtorCount: debtors.length,
    includeSelf: includeSelf,
  );
  return List<SplitShareDraft>.generate(
    debtors.length,
    (i) => debtors[i].copyWith(amount: i < parts.length ? parts[i] : 0.0),
  );
}

class SplitModeBar extends StatelessWidget {
  final bool isEn, isEqualSplit;
  final ValueChanged<bool> onModeChanged;

  const SplitModeBar({super.key, required this.isEn, required this.isEqualSplit, required this.onModeChanged});

  Widget _chip(Key key, String label, bool active, VoidCallback onTap) => Expanded(
        child: GestureDetector(
          key: key, behavior: HitTestBehavior.opaque, onTap: onTap,
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 7), alignment: Alignment.center,
            decoration: BoxDecoration(color: active ? AppColors.textAccent : Colors.transparent, borderRadius: BorderRadius.circular(10)),
            child: Text(label, style: GoogleFonts.plusJakartaSans(fontSize: 11.5, fontWeight: active ? FontWeight.w700 : FontWeight.w600, color: active ? AppColors.textDarkPrimary : AppColors.textMuted)),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(3),
        decoration: BoxDecoration(color: AppColors.canvasBg, borderRadius: BorderRadius.circular(12)),
        child: Row(children: [
          _chip(const Key('tx_split_mode_equal'), isEn ? 'Equal' : 'Bagi Rata', isEqualSplit, () => onModeChanged(true)),
          _chip(const Key('tx_split_mode_custom'), isEn ? 'Custom' : 'Kustom', !isEqualSplit, () => onModeChanged(false)),
        ]),
      );
}

class SplitDebtorRow extends StatelessWidget {
  final int index;
  final SplitShareDraft share;
  final bool isEqualSplit;
  final NumberFormat formatter;
  final ValueChanged<double> onCustomAmountChanged;
  final VoidCallback onRemove;

  const SplitDebtorRow({
    super.key,
    required this.index,
    required this.share,
    required this.isEqualSplit,
    required this.formatter,
    required this.onCustomAmountChanged,
    required this.onRemove,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Row(
        children: [
          Expanded(
            child: Text(
              share.debtorName,
              style: GoogleFonts.plusJakartaSans(fontSize: 13, fontWeight: FontWeight.w600, color: AppColors.textWhite),
              overflow: TextOverflow.ellipsis,
            ),
          ),
          if (isEqualSplit)
            Text(
              formatter.format(share.amount),
              style: GoogleFonts.plusJakartaSans(
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                color: AppColors.textMuted,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            )
          else
            SizedBox(
              width: 112,
              child: TextField(
                key: Key('tx_split_custom_amount_$index'),
                keyboardType: TextInputType.number,
                textAlign: TextAlign.end,
                inputFormatters: [RupiahInputFormatter()],
                onChanged: (v) => onCustomAmountChanged(AppCurrency.parseInputOf(context, v)),
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textWhite,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
                decoration: InputDecoration(
                  hintText: '0',
                  hintStyle: TextStyle(color: AppColors.textMuted, fontSize: 12),
                  isDense: true,
                  filled: true,
                  fillColor: AppColors.canvasBg,
                  contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide.none),
                ),
              ),
            ),
          const SizedBox(width: 6),
          GestureDetector(
            key: Key('tx_split_remove_$index'),
            onTap: onRemove,
            child: Icon(Icons.close_rounded, size: 16, color: AppColors.textMuted),
          ),
        ],
      ),
    );
  }
}

class SplitSummaryFooter extends StatelessWidget {
  final bool isEn;
  final bool overflow;
  final double myShare;
  final double owed;
  final NumberFormat formatter;

  const SplitSummaryFooter({
    super.key,
    required this.isEn,
    required this.overflow,
    required this.myShare,
    required this.owed,
    required this.formatter,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: Container(height: 0.6, color: AppColors.dividerSubtle),
        ),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Flexible(
              child: Text(
                overflow
                    ? (isEn ? 'Exceeds total' : 'Melebihi total')
                    : '${isEn ? 'Your share' : 'Porsi kamu'}: ${formatter.format(myShare)}',
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 11.5,
                  fontWeight: FontWeight.w600,
                  color: overflow ? AppColors.neoCoral : AppColors.textWhite,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const SizedBox(width: 8),
            Text(
              '${isEn ? 'Owed' : 'Talangan'}: ${formatter.format(owed)}',
              style: GoogleFonts.plusJakartaSans(
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                color: AppColors.textAccent,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ],
        ),
      ],
    );
  }
}
