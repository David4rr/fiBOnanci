import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/l10n/locale_notifier.dart';
import 'settings_style.dart';

class SettingsLanguageSelector extends StatelessWidget {
  final VoidCallback? onTap;
  const SettingsLanguageSelector({super.key, this.onTap});

  @override
  Widget build(BuildContext context) => SettingsStyle.menuRow(
        key: const Key('settings_language_menu_row'),
        title: AppL10n.of(context).settingsLanguageLabel,
        onTap: onTap,
      );
}

class SettingsLanguageSubPage extends StatelessWidget {
  const SettingsLanguageSubPage({super.key});

  @override
  Widget build(BuildContext context) {
    final isEnUi = AppL10n.of(context).localeName.startsWith('en');
    return ValueListenableBuilder<Locale>(
      valueListenable: localeNotifier,
      builder: (context, locale, _) {
        final code = locale.languageCode;
        return ListView(
          physics: const BouncingScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(24, 12, 24, 48),
          children: [
            SettingsStyle.sectionHeader(isEnUi ? 'CHOOSE LANGUAGE' : 'PILIH BAHASA'),
            const SizedBox(height: 6),
            SettingsStyle.optionRow(
              key: const Key('settings_language_id'),
              title: 'Bahasa Indonesia',
              subtitle: 'Indonesian • ID',
              selected: code == 'id',
              onTap: () {
                if (code == 'id') return;
                HapticFeedback.lightImpact();
                setAppLocale(const Locale('id'));
              },
            ),
            SettingsStyle.optionRow(
              key: const Key('settings_language_en'),
              title: 'English',
              subtitle: 'Inggris • EN',
              selected: code == 'en',
              onTap: () {
                if (code == 'en') return;
                HapticFeedback.lightImpact();
                setAppLocale(const Locale('en'));
              },
            ),
          ],
        );
      },
    );
  }
}
