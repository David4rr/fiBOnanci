import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';

import '../../data/database/app_database.dart';
import '../../domain/services/split_bill_service.dart';
import '../theme/app_colors.dart';

export 'transaction_split_debtor_row.dart';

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

List<String> extractRecentDebtorNames(Iterable<String> names, {Iterable<String> exclude = const [], int limit = 6}) {
  final blocked = {for (final n in exclude) n.trim().toLowerCase()};
  final seen = <String>{};
  final result = <String>[];
  for (final raw in names) {
    final clean = raw.trim();
    final key = clean.toLowerCase();
    if (clean.isEmpty || blocked.contains(key) || !seen.add(key)) continue;
    result.add(clean);
    if (result.length >= limit) break;
  }
  return result;
}

class SplitModeBar extends StatelessWidget {
  final bool isEn, isEqualSplit;
  final ValueChanged<bool> onModeChanged;

  const SplitModeBar({super.key, required this.isEn, required this.isEqualSplit, required this.onModeChanged});

  Widget _chip(Key key, String label, bool active, VoidCallback onTap) => Expanded(
        child: GestureDetector(
          key: key, behavior: HitTestBehavior.opaque, onTap: onTap,
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 8), alignment: Alignment.center,
            decoration: BoxDecoration(color: active ? AppColors.textAccent : Colors.transparent, borderRadius: BorderRadius.circular(10)),
            child: Text(label, style: GoogleFonts.plusJakartaSans(fontSize: 12, fontWeight: active ? FontWeight.w700 : FontWeight.w600, color: active ? AppColors.textDarkPrimary : AppColors.textMuted)),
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

class SplitSummaryFooter extends StatelessWidget {
  final bool isEn, overflow;
  final double myShare, owed;
  final NumberFormat formatter;

  const SplitSummaryFooter({
    super.key, required this.isEn, required this.overflow,
    required this.myShare, required this.owed, required this.formatter,
  });

  @override
  Widget build(BuildContext context) => Column(children: [
        Padding(padding: const EdgeInsets.symmetric(vertical: 10), child: Container(height: 0.6, color: AppColors.dividerSubtle)),
        Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          Flexible(
            child: Text(
              overflow ? (isEn ? 'Exceeds total' : 'Melebihi total') : '${isEn ? 'Your share' : 'Porsi kamu'}: ${formatter.format(myShare)}',
              style: GoogleFonts.plusJakartaSans(fontSize: 11.5, fontWeight: FontWeight.w600, color: overflow ? AppColors.neoCoral : AppColors.textWhite, fontFeatures: const [FontFeature.tabularFigures()]),
              overflow: TextOverflow.ellipsis,
            ),
          ),
          const SizedBox(width: 8),
          Text(
            '${isEn ? 'Owed' : 'Talangan'}: ${formatter.format(owed)}',
            style: GoogleFonts.plusJakartaSans(fontSize: 11.5, fontWeight: FontWeight.w600, color: AppColors.textAccent, fontFeatures: const [FontFeature.tabularFigures()]),
          ),
        ]),
      ]);
}

List<Widget> buildSettledReceivableRows(List<ReceivableEntry> settled, NumberFormat fmt, bool isEn) => [
      for (final r in settled)
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Row(children: [
            Icon(Icons.check_circle_rounded, size: 15, color: AppColors.textIncome),
            const SizedBox(width: 6),
            Expanded(child: Text(r.debtorName, style: GoogleFonts.plusJakartaSans(fontSize: 12.5, fontWeight: FontWeight.w600, color: AppColors.textMuted), overflow: TextOverflow.ellipsis)),
            Text('${fmt.format(r.amount)} · ${isEn ? 'Paid' : 'Lunas'}', style: GoogleFonts.plusJakartaSans(fontSize: 11.5, fontWeight: FontWeight.w600, color: AppColors.textIncome, fontFeatures: const [FontFeature.tabularFigures()])),
          ]),
        ),
    ];
