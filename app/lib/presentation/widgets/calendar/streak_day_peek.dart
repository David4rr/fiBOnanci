import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';

import '../../../core/formatters/app_currency.dart';
import '../../../core/l10n/locale_notifier.dart';
import '../../../data/database/app_database.dart';
import '../../../domain/services/calendar/streak_heatmap_builder.dart';
import '../../theme/app_colors.dart';
import '../expense_category_helpers.dart';
import 'streak_heatmap_palette.dart';

/// Cardless selected-day detail peek below the heatmap (zero sparkle emoji, single quota bar).
class StreakDayPeek extends StatelessWidget {
  final StreakHeatmapDay day;
  final bool isFirstDayEmpty;
  final List<WalletEntry> wallets;
  final List<CategoryEntry>? categories;
  final List<PocketEntry>? pockets;
  final ValueChanged<TransactionEntry>? onTapTransaction;

  const StreakDayPeek({
    super.key, required this.day, required this.isFirstDayEmpty, required this.wallets,
    this.categories, this.pockets, this.onTapTransaction,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppL10n.of(context);
    final fmt = AppCurrency.of(context);
    final code = AppCurrency.codeOf(context);
    final p = StreakHeatmapPalette.current();
    final isDark = AppColors.isDark;
    final dateTitle = DateFormat('EEEE, d MMM', l10n.localeName).format(day.date);

    final isOver = day.tier == HeatmapTier.overQuota;
    final (statusColor, statusText) = (isFirstDayEmpty && day.isToday)
        ? (AppColors.textSubtle, l10n.streakStatusDayOne)
        : isOver
            ? (p.coral, day.isToday ? l10n.streakStatusOverToday : l10n.streakStatusOver(AppCurrency.formatCompact((day.expense - day.quota).abs(), code)))
            : (day.isNoSpend && day.isTracked)
                ? (isDark ? p.hmL4 : p.hmL3, l10n.streakStatusZero)
                : day.isTracked
                    ? (isDark ? p.hmL4 : p.hmL3, l10n.streakStatusSafe(AppCurrency.formatCompact(day.remaining.clamp(0.0, double.infinity), code)))
                    : (AppColors.textSubtle, '');

    final barRatio = day.quota > 0 ? (day.expense / day.quota).clamp(0.0, 1.0) : (day.expense > 0 ? 1.0 : 0.0);
    final barFill = isOver ? p.coral : (isDark ? p.hmL4 : p.hmL3);

    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Divider(color: AppColors.dividerSubtle, height: 1),
        const SizedBox(height: 14),
        Wrap(alignment: WrapAlignment.spaceBetween, crossAxisAlignment: WrapCrossAlignment.center, spacing: 10, runSpacing: 4, children: [
          Text(dateTitle, style: GoogleFonts.plusJakartaSans(fontSize: 14, fontWeight: FontWeight.w800, color: AppColors.textPrimary)),
          if (statusText.isNotEmpty)
            Row(mainAxisSize: MainAxisSize.min, children: [
              Container(width: 6, height: 6, decoration: BoxDecoration(shape: BoxShape.circle, color: statusColor)),
              const SizedBox(width: 6),
              Flexible(child: Text(statusText, maxLines: 1, overflow: TextOverflow.ellipsis, style: GoogleFonts.plusJakartaSans(fontSize: 10.2, fontWeight: FontWeight.w700, color: statusColor))),
            ]),
        ]),
        const SizedBox(height: 10),
        Row(children: [
          Expanded(child: Text(l10n.streakSpentLabel(fmt.format(day.expense)), style: GoogleFonts.plusJakartaSans(fontSize: 12, fontWeight: FontWeight.w700, color: isOver ? p.coral : AppColors.textPrimary, fontFeatures: const [FontFeature.tabularFigures()]))),
          Text(l10n.streakQuotaLabel(fmt.format(day.quota)), style: GoogleFonts.plusJakartaSans(fontSize: 10.6, fontWeight: FontWeight.w500, color: AppColors.textSubtle, fontFeatures: const [FontFeature.tabularFigures()])),
        ]),
        const SizedBox(height: 7),
        SizedBox(
          height: 11,
          child: LayoutBuilder(builder: (_, c) {
            final w = c.maxWidth.isFinite ? c.maxWidth : 0.0;
            final fw = (w * barRatio).clamp(0.0, w);
            return Stack(alignment: Alignment.centerLeft, children: [
              Container(height: 5.5, width: double.infinity, decoration: BoxDecoration(color: AppColors.borderSubtle, borderRadius: BorderRadius.circular(3))),
              if (fw > 0) Container(height: 5.5, width: fw, decoration: BoxDecoration(color: barFill, borderRadius: BorderRadius.circular(3))),
              if (barRatio > 0.02 && barRatio < 0.99)
                Positioned(left: (fw - 1.2).clamp(0.0, (w - 2.4).clamp(0.0, w)), child: Container(width: 2.4, height: 10.5, decoration: BoxDecoration(color: AppColors.textPrimary, borderRadius: BorderRadius.circular(1.2)))),
            ]);
          }),
        ),
        const SizedBox(height: 12),
        if (day.transactions.isNotEmpty) ...[
          Text(l10n.streakTxHint(day.transactions.length), style: GoogleFonts.plusJakartaSans(fontSize: 9.8, fontWeight: FontWeight.w500, color: AppColors.textSubtle)),
          const SizedBox(height: 8),
          for (int i = 0; i < day.transactions.length; i++) ...[
            _PeekTxRow(tx: day.transactions[i], fmt: fmt, wallets: wallets, categories: categories, pockets: pockets, onTap: onTapTransaction),
            if (i < day.transactions.length - 1) Padding(padding: const EdgeInsets.only(left: 40), child: Divider(color: AppColors.dividerSubtle, height: 1)),
          ],
        ] else
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 18, horizontal: 12),
            child: Column(children: [
              Text(day.isToday ? l10n.streakEmptyTitle : l10n.streakEmptyDayTitle, textAlign: TextAlign.center, style: GoogleFonts.plusJakartaSans(fontSize: 12.5, fontWeight: FontWeight.w700, color: AppColors.textPrimary)),
              if (day.isToday) ...[
                const SizedBox(height: 4),
                Text(l10n.streakEmptySub, textAlign: TextAlign.center, style: GoogleFonts.plusJakartaSans(fontSize: 10.8, color: AppColors.textSubtle, height: 1.45)),
              ],
            ]),
          ),
      ]),
    );
  }
}

class _PeekTxRow extends StatelessWidget {
  final TransactionEntry tx;
  final NumberFormat fmt;
  final List<WalletEntry> wallets;
  final List<CategoryEntry>? categories;
  final List<PocketEntry>? pockets;
  final ValueChanged<TransactionEntry>? onTap;

  const _PeekTxRow({required this.tx, required this.fmt, required this.wallets, this.categories, this.pockets, this.onTap});

  @override
  Widget build(BuildContext context) {
    final visuals = TransactionVisualResolver.resolve(tx: tx, categories: categories, pockets: pockets);
    final isIncome = tx.type == 'income';
    final wallet = wallets.where((w) => w.id == tx.walletId).firstOrNull;
    return InkWell(
      onTap: () => onTap?.call(tx), borderRadius: BorderRadius.circular(10),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8),
        child: Row(children: [
          Container(width: 30, height: 30, decoration: BoxDecoration(color: visuals.cardColor.withValues(alpha: 0.16), shape: BoxShape.circle), child: Icon(visuals.iconData, size: 15, color: visuals.cardColor)),
          const SizedBox(width: 10),
          Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(tx.notes?.isNotEmpty == true ? tx.notes! : visuals.title, maxLines: 1, overflow: TextOverflow.ellipsis, style: GoogleFonts.plusJakartaSans(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.textPrimary)),
            Text('${visuals.categoryLabel} · ${wallet?.name ?? "Rekening"}', maxLines: 1, overflow: TextOverflow.ellipsis, style: GoogleFonts.plusJakartaSans(fontSize: 10, color: AppColors.textSubtle)),
          ])),
          const SizedBox(width: 8),
          Text('${isIncome ? '+' : '-'}${fmt.format(tx.amount)}', style: GoogleFonts.plusJakartaSans(fontSize: 12, fontWeight: FontWeight.w700, color: isIncome ? AppColors.textIncome : AppColors.textPrimary, fontFeatures: const [FontFeature.tabularFigures()])),
        ]),
      ),
    );
  }
}
