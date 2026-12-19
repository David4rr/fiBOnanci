import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';

import '../../../core/l10n/locale_notifier.dart';
import '../../../data/database/app_database.dart';
import '../../../domain/services/split_bill_service.dart';
import '../../../l10n/app_localizations.dart';
import '../../theme/app_colors.dart';
import '../../widgets/transaction_detail_modal.dart';
import 'tactile_hero_card.dart';

class WalletDetailTransactionTile extends StatelessWidget {
  static final _dateFormatId = DateFormat('dd MMM yyyy, HH:mm', 'id_ID');
  static final _dateFormatEn = DateFormat('dd MMM yyyy, HH:mm', 'en_US');

  final TransactionEntry tx;
  final String walletId;
  final NumberFormat currencyFormatter;
  final ValueChanged<TransactionEntry>? onEditTransaction;
  final List<ReceivableEntry> linkedReceivables;
  const WalletDetailTransactionTile({
    super.key,
    required this.tx,
    required this.walletId,
    required this.currencyFormatter,
    this.onEditTransaction,
    this.linkedReceivables = const [],
  });

  String _buildSubtitle(AppLocalizations l10n, String date, List<ReceivableEntry> linked, bool isBarter, bool isReimburse) {
    if (isBarter) return '$date · ${l10n.splitTileOffset}';
    if (isReimburse) return '$date · ${l10n.splitTileReimburse}';
    if (linked.isEmpty) return date;
    final settled = linked.where((r) => r.isSettled).length;
    final tag = settled == linked.length ? l10n.splitTileAllPaid : l10n.splitTileProgress(settled, linked.length);
    return '$date · $tag';
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppL10n.of(context);
    final isEn = l10n.localeName.startsWith('en');
    final isBarter = SplitBillService.isBarterSettlementTransaction(tx);
    final isReimburse = SplitBillService.isReimbursementTransaction(tx);
    final isIncomingTransfer = tx.type == 'transfer' && tx.destinationWalletId == walletId && tx.walletId != walletId;
    final isExpense = !isBarter && (tx.type == 'expense' || (tx.type == 'transfer' && !isIncomingTransfer));
    final prefix = isBarter ? '' : (isExpense ? '- ' : '+ ');
    final typeColor = isBarter ? AppColors.textMuted : (isExpense ? AppColors.textWhite : AppColors.textIncome);

    final iconData = isBarter
        ? Icons.sync_alt_rounded
        : ((tx.type == 'income' || isIncomingTransfer)
            ? Icons.south_west_rounded
            : (tx.type == 'transfer' ? Icons.swap_horiz_rounded : Icons.north_east_rounded));

    final iconBgColor = isBarter
        ? AppColors.canvasInputSearch
        : ((tx.type == 'income' || isIncomingTransfer)
            ? AppColors.textIncome.withValues(alpha: 0.15)
            : (tx.type == 'transfer' ? AppColors.neoPurple.withValues(alpha: 0.15) : AppColors.canvasInputSearch));

    final iconColor = isBarter
        ? AppColors.textAccent
        : ((tx.type == 'income' || isIncomingTransfer)
            ? AppColors.textIncome
            : (tx.type == 'transfer' ? AppColors.neoPurple : AppColors.textWhite));
    final dateFormatted = (isEn ? _dateFormatEn : _dateFormatId).format(tx.transactionDate);
    final activeLinked = linkedReceivables.where((r) => !r.isDeleted).toList();
    final subtitle = _buildSubtitle(l10n, dateFormatted, activeLinked, isBarter, isReimburse);

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 4.5),
      child: PressableScale(
        onTap: () => onEditTransaction != null ? onEditTransaction!(tx) : TransactionDetailModal.show(context, transaction: tx),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: AppColors.canvasCardSurface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.canvasBorder, width: 0.8),
          ),
          child: Row(
            children: [
              Container(
                width: 36,
                height: 36,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: iconBgColor,
                  border: Border.all(color: AppColors.canvasBorder, width: 0.8),
                ),
                child: Icon(iconData, color: iconColor, size: 17),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      (tx.notes != null && tx.notes!.isNotEmpty)
                          ? tx.notes!
                          : (tx.type == 'income'
                              ? AppL10n.of(context).txTypeIncome
                              : (tx.type == 'transfer'
                                  ? (isIncomingTransfer ? AppL10n.of(context).txTransferIn : AppL10n.of(context).txTransferOut)
                                  : AppL10n.of(context).txTypeExpense)),
                      style: GoogleFonts.plusJakartaSans(fontSize: 13.5, fontWeight: FontWeight.w700, color: AppColors.textWhite),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 2.5),
                    Text(subtitle, maxLines: 1, overflow: TextOverflow.ellipsis, style: GoogleFonts.plusJakartaSans(fontSize: 11, fontWeight: FontWeight.w500, color: AppColors.textMuted)),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Text(
                '$prefix${currencyFormatter.format(tx.amount)}',
                style: GoogleFonts.plusJakartaSans(fontSize: 13.5, fontWeight: FontWeight.w800, color: typeColor, fontFeatures: const [FontFeature.tabularFigures()]),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
