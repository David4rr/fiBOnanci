import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../core/l10n/locale_notifier.dart';
import '../../../data/database/app_database.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_typography.dart';
import '../../widgets/common/common_widgets.dart';
import '../../widgets/pocket_card_theme.dart';
import '../../widgets/pocket_transaction_tile.dart';
import '../add_pocket_modal.dart';
import 'isometric_vault_lottie.dart';
import 'pocket_celengan_banners.dart';
import 'pocket_detail_views.dart';

class PocketDetailTab extends StatelessWidget {
  final PocketEntry pocket;
  final Color pocketColor;
  final PocketCardThemeConfig? themeConfig;
  final List<TransactionEntry> transactions;
  final List<WalletEntry> wallets;
  final NumberFormat currencyFormatter;
  final ScrollController? scrollController;
  final VoidCallback onDeposit;
  final VoidCallback onWithdraw;
  final ValueChanged<TransactionEntry>? onEditTransaction;

  const PocketDetailTab({
    super.key,
    required this.pocket,
    required this.pocketColor,
    this.themeConfig,
    required this.transactions,
    required this.wallets,
    required this.currencyFormatter,
    this.scrollController,
    required this.onDeposit,
    required this.onWithdraw,
    this.onEditTransaction,
  });

  @override
  Widget build(BuildContext context) {
    final safeCurrent = pocket.currentAmount.isFinite ? pocket.currentAmount : 0.0;
    final target = pocket.targetAmount;
    final hasTarget = target != null && target.isFinite && target > 0;
    final hasWishImage = pocket.type == 'goal' &&
        pocket.imagePath != null &&
        pocket.imagePath!.isNotEmpty;
    final isGoalReached = hasTarget && safeCurrent >= target;

    return SingleChildScrollView(
      controller: scrollController,
      physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
      padding: EdgeInsets.fromLTRB(20, 4 + FloatingTopBarInset.topOf(context), 20, 24 + MediaQuery.of(context).viewInsets.bottom),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          RepaintBoundary(
            child: PocketDetailHeader(
              pocket: pocket,
              themeConfig: themeConfig,
              currencyFormatter: currencyFormatter,
              transactions: transactions,
            ),
          ),
          if (hasTarget) ...[
            const SizedBox(height: 14),
            IsometricVaultLottieCard(
              key: const Key('isometric_vault_lottie_card'),
              progress: (safeCurrent / target).clamp(0.0, 1.0),
              accentColor: pocketColor,
              isGoalReached: isGoalReached,
            ),
          ],
          if (hasWishImage) ...[
            const SizedBox(height: 14),
            PocketWishCoverBanner(pocket: pocket),
          ],
          if (isGoalReached) ...[
            const SizedBox(height: 14),
            PocketGoalReachedBanner(pocketName: pocket.name),
          ],
          const SizedBox(height: 20),
          PocketDetailActions(
            pocket: pocket,
            onDeposit: onDeposit,
            onWithdraw: onWithdraw,
          ),
          const SizedBox(height: 22),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Text(AppL10n.of(context).pocketHistoryTitle, style: AppTypography.sectionTitle.copyWith(fontSize: 15.5)),
              ),
              if (transactions.isNotEmpty)
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(color: AppColors.canvasInputSearch, borderRadius: BorderRadius.circular(8)),
                  child: Text(AppL10n.of(context).pocketMutationsCount(transactions.length), style: TextStyle(color: AppColors.textMuted, fontSize: 11, fontWeight: FontWeight.w600)),
                ),
            ],
          ),
          const SizedBox(height: 12),
          if (transactions.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 16),
              child: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: AppColors.surfaceSubtle,
                        border: Border.all(color: AppColors.borderSubtle),
                      ),
                      child: Center(
                        child: Icon(Icons.receipt_long_outlined, size: 20, color: AppColors.textSubtle),
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(AppL10n.of(context).pocketHistoryEmpty, style: AppTypography.listSubtitle, textAlign: TextAlign.center),
                  ],
                ),
              ),
            )
          else
            ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: transactions.length,
              separatorBuilder: (context, index) => const SizedBox(height: 8),
              itemBuilder: (context, index) => PocketTransactionTile(
                transaction: transactions[index],
                wallets: wallets,
                currencyFormatter: currencyFormatter,
                onTap: onEditTransaction != null
                    ? () => onEditTransaction!(transactions[index])
                    : null,
              ),
            ),
          const SizedBox(height: 14),
          OutlinedButton.icon(
            onPressed: () => AddPocketModal.show(context, editingPocket: pocket),
            style: OutlinedButton.styleFrom(
              minimumSize: const Size(double.infinity, 46),
              side: BorderSide(color: AppColors.canvasBorder),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            ),
            icon: Icon(Icons.edit_outlined, size: 16, color: AppColors.textWhite),
            label: Text(AppL10n.of(context).pocketEditBtn, style: AppTypography.listTitle.copyWith(fontSize: 13.5)),
          ),
          const SizedBox(height: 14),
          SlideToDeleteButton(
            label: AppL10n.of(context).pocketDeleteLabel,
            onSlideComplete: () => showPocketDeleteDialog(context, pocket),
          ),
        ],
      ),
    );
  }
}
