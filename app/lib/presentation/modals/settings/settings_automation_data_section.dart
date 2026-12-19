import 'package:flutter/material.dart';

import '../../../bloc/finance/finance_state.dart';
import '../../../core/l10n/locale_notifier.dart';
import '../../../core/update/app_update_service.dart';
import '../../theme/app_colors.dart';
import 'settings_backup_helper.dart';
import 'settings_bill_reminder_selector.dart';
import 'settings_language_selector.dart';
import 'settings_style.dart';
import 'settings_sub_route.dart';
import 'settings_theme_selector.dart';

class SettingsAutomationDataSection extends StatelessWidget {
  final FinanceState state;
  final ValueChanged<SettingsSubRoute> onNavigate;
  final bool isGlobal;

  const SettingsAutomationDataSection({
    super.key,
    required this.state,
    required this.onNavigate,
    this.isGlobal = true,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppL10n.of(context);
    if (isGlobal) {
      return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        SettingsStyle.sectionHeader(l10n.settingsGlobalHeader),
        const SizedBox(height: 6),
        SettingsStyle.menuRow(
          key: const Key('settings_hide_balance_row'),
          title: l10n.settingsHideBalance,
          onTap: () => onNavigate(SettingsSubRoute.hideBalance),
        ),
        SettingsStyle.menuRow(
          key: const Key('settings_refresh_rate_row'),
          title: l10n.settingsHighRefreshRate,
          onTap: () => onNavigate(SettingsSubRoute.refreshRate),
        ),
        SettingsStyle.menuRow(
          key: const Key('settings_blur_effects_row'),
          title: l10n.localeName.startsWith('en') ? 'Blur Effects' : 'Efek Blur',
          onTap: () => onNavigate(SettingsSubRoute.blurEffects),
        ),
        SettingsStyle.menuRow(
          key: const Key('settings_biometric_row'),
          title: l10n.settingsBiometricLock,
          onTap: () => onNavigate(SettingsSubRoute.biometricLock),
        ),
        SettingsStyle.menuRow(
          key: const Key('settings_privacy_screen_row'),
          title: l10n.settingsPrivacyScreen,
          onTap: () => onNavigate(SettingsSubRoute.privacyScreen),
        ),
        SettingsThemeSelector(onTap: () => onNavigate(SettingsSubRoute.theme)),
        SettingsLanguageSelector(onTap: () => onNavigate(SettingsSubRoute.language)),
        SettingsBillReminderSelector(onTap: () => onNavigate(SettingsSubRoute.billReminders)),
        SettingsStyle.menuRow(
          key: const Key('settings_encryption_status_row'),
          title: l10n.settingsEncryptionLabel,
          onTap: () => onNavigate(SettingsSubRoute.encryption),
        ),
        SettingsStyle.menuRow(
          key: const Key('settings_category_menu_row'),
          title: l10n.settingsCategoriesLabel,
          onTap: () => onNavigate(SettingsSubRoute.categories),
        ),
        SettingsStyle.menuRow(
          key: const Key('settings_notif_permission_row'),
          title: l10n.settingsNotifListenerLabel,
          onTap: () => onNavigate(SettingsSubRoute.notifListener),
        ),
        SettingsStyle.menuRow(
          key: const Key('settings_bank_apps_row'),
          title: l10n.settingsBankAppsLabel,
          onTap: () => onNavigate(SettingsSubRoute.bankApps),
        ),
        SettingsStyle.menuRow(
          key: const Key('settings_voice_ai_row'),
          title: l10n.settingsRouteVoiceAiTitle,
          onTap: () => onNavigate(SettingsSubRoute.voiceAi),
        ),
        SettingsStyle.menuRow(
          key: const Key('settings_app_update_row'),
          title: l10n.settingsAboutAppLabel,
          onTap: () => onNavigate(SettingsSubRoute.aboutApp),
        ),
      ]);
    }

    final uUpper = state.profile.username.toUpperCase();
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      SettingsStyle.sectionHeader(l10n.settingsDataBackupHeader(uUpper)),
      const SizedBox(height: 6),
      SettingsStyle.menuRow(
        key: const Key('settings_export_csv_row'),
        title: l10n.settingsExportCsv,
        onTap: () => onNavigate(SettingsSubRoute.exportData),
      ),
      SettingsStyle.menuRow(
        key: const Key('settings_export_json_row'),
        title: l10n.settingsExportJson,
        onTap: () => SettingsBackupHelper.exportJsonBackup(context, state),
      ),
      SettingsStyle.menuRow(
        key: const Key('settings_import_json_row'),
        title: l10n.settingsImportJson,
        onTap: () => SettingsBackupHelper.importJsonBackup(context, state),
      ),
      const SizedBox(height: 28),
      SettingsStyle.sectionHeader(
        l10n.settingsDangerZoneHeader(uUpper),
        color: AppColors.neoCoral.withValues(alpha: 0.85),
      ),
      const SizedBox(height: 6),
      SettingsStyle.menuRow(
        key: const Key('settings_clear_tx_row'),
        title: l10n.settingsClearTx,
        titleColor: AppColors.neoCoral,
        valueColor: AppColors.neoCoral,
        onTap: () => onNavigate(SettingsSubRoute.clearTransactions),
      ),
      SettingsStyle.menuRow(
        key: const Key('settings_delete_profile_row'),
        title: l10n.settingsDeleteProfile,
        titleColor: AppColors.neoCoral,
        valueColor: AppColors.neoCoral,
        onTap: () => onNavigate(SettingsSubRoute.deleteProfile),
      ),
      const SizedBox(height: 16),
      Text(
        'fiBOnanci v${AppUpdateService.currentVersion} • Offline',
        style: SettingsStyle.sub.copyWith(fontSize: 11, color: AppColors.textSubtle),
      ),
    ]);
  }
}
