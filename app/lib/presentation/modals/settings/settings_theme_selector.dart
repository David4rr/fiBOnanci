import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/l10n/locale_notifier.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_theme.dart';
import 'settings_style.dart';

class SettingsThemeSelector extends StatelessWidget {
  final VoidCallback? onTap;
  const SettingsThemeSelector({super.key, this.onTap});

  @override
  Widget build(BuildContext context) => SettingsStyle.menuRow(
        key: const Key('settings_theme_menu_row'),
        title: AppL10n.of(context).settingsThemeLabel,
        onTap: onTap,
      );
}

class SettingsThemeSubPage extends StatelessWidget {
  const SettingsThemeSubPage({super.key});

  @override
  Widget build(BuildContext context) {
    final l10n = AppL10n.of(context);
    final isEn = l10n.localeName.startsWith('en');
    final options = [
      (
        mode: ThemeMode.system,
        key: const Key('settings_theme_system'),
        icon: Icons.brightness_auto_rounded,
        title: l10n.settingsThemeSystem,
        subtitle: isEn ? 'Match your device appearance automatically' : 'Sesuaikan otomatis dengan pengaturan perangkat',
      ),
      (
        mode: ThemeMode.light,
        key: const Key('settings_theme_light'),
        icon: Icons.light_mode_rounded,
        title: l10n.settingsThemeLight,
        subtitle: isEn ? 'Bright Soft Sage canvas for daylight clarity' : 'Tampilan terang Soft Sage untuk kondisi cerah',
      ),
      (
        mode: ThemeMode.dark,
        key: const Key('settings_theme_dark'),
        icon: Icons.dark_mode_rounded,
        title: l10n.settingsThemeDark,
        subtitle: isEn ? 'Obsidian dark canvas with neon accents' : 'Tampilan gelap Obsidian dengan aksen lembut',
      ),
    ];

    return ValueListenableBuilder<ThemeMode>(
      valueListenable: themeModeNotifier,
      builder: (context, currentMode, _) => ListView(
        physics: const BouncingScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(24, 12, 24, 48),
        children: [
          SettingsStyle.sectionHeader(isEn ? 'CHOOSE APPEARANCE' : 'PILIH TAMPILAN'),
          const SizedBox(height: 6),
          for (final opt in options)
            _ThemeModeOptionRow(
              optionKey: opt.key,
              icon: opt.icon,
              title: opt.title,
              subtitle: opt.subtitle,
              selected: currentMode == opt.mode,
              onSelect: (origin) {
                if (currentMode == opt.mode) return;
                HapticFeedback.lightImpact();
                setAppThemeMode(opt.mode, origin: origin);
              },
            ),
        ],
      ),
    );
  }
}

class _ThemeModeOptionRow extends StatelessWidget {
  final Key optionKey;
  final IconData icon;
  final String title;
  final String subtitle;
  final bool selected;
  final ValueChanged<Offset> onSelect;

  const _ThemeModeOptionRow({
    required this.optionKey,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.selected,
    required this.onSelect,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      key: optionKey,
      behavior: HitTestBehavior.opaque,
      onTapDown: (details) => onSelect(details.globalPosition),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 13),
        child: Row(
          children: [
            Icon(
              icon,
              size: 19,
              color: selected ? AppColors.textAccent : AppColors.textMuted,
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: SettingsStyle.title.copyWith(
                      color: selected ? AppColors.textWhite : AppColors.textMuted,
                      fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(subtitle, style: SettingsStyle.sub),
                ],
              ),
            ),
            if (selected) Icon(Icons.check_rounded, size: 18, color: AppColors.textAccent),
          ],
        ),
      ),
    );
  }
}
