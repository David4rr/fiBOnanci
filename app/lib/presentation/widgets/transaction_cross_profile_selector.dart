import 'package:flutter/material.dart';
import '../../core/l10n/locale_notifier.dart';
import '../../data/database/app_database.dart';
import '../theme/app_colors.dart';
import 'common/common_widgets.dart';

/// Minimalist hairline divider with centered down-arrow connecting Dari → Ke rows.
class TransferFlowDivider extends StatelessWidget {
  const TransferFlowDivider({super.key});

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(child: Container(height: 0.8, color: AppColors.borderSubtle)),
      const Padding(
        padding: EdgeInsets.symmetric(horizontal: 10),
        child: Icon(Icons.keyboard_arrow_down_rounded, size: 16, color: AppColors.neoCyan),
      ),
      Expanded(child: Container(height: 0.8, color: AppColors.borderSubtle)),
    ],
  );
}

class TransactionTransferDestinationSelector extends StatelessWidget {
  final List<ProfileEntry> profiles;
  final ProfileEntry currentProfile;
  final String selectedTargetProfileId;
  final ValueChanged<String> onTargetProfileChanged;
  final String? selectedDestinationWalletId;
  final List<WalletEntry> destinationWallets;
  final ValueChanged<String?> onDestinationWalletChanged;
  final String? sourceWalletName;

  const TransactionTransferDestinationSelector({
    super.key,
    required this.profiles,
    required this.currentProfile,
    required this.selectedTargetProfileId,
    required this.onTargetProfileChanged,
    required this.selectedDestinationWalletId,
    required this.destinationWallets,
    required this.onDestinationWalletChanged,
    this.sourceWalletName,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppL10n.of(context);
    final showProfilePicker = profiles.length > 1;
    final isCrossProfile = selectedTargetProfileId != currentProfile.id;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const TransferFlowDivider(),
        const SizedBox(height: 10),
        if (showProfilePicker) ...[
          AppDropdownField<String>(
            value: selectedTargetProfileId,
            hintText: 'Pilih Profil',
            onChanged: onTargetProfileChanged,
            options: profiles.map((p) {
              final isCurrent = p.id == currentProfile.id;
              return AppDropdownOption<String>(
                value: p.id,
                label: isCurrent ? 'Profil: ${p.username} (Profil Ini)' : 'Profil: ${p.username} (Lintas Profil)',
                accentColor: isCurrent ? AppColors.textIncome : AppColors.textAccent,
                leading: Icon(isCurrent ? Icons.person_rounded : Icons.swap_horiz_rounded, size: 18, color: isCurrent ? AppColors.textIncome : AppColors.textAccent),
              );
            }).toList(),
          ),
          const SizedBox(height: 12),
        ],
        QuickWalletRow(
          label: l10n.txQuickTransferTo,
          trailingHint: (!isCrossProfile && sourceWalletName != null) ? l10n.txQuickSourceHidden(sourceWalletName!) : null,
          wallets: destinationWallets,
          selectedWalletId: selectedDestinationWalletId,
          activeBackgroundColor: isCrossProfile ? AppColors.textAccent : AppColors.neoCyan,
          trailingBadgeText: isCrossProfile ? '• Masuk Kas' : null,
          onSelected: onDestinationWalletChanged,
        ),
      ],
    );
  }
}
