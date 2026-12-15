import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../core/formatters/app_currency.dart';
import '../../../core/l10n/locale_notifier.dart';
import '../../theme/app_colors.dart';
import 'inbox_wallet_chip.dart';

class InboxNotificationCard extends StatelessWidget {
  final String bankLabel;
  final String type;
  final double amount;
  final String counterparty;
  final String? walletName;
  final String? profileName;
  final VoidCallback? onSwitchWallet;
  final VoidCallback? onEdit;
  final String text;
  final Color cardAccent;
  final int currentIndex;
  final int totalCount;
  final bool isTopCard;
  final bool isDraft;

  const InboxNotificationCard({
    super.key,
    required this.bankLabel,
    required this.type,
    required this.amount,
    required this.counterparty,
    this.walletName,
    this.profileName,
    this.onSwitchWallet,
    this.onEdit,
    required this.text,
    required this.cardAccent,
    this.currentIndex = 0,
    this.totalCount = 1,
    this.isTopCard = true,
    this.isDraft = false,
  });

  @override
  Widget build(BuildContext context) {
    final isIncome = type == 'income';
    final isTransfer = type == 'transfer';
    final formattedAmount = AppCurrency.of(context).format(amount);
    final amountLabel = isTransfer ? formattedAmount : (isIncome ? '+$formattedAmount' : '-$formattedAmount');
    final amountColor = isTransfer
        ? AppColors.textAccent
        : (isIncome ? AppColors.textIncome : AppColors.neoCoral);
    final tagSuffix = isDraft ? ' • DRAFT' : (isTransfer ? ' • TRANSFER' : '');

    return Container(
      decoration: BoxDecoration(
        color: AppColors.canvasCardSurface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isTopCard ? AppColors.canvasBorder : AppColors.borderSubtle,
          width: 0.8,
        ),
        boxShadow: isTopCard
            ? [
                BoxShadow(
                  color: Colors.black.withValues(alpha: AppColors.isDark ? 0.28 : 0.05),
                  blurRadius: 10,
                  offset: const Offset(0, 3),
                ),
              ]
            : null,
      ),
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  '${bankLabel.toUpperCase()}$tagSuffix',
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.8,
                    color: isTransfer
                        ? AppColors.textAccent
                        : (isIncome ? AppColors.textIncome : AppColors.textSubtle),
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 165),
                  child: InboxWalletChip(
                    walletName: walletName,
                    profileName: profileName,
                    onSwitchWallet: onSwitchWallet,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          GestureDetector(
            onTap: isTopCard ? onEdit : null,
            behavior: HitTestBehavior.opaque,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                if (amount > 0)
                  Flexible(
                    child: Text(
                      amountLabel,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                        letterSpacing: -0.5,
                        fontFeatures: const [FontFeature.tabularFigures()],
                        color: amountColor,
                      ),
                    ),
                  ),
                if (isTopCard && onEdit != null) ...[
                  const SizedBox(width: 6),
                  Icon(Icons.edit_outlined, size: 14, color: amountColor.withValues(alpha: 0.6)),
                ],
              ],
            ),
          ),
          const SizedBox(height: 4),
          Text(
            counterparty.isNotEmpty
                ? counterparty
                : (isIncome ? AppL10n.of(context).txTypeIncome : AppL10n.of(context).txTypeExpense),
            style: GoogleFonts.plusJakartaSans(fontSize: 13, fontWeight: FontWeight.w500, color: AppColors.textSubtle),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 12),
          Container(height: 0.5, color: AppColors.dividerSubtle),
          const SizedBox(height: 10),
          Text(
            text,
            style: GoogleFonts.plusJakartaSans(fontSize: 11.5, fontWeight: FontWeight.w400, color: AppColors.textMuted, height: 1.4),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }
}
