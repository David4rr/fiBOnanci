import '../../../core/services/runtime_env.dart';
import 'package:flutter/material.dart';

import '../../../bloc/finance/finance_state.dart';
import '../../../core/l10n/locale_notifier.dart';
import '../../../core/native_bridge/notification_bridge.dart';
import '../../../core/storage/notification_preferences_storage.dart';
import '../../../core/storage/voice_ai_settings_storage.dart';
import '../../theme/app_colors.dart';
import '../../widgets/common/common_widgets.dart';
import '../notification_permission_modal.dart';
import 'settings_style.dart';

/// Minimalist diagnostics and configuration sub-page for Android push ingestion.
class SettingsNotifListenerSubPage extends StatefulWidget {
  final FinanceState state;

  const SettingsNotifListenerSubPage({super.key, required this.state});

  @override
  State<SettingsNotifListenerSubPage> createState() => _SettingsNotifListenerSubPageState();
}

class _SettingsNotifListenerSubPageState extends State<SettingsNotifListenerSubPage> {
  ListenerDiagnostics _diag = const ListenerDiagnostics.unsupported();
  bool _loading = true;
  late final AppLifecycleListener _lifecycle;

  @override
  void initState() { super.initState(); _lifecycle = AppLifecycleListener(onResume: _refresh); _refresh(); }

  @override
  void dispose() { _lifecycle.dispose(); super.dispose(); }

  Future<void> _refresh() async {
    await NotificationPreferencesStorage.load();
    final diag = await NotificationBridge.getDiagnostics();
    if (!mounted) return;
    setState(() { _diag = diag; _loading = false; });
  }

  bool get _supportsAndroidListener =>
      _diag.isAndroid || RuntimeEnv.isAndroidOrTest;

  (String label, String detail, Color color) _statusMeta(bool isEn) {
    if (!_supportsAndroidListener) {
      return (
        isEn ? 'Android Only' : 'Hanya Android',
        isEn ? 'Automatic bank notification capture is available on Android devices.' : 'Pencatatan otomatis notifikasi hanya tersedia di Android.',
        AppColors.textSubtle,
      );
    }
    if (_loading) return (isEn ? 'Checking status...' : 'Memeriksa status...', '', AppColors.textSubtle);
    if (_diag.error != null) {
      return (isEn ? 'Status Unavailable' : 'Status Tidak Terbaca', isEn ? 'Could not read listener state (${_diag.error}).' : 'Gagal memeriksa status layanan (${_diag.error}).', AppColors.neoCoral);
    }
    if (!_diag.permissionGranted) {
      return (isEn ? 'Permission Not Active' : 'Izin Belum Aktif', isEn ? 'Enable notification access so incoming receipts can be read locally.' : 'Aktifkan akses notifikasi agar transaksi terbaca otomatis secara lokal.', AppColors.neoCoral);
    }
    if (!_diag.listenerConnected) {
      return (isEn ? 'Needs Reconnect' : 'Perlu Sambung Ulang', isEn ? 'Permission is granted, but Android paused the background listener.' : 'Izin aktif, namun sistem Android menjeda layanan di latar belakang.', AppColors.neoChartreuse);
    }
    final queued = _diag.pendingQueueCount;
    final detail = queued > 0
        ? (isEn ? '$queued queued item(s) waiting to sync.' : '$queued notifikasi menunggu disinkronkan.')
        : (isEn ? 'Listening offline on-device.' : 'Aktif memantau notifikasi 100% offline.');
    return (isEn ? 'Connected' : 'Terhubung', detail, AppColors.neoMint);
  }

  Future<void> _handlePrimaryAction(bool isEn) async {
    if (!_diag.permissionGranted) {
      await NotificationBridge.openPermissionSettings();
      return;
    }
    final ok = await NotificationBridge.requestRebind();
    await _refresh();
    if (!mounted) return;
    if (ok) {
      AppSnackBar.showSuccess(context, isEn ? 'Reconnect requested' : 'Permintaan sambung ulang dikirim');
    } else {
      await NotificationBridge.openPermissionSettings();
    }
  }

  Widget _toggleBlock({
    required Key switchKey,
    required String title,
    required String subtitle,
    required bool value,
    required ValueChanged<bool> onChanged,
  }) =>
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SettingsStyle.switchRow(switchKey: switchKey, title: title, value: value, onChanged: onChanged),
          Text(subtitle, style: SettingsStyle.sub),
        ],
      );

  @override
  Widget build(BuildContext context) {
    final isEn = AppL10n.of(context).localeName.startsWith('en');
    final (label, detail, dotColor) = _statusMeta(isEn);
    final showAndroidControls = _supportsAndroidListener;
    final connectedWallets = widget.state.wallets.where((w) => w.type != 'cash').toList();

    return ListView(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(24, 12, 24, 48),
      children: [
        SettingsStyle.sectionHeader(isEn ? 'CONNECTION STATUS' : 'STATUS KONEKSI'),
        const SizedBox(height: 10),
        Row(
          children: [
            Container(width: 8, height: 8, decoration: BoxDecoration(color: dotColor, shape: BoxShape.circle)),
            const SizedBox(width: 10),
            Expanded(child: Text(label, style: SettingsStyle.title)),
          ],
        ),
        if (detail.isNotEmpty) Padding(padding: const EdgeInsets.only(top: 4), child: Text(detail, style: SettingsStyle.sub)),
        if (showAndroidControls && !_loading && (!_diag.permissionGranted || !_diag.listenerConnected)) ...[
          const SizedBox(height: 14),
          PrimaryActionButton(
            text: _diag.permissionGranted
                ? (isEn ? 'Reconnect Listener' : 'Sambung Ulang Listener')
                : (isEn ? 'Open Notification Access' : 'Buka Izin Notifikasi'),
            onPressed: () => _handlePrimaryAction(isEn),
          ),
        ],
        const SizedBox(height: 28),
        SettingsStyle.sectionHeader(isEn ? 'RECORDING BEHAVIOR' : 'PERILAKU PENCATATAN'),
        const SizedBox(height: 6),
        ValueListenableBuilder<bool>(
          valueListenable: NotificationPreferencesStorage.reviewFirstNotifier,
          builder: (_, reviewFirst, _) => _toggleBlock(
            switchKey: const Key('notif_review_first_switch'),
            title: isEn ? 'Review Before Saving' : 'Review Dulu Sebelum Catat',
            subtitle: isEn
                ? 'Hold incoming receipts as drafts in Inbox until you swipe right to confirm.'
                : 'Simpan notifikasi sebagai draft di Inbox sampai Anda geser kanan untuk mencatat.',
            value: reviewFirst,
            onChanged: NotificationPreferencesStorage.setReviewFirstMode,
          ),
        ),
        const SizedBox(height: 14),
        ValueListenableBuilder<bool>(
          valueListenable: NotificationPreferencesStorage.aiFallbackNotifier,
          builder: (_, aiEnabled, _) => _toggleBlock(
            switchKey: const Key('notif_ai_fallback_switch'),
            title: isEn ? 'AI Assist for Unknown Formats' : 'Bantuan AI Format Tidak Dikenali',
            subtitle: VoiceAiSettingsStorage.isActive
                ? (isEn ? 'Used only when standard bank patterns fail (OTP and promos remain blocked).' : 'Dipakai hanya saat pola bank standar gagal (OTP & promo tetap diblokir).')
                : (isEn ? 'Activate AI Smart Voice first to enable fallback parsing.' : 'Aktifkan AI Smart Voice terlebih dulu untuk memakai bantuan ini.'),
            value: aiEnabled,
            onChanged: NotificationPreferencesStorage.setAiFallbackEnabled,
          ),
        ),
        if (showAndroidControls) ...[
          const SizedBox(height: 28),
          SettingsStyle.sectionHeader(isEn ? 'RELIABILITY' : 'KEANDALAN'),
          const SizedBox(height: 6),
          SettingsStyle.menuRow(
            key: const Key('notif_battery_opt_row'),
            title: isEn ? 'Battery Optimization' : 'Optimasi Baterai',
            valueText: _diag.batteryOptimizationIgnored
                ? (isEn ? 'Unrestricted' : 'Tidak Dibatasi')
                : (isEn ? 'Restricted' : 'Dibatasi'),
            valueColor: _diag.batteryOptimizationIgnored ? AppColors.neoMint : AppColors.neoCoral,
            onTap: () => NotificationBridge.openBatteryOptimizationSettings(),
          ),
          SettingsStyle.menuRow(
            key: const Key('notif_setup_guide_row'),
            title: isEn ? 'Setup Guide & Android 13+ Tips' : 'Panduan Izin & Tips Android 13+',
            onTap: () => NotificationPermissionModal.show(context),
          ),
        ],
        const SizedBox(height: 14),
        if (connectedWallets.isNotEmpty) ...[
          SettingsStyle.sectionHeader(isEn ? 'TRACKED WALLETS' : 'DOMPET TERDETEKSI'),
          const SizedBox(height: 8),
          for (final w in connectedWallets)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: Text(w.accountNumber?.isNotEmpty == true ? '${w.name} • ${w.accountNumber}' : w.name, style: SettingsStyle.sub.copyWith(color: AppColors.textPrimary, fontSize: 13)),
            ),
        ],
      ],
    );
  }
}
