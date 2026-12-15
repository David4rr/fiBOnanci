import 'package:flutter/material.dart';
import '../../widgets/common/common_widgets.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../bloc/finance/finance_bloc.dart';
import '../../../bloc/finance/finance_event.dart';
import '../../../bloc/finance/finance_state.dart';
import '../../../core/l10n/locale_notifier.dart';
import '../../../core/native_bridge/security_bridge.dart';
import '../../theme/app_colors.dart';
import 'settings_style.dart';

class _SettingsToggleDetailView extends StatelessWidget {
  final Key switchKey;
  final String sectionTitle;
  final String switchTitle;
  final String description;
  final String? footnote;
  final bool value;
  final ValueChanged<bool> onChanged;

  const _SettingsToggleDetailView({
    required this.switchKey,
    required this.sectionTitle,
    required this.switchTitle,
    required this.description,
    this.footnote,
    required this.value,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    final isEn = AppL10n.of(context).localeName.startsWith('en');
    final statusColor = value ? AppColors.textIncome : AppColors.textMuted;
    final statusLabel = value ? (isEn ? 'Active' : 'Aktif') : (isEn ? 'Off' : 'Nonaktif');

    return ListView(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(24, 12, 24, 48),
      children: [
        SettingsStyle.sectionHeader(sectionTitle),
        const SizedBox(height: 6),
        SettingsStyle.switchRow(
          switchKey: switchKey,
          title: switchTitle,
          value: value,
          onChanged: onChanged,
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
        Text(description, style: SettingsStyle.sub.copyWith(fontSize: 12.5, height: 1.5)),
        if (footnote != null) ...[
          const SizedBox(height: 12),
          Text(footnote!, style: SettingsStyle.sub.copyWith(fontSize: 11.5, color: AppColors.textSubtle, height: 1.45)),
        ],
      ],
    );
  }
}

class SettingsHideBalanceSubPage extends StatelessWidget {
  final FinanceState state;
  const SettingsHideBalanceSubPage({super.key, required this.state});

  @override
  Widget build(BuildContext context) {
    final l10n = AppL10n.of(context);
    final isEn = l10n.localeName.startsWith('en');
    return _SettingsToggleDetailView(
      switchKey: const Key('settings_privacy_switch'),
      sectionTitle: isEn ? 'PRIVACY DISPLAY' : 'PRIVASI TAMPILAN',
      switchTitle: l10n.settingsHideBalance,
      value: state.isBalanceHidden,
      onChanged: (v) => context.read<FinanceBloc>().add(ToggleBalanceVisibilityEvent(v)),
      description: isEn
          ? 'Replaces balance figures on Dashboard, Wallets, and Reports with dots so nearby people cannot read your numbers.'
          : 'Mengganti tampilan nominal saldo di Dashboard, Rekening, dan Laporan dengan titik agar aman dari pandangan sekitar.',
      footnote: isEn
          ? 'Tip: Tap the eye icon beside any masked balance to peek at it individually.'
          : 'Tips: Ketuk ikon mata di samping nominal tertentu untuk mengintip satu per satu.',
    );
  }
}

class SettingsRefreshRateSubPage extends StatelessWidget {
  final FinanceState state;
  const SettingsRefreshRateSubPage({super.key, required this.state});

  @override
  Widget build(BuildContext context) {
    final l10n = AppL10n.of(context);
    final isEn = l10n.localeName.startsWith('en');
    return _SettingsToggleDetailView(
      switchKey: const Key('settings_refresh_rate_switch'),
      sectionTitle: isEn ? 'PERFORMANCE' : 'PERFORMA LAYAR',
      switchTitle: l10n.settingsHighRefreshRate,
      value: state.isHighRefreshRate,
      onChanged: (v) => context.read<FinanceBloc>().add(SetHighRefreshRateEvent(v)),
      description: isEn
          ? 'Requests the highest refresh rate supported by your device (up to 120Hz) for smoother scrolling and card transitions.'
          : 'Mengaktifkan refresh rate tertinggi yang didukung perangkat (hingga 120Hz) agar guliran dan transisi kartu terasa lebih mulus.',
      footnote: isEn
          ? 'Note: Turn off if you prefer slightly lower battery usage.'
          : 'Catatan: Matikan jika ingin menghemat sedikit konsumsi baterai.',
    );
  }
}

class SettingsSecurityToggleSubPage extends StatefulWidget {
  final bool isBiometric;
  const SettingsSecurityToggleSubPage({super.key, required this.isBiometric});

  @override
  State<SettingsSecurityToggleSubPage> createState() => _SettingsSecurityToggleSubPageState();
}

class _SettingsSecurityToggleSubPageState extends State<SettingsSecurityToggleSubPage> {
  bool _enabled = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final sec = await SecurityBridge.getSecuritySettings();
      if (!mounted) return;
      setState(() => _enabled = widget.isBiometric ? sec.biometricLockEnabled : sec.privacyScreenEnabled);
    } on SecurityVaultException {
      if (!mounted) return;
      AppSnackBar.showError(context, 'Gagal membaca status keamanan perangkat.');
    }
  }

  Future<void> _toggle(bool v) async {
    try {
      if (widget.isBiometric) {
        if (v && !await SecurityBridge.authenticateBiometric(reason: 'Konfirmasi untuk mengaktifkan Kunci Biometrik / PIN')) return;
        await SecurityBridge.setBiometricLockEnabled(v);
      } else {
        await SecurityBridge.setPrivacyScreenEnabled(v);
      }
      if (mounted) setState(() => _enabled = v);
    } on SecurityVaultException {
      if (!mounted) return;
      AppSnackBar.showError(context, 'Gagal menyimpan pengaturan keamanan perangkat.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppL10n.of(context);
    final isEn = l10n.localeName.startsWith('en');
    return _SettingsToggleDetailView(
      switchKey: Key(widget.isBiometric ? 'settings_biometric_switch' : 'settings_privacy_screen_switch'),
      sectionTitle: isEn ? 'DEVICE SECURITY' : 'KEAMANAN PERANGKAT',
      switchTitle: widget.isBiometric ? l10n.settingsBiometricLock : l10n.settingsPrivacyScreen,
      value: _enabled,
      onChanged: _toggle,
      description: widget.isBiometric
          ? (isEn
              ? 'Requires fingerprint, face unlock, or your device PIN before anyone can open fiBOnanci.'
              : 'Meminta sidik jari, pengenalan wajah, atau PIN perangkat setiap kali fiBOnanci dibuka.')
          : (isEn
              ? 'Blurs or hides the app preview when switching apps (Recent Apps) and prevents accidental screenshots on Android.'
              : 'Menyembunyikan pratinjau layar saat berpindah aplikasi (Recent Apps) serta mencegah tangkapan layar pada Android.'),
    );
  }
}
