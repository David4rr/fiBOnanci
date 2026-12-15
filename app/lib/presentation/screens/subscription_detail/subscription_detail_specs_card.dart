import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../../data/database/app_database.dart';
import '../../../core/l10n/locale_notifier.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_typography.dart';

/// Specification details card for subscription or installment plan.
/// Displays payment account, method, period status, and debt cycle progress.
class SubscriptionDetailSpecsCard extends StatelessWidget {
  final SubscriptionEntry subscription;
  final WalletEntry wallet;
  final NumberFormat currencyFormatter;

  const SubscriptionDetailSpecsCard({
    super.key,
    required this.subscription,
    required this.wallet,
    required this.currencyFormatter,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppL10n.of(context);
    final now = DateTime.now();
    final isPaidThisMonth = subscription.lastPaidDate != null &&
        subscription.lastPaidDate!.year == now.year &&
        subscription.lastPaidDate!.month == now.month;

    final isInstallment = subscription.isInstallment;
    final totalCycles = subscription.totalCycles ?? 0;
    final paidCycles = subscription.paidCycles;
    final isCompleted = subscription.status == 'completed' ||
        (isInstallment && totalCycles > 0 && paidCycles >= totalCycles);

    final remainingCycles = (totalCycles - paidCycles).clamp(0, totalCycles);
    final remainingCost = subscription.cost * remainingCycles;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildRow(l10n.subSpecPaymentAccount, wallet.name),
          _buildRow(l10n.subSpecCurrentBalance, currencyFormatter.format(wallet.balance)),
          _buildRow(l10n.subSpecPaymentMethod, subscription.autoDeduct ? l10n.subSpecAutoDeduct : 'Manual Transfer / QRIS'),
          _buildRow(
            l10n.subSpecPeriodStatus,
            isCompleted ? l10n.subSpecInstallmentDone : (isPaidThisMonth ? l10n.subSpecStatusPaid : l10n.subSpecStatusUnpaid),
            valueColor: (isPaidThisMonth || isCompleted) ? AppColors.textIncome : AppColors.neoCoral,
          ),
          if (isInstallment) ...[
            _buildRow(
              l10n.subSpecInstallmentPlan,
              l10n.subSpecInstallmentProgress(paidCycles, totalCycles),
              valueColor: isCompleted ? AppColors.textIncome : AppColors.neoCoral,
            ),
            const SizedBox(height: 6),
            _buildProgressBar(paidCycles: paidCycles, totalCycles: totalCycles),
            const SizedBox(height: 6),
            if (!isCompleted)
              _buildRow(l10n.subSpecRemainingPrincipal, currencyFormatter.format(remainingCost), valueColor: AppColors.neoCoral),
            if (subscription.deadlineDate != null)
              _buildRow(l10n.subSpecCompletionDate, DateFormat('MMMM yyyy', l10n.localeName).format(subscription.deadlineDate!)),
          ],
        ],
      ),
    );
  }

  Widget _buildProgressBar({required int paidCycles, required int totalCycles}) {
    final progress = totalCycles > 0 ? (paidCycles / totalCycles).clamp(0.0, 1.0) : 0.0;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(999),
          child: LinearProgressIndicator(
            value: progress,
            minHeight: 4,
            backgroundColor: AppColors.surfaceSubtle,
            valueColor: AlwaysStoppedAnimation<Color>(
              progress >= 1.0 ? AppColors.textIncome : AppColors.textAccent,
            ),
          ),
        ),
        const SizedBox(height: 6),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Builder(
              builder: (context) => Text(AppL10n.of(context).subSpecPaymentProgress, style: AppTypography.listSubtitle.copyWith(fontSize: 11)),
            ),
            Text('${(progress * 100).toInt()}%', style: AppTypography.listTitle.copyWith(fontSize: 11, fontWeight: FontWeight.w700, fontFeatures: const [FontFeature.tabularFigures()])),
          ],
        ),
      ],
    );
  }

  static Widget _buildRow(String label, String value, {Color? valueColor}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          Text(label, style: AppTypography.listSubtitle.copyWith(fontSize: 12.5)),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.end,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppTypography.listTitle.copyWith(
                color: valueColor ?? AppColors.textWhite,
                fontSize: 12.5,
                fontWeight: FontWeight.w600,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
