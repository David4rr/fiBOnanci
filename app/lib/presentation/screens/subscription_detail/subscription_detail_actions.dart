import 'package:flutter/material.dart';

import '../../../core/l10n/locale_notifier.dart';
import '../../../data/database/app_database.dart';
import '../../theme/app_colors.dart';
import '../../widgets/subscription_modal.dart';
import '../../widgets/common/common_widgets.dart';
import 'subscription_detail_pay_button.dart';

/// Action area for subscription detail modal:
/// Full-width Promo card, Pay CTA + Edit button row, and full-width SlideToDeleteButton.
class SubscriptionDetailActions extends StatelessWidget {
  final SubscriptionEntry subscription;
  final WalletEntry wallet;
  final VoidCallback? onEdit;

  const SubscriptionDetailActions({
    super.key,
    required this.subscription,
    required this.wallet,
    this.onEdit,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppL10n.of(context);
    final isInstallment = subscription.isInstallment;
    final editButton = SizedBox(
      width: 52,
      height: 52,
      child: Tooltip(
        message: isInstallment ? l10n.subEditInstallmentBtn : l10n.subEditBillBtn,
        child: OutlinedButton(
          style: OutlinedButton.styleFrom(
            padding: EdgeInsets.zero,
            side: BorderSide(color: AppColors.canvasBorder),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          ),
          onPressed: () {
            if (onEdit != null) {
              onEdit!();
            } else {
              Navigator.of(context).pop();
              AddSubscriptionModal.show(context, subscription: subscription);
            }
          },
          child: Icon(Icons.edit_outlined, size: 20, color: AppColors.textWhite),
        ),
      ),
    );

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SubscriptionDetailPayButton(
            subscription: subscription,
            wallet: wallet,
            trailingButton: editButton,
          ),
          const SizedBox(height: 10),
          SlideToDeleteButton(
            label: l10n.subDeleteBtn,
            onSlideComplete: () => executeDeleteSubscription(context, subscription.id),
          ),
        ],
      ),
    );
  }
}
