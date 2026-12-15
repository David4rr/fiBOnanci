import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../bloc/finance/finance_bloc.dart';
import '../../../bloc/finance/finance_event.dart';
import '../../../bloc/finance/finance_state.dart';
import '../../../core/l10n/locale_notifier.dart';
import '../../../core/notification_parser/bank_presets.dart';
import '../../theme/app_colors.dart';
import 'settings_style.dart';

export 'settings_delete_profile_sub_page.dart';

class SettingsBankAppsSubPage extends StatelessWidget {
  const SettingsBankAppsSubPage({super.key});

  static Color _dotColor(String hex) {
    final parsed = int.tryParse(hex.replaceFirst('#', ''), radix: 16);
    return parsed != null ? Color(parsed | 0xFF000000) : AppColors.textAccent;
  }

  Widget _buildRow(BankAppPreset preset) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 11),
        child: Row(
          children: [
            Container(
              width: 8,
              height: 8,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: _dotColor(preset.colorHex),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                preset.name,
                style: SettingsStyle.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
          ],
        ),
      );

  @override
  Widget build(BuildContext context) {
    final banks = kPopularBankAppPresets.where((p) => p.type == 'bank');
    final ewallets = kPopularBankAppPresets.where((p) => p.type != 'bank');
    return ListView(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(24, 12, 24, 48),
      children: [
        SettingsStyle.sectionHeader('BANK'),
        const SizedBox(height: 6),
        for (final preset in banks) _buildRow(preset),
        const SizedBox(height: 24),
        SettingsStyle.sectionHeader('E-WALLET'),
        const SizedBox(height: 6),
        for (final preset in ewallets) _buildRow(preset),
      ],
    );
  }
}

class SettingsClearTxSubPage extends StatelessWidget {
  final FinanceState state;
  final VoidCallback onCleared;
  const SettingsClearTxSubPage({super.key, required this.state, required this.onCleared});
  @override
  Widget build(BuildContext context) {
    final l10n = AppL10n.of(context);
    return ListView(padding: const EdgeInsets.fromLTRB(24, 16, 24, 48), children: [
      Text(l10n.settingsClearTxDesc(state.profile.username), style: SettingsStyle.title),
      const SizedBox(height: 20),
      GestureDetector(
        key: const Key('settings_confirm_clear_tx_button'),
        onTap: () {
          context.read<FinanceBloc>().add(ClearProfileTransactionsEvent(state.profile.id));
          onCleared();
        },
        child: Text(l10n.settingsClearTxConfirm, style: SettingsStyle.accent.copyWith(color: AppColors.neoCoral)),
      ),
    ]);
  }
}
