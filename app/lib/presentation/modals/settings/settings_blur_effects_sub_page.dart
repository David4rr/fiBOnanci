import 'package:flutter/material.dart';

import '../../../core/l10n/locale_notifier.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_theme.dart';
import 'settings_style.dart';

class SettingsBlurEffectsSubPage extends StatelessWidget {
  const SettingsBlurEffectsSubPage({super.key});

  @override
  Widget build(BuildContext context) {
    final isEn = AppL10n.of(context).localeName.startsWith('en');
    return ValueListenableBuilder<bool>(
      valueListenable: blurEffectsEnabledNotifier,
      builder: (context, enabled, _) {
        final statusColor = enabled ? AppColors.textIncome : AppColors.textMuted;
        final statusLabel = enabled ? (isEn ? 'Active' : 'Aktif') : (isEn ? 'Off' : 'Nonaktif');

        return ListView(
          physics: const BouncingScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(24, 12, 24, 48),
          children: [
            SettingsStyle.sectionHeader(isEn ? 'VISUAL EFFECTS' : 'EFEK VISUAL'),
            const SizedBox(height: 6),
            SettingsStyle.switchRow(
              switchKey: const Key('settings_blur_effects_switch'),
              title: isEn ? 'Blur Effects' : 'Efek Blur',
              value: enabled,
              onChanged: setBlurEffectsEnabled,
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                Container(
                  width: 6,
                  height: 6,
                  decoration: BoxDecoration(shape: BoxShape.circle, color: statusColor),
                ),
                const SizedBox(width: 7),
                Text(
                  statusLabel,
                  style: SettingsStyle.sub.copyWith(fontSize: 11.5, fontWeight: FontWeight.w600, color: statusColor),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Text(
              isEn
                  ? 'Adds extra translucent blur effects across the app. Currently applied as a transparent progressive blur behind the status bar so time and icons stay readable over scrolling content.'
                  : 'Menambahkan efek blur tambahan pada tampilan aplikasi. Saat ini diterapkan pada status bar transparan dengan progresive blur agar jam dan ikon tetap terbaca jelas di atas konten yang digulir.',
              style: SettingsStyle.sub.copyWith(fontSize: 12.5, height: 1.5),
            ),
            const SizedBox(height: 12),
            Text(
              isEn
                  ? 'Note: Turn off to save battery or keep rendering lighter on lower-end devices.'
                  : 'Catatan: Matikan jika ingin menghemat baterai atau menjaga performa lebih ringan di perangkat spesifikasi rendah.',
              style: SettingsStyle.sub.copyWith(fontSize: 11.5, color: AppColors.textSubtle, height: 1.45),
            ),
          ],
        );
      },
    );
  }
}
