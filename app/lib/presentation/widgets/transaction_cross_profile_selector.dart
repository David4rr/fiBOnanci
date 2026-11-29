import 'package:flutter/material.dart';
import '../../data/database/app_database.dart';
import '../theme/app_colors.dart';
import '../theme/app_typography.dart';
import 'common/common_widgets.dart';

class TransactionTransferDestinationSelector extends StatelessWidget {
  final List<ProfileEntry> profiles;
  final ProfileEntry currentProfile;
  final String selectedTargetProfileId;
  final ValueChanged<String> onTargetProfileChanged;
  final String? selectedDestinationWalletId;
  final List<WalletEntry> destinationWallets;
  final ValueChanged<String?> onDestinationWalletChanged;

  const TransactionTransferDestinationSelector({
    super.key,
    required this.profiles,
    required this.currentProfile,
    required this.selectedTargetProfileId,
    required this.onTargetProfileChanged,
    required this.selectedDestinationWalletId,
    required this.destinationWallets,
    required this.onDestinationWalletChanged,
  });

  @override
  Widget build(BuildContext context) {
    final showProfilePicker = profiles.length > 1;
    final isCrossProfile = selectedTargetProfileId != currentProfile.id;
    final targetProfile = profiles.firstWhere(
      (p) => p.id == selectedTargetProfileId,
      orElse: () => currentProfile,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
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
        AppDropdownField<String>(
          value: selectedDestinationWalletId,
          hintText: isCrossProfile ? 'Pilih Rekening di ${targetProfile.username}' : 'Pilih Rekening Tujuan',
          onChanged: onDestinationWalletChanged,
          options: destinationWallets.map((w) => AppDropdownOption<String>(
            value: w.id,
            label: w.name,
            accentColor: isCrossProfile ? AppColors.textAccent : AppColors.neoCyan,
            leading: Icon(Icons.account_balance_wallet_outlined, size: 18, color: isCrossProfile ? AppColors.textAccent : AppColors.neoCyan),
            trailing: isCrossProfile ? Text('• Masuk Kas', style: AppTypography.listSubtitle.copyWith(fontSize: 11, color: AppColors.textIncome)) : null,
          )).toList(),
        ),
      ],
    );
  }
}
