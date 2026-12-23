import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';

import '../../core/l10n/locale_notifier.dart';
import '../../data/database/app_database.dart';
import '../../domain/services/split_bill_service.dart';
import '../../l10n/app_localizations.dart';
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
  final bool isEqualSplit;
  final ValueChanged<bool> onModeChanged;

  const SplitModeBar({super.key, required this.isEqualSplit, required this.onModeChanged});

  Widget _chip(Key key, String label, bool active, VoidCallback onTap) => Expanded(
        child: GestureDetector(
          key: key, behavior: HitTestBehavior.opaque, onTap: onTap,
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 8), alignment: Alignment.center,
            decoration: BoxDecoration(color: active ? AppColors.palette.neoChartreuse : Colors.transparent, borderRadius: BorderRadius.circular(10)),
            child: Text(label, style: GoogleFonts.plusJakartaSans(fontSize: 12, fontWeight: active ? FontWeight.w700 : FontWeight.w600, color: active ? AppColors.textDarkPrimary : AppColors.textMuted)),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final l10n = AppL10n.of(context);
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(color: AppColors.canvasBg, borderRadius: BorderRadius.circular(12)),
      child: Row(children: [
        _chip(const Key('tx_split_mode_equal'), l10n.splitModeEqual, isEqualSplit, () => onModeChanged(true)),
        _chip(const Key('tx_split_mode_custom'), l10n.splitModeCustom, !isEqualSplit, () => onModeChanged(false)),
      ]),
    );
  }
}

String localizedSplitCheckoutError(SplitCheckoutSummary s, NumberFormat fmt, AppLocalizations l10n) => switch (s.error) {
      SplitCheckoutError.invalidBillTotal => l10n.splitErrInvalidBill,
      SplitCheckoutError.emptyShares => l10n.splitErrEmptyShares,
      SplitCheckoutError.emptyDebtorName => l10n.splitErrEmptyName,
      SplitCheckoutError.debtorNameTooLong => l10n.splitErrNameTooLong(SplitBillService.maxDebtorNameRunes),
      SplitCheckoutError.invalidShareAmount => l10n.splitErrInvalidShare(s.errorDebtorName ?? ''),
      SplitCheckoutError.sharesExceedBillTotal => l10n.splitErrExceedsTotal(fmt.format(s.shortfall)),
      SplitCheckoutError.invalidWalletDebit => l10n.splitErrInvalidDebit,
      SplitCheckoutError.walletDebitZero => l10n.splitErrDebitZero,
      SplitCheckoutError.walletDebitBelowOwed => l10n.splitErrDebitBelowOwed(fmt.format(s.shortfall)),
      null => '',
    };

List<Widget> buildSettledReceivableRows(
  List<ReceivableEntry> settled,
  NumberFormat fmt,
  AppLocalizations l10n, {
  Map<String, TransactionEntry> txById = const {},
  Map<String, WalletEntry> walletById = const {},
}) {
  if (settled.isEmpty) return const [];
  var cashBack = 0.0;
  var barterTotal = 0.0;
  final destWallets = <String>{};
  final rows = <Widget>[];
  for (final r in settled) {
    final dest = SplitCheckoutCalculator.resolveSettlement(
      receivable: r, txById: txById, walletById: walletById,
    );
    final IconData icon;
    final Color color;
    final String statusText;
    if (dest.isBarter) {
      barterTotal += r.amount.isFinite ? r.amount : 0.0;
      icon = Icons.sync_alt_rounded;
      color = AppColors.textAccent;
      statusText = '${fmt.format(r.amount)} · ${l10n.splitStatusOffset}';
    } else if (dest.walletName != null) {
      cashBack += r.amount.isFinite ? r.amount : 0.0;
      destWallets.add(dest.walletName!);
      icon = Icons.check_circle_rounded;
      color = AppColors.textIncome;
      statusText = '${fmt.format(r.amount)} · ${l10n.splitStatusPaid} → ${dest.walletName}';
    } else if (dest.isWalletDeleted) {
      cashBack += r.amount.isFinite ? r.amount : 0.0;
      icon = Icons.check_circle_rounded;
      color = AppColors.textMuted;
      statusText = '${fmt.format(r.amount)} · ${l10n.splitStatusPaidDeleted}';
    } else {
      cashBack += r.amount.isFinite ? r.amount : 0.0;
      icon = Icons.check_circle_rounded;
      color = AppColors.textIncome;
      statusText = '${fmt.format(r.amount)} · ${l10n.splitStatusPaid}';
    }
    rows.add(Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(children: [
        Icon(icon, size: 15, color: color),
        const SizedBox(width: 6),
        Expanded(child: Text(r.debtorName, style: GoogleFonts.plusJakartaSans(fontSize: 12.5, fontWeight: FontWeight.w600, color: AppColors.textMuted), overflow: TextOverflow.ellipsis)),
        const SizedBox(width: 8),
        Flexible(
          child: Text(
            statusText,
            textAlign: TextAlign.end,
            overflow: TextOverflow.ellipsis,
            style: GoogleFonts.plusJakartaSans(fontSize: 11.5, fontWeight: FontWeight.w600, color: color, fontFeatures: const [FontFeature.tabularFigures()]),
          ),
        ),
      ]),
    ));
  }
  final parts = <String>[];
  if (cashBack > 0) {
    final wList = destWallets.isNotEmpty ? ' (${(destWallets.toList()..sort()).join(', ')})' : '';
    parts.add('${l10n.splitSummaryReturned(fmt.format(cashBack))}$wList');
  }
  if (barterTotal > 0) parts.add(l10n.splitSummaryOffset(fmt.format(barterTotal)));
  if (parts.isNotEmpty) {
    rows.add(Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Text(
        parts.join(' · '),
        style: GoogleFonts.plusJakartaSans(fontSize: 11, fontWeight: FontWeight.w600, color: AppColors.textMuted, fontFeatures: const [FontFeature.tabularFigures()]),
      ),
    ));
  }
  return rows;
}
