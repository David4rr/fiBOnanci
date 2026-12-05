import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../bloc/finance/finance_bloc.dart';
import '../../../core/l10n/locale_notifier.dart';
import '../../../core/notifications/local_notification_service.dart';
import '../../../core/storage/reminder_preferences_storage.dart';
import '../../theme/app_colors.dart';
import '../../widgets/common/common_widgets.dart';
import 'settings_style.dart';

String _billReminderLabel(dynamic l10n, int d) =>
    d == 0 ? l10n.settingsBillReminderDayH : l10n.settingsBillReminderDaysBefore(d);

class SettingsBillReminderSelector extends StatelessWidget {
  final VoidCallback? onTap;
  const SettingsBillReminderSelector({super.key, this.onTap});

  @override
  Widget build(BuildContext context) {
    final l10n = AppL10n.of(context);
    return ValueListenableBuilder<Set<int>>(
      valueListenable: ReminderPreferencesStorage.notifier,
      builder: (_, activeDays, _) {
        final sorted = activeDays.toList()..sort((a, b) => b.compareTo(a));
        final summary = sorted.map((d) => _billReminderLabel(l10n, d)).join(', ');
        return SettingsStyle.menuRow(
          key: const Key('settings_bill_reminder_toggle'),
          title: l10n.settingsBillReminderLabel,
          valueText: summary,
          valueColor: AppColors.textAccent,
          onTap: onTap,
        );
      },
    );
  }
}

class SettingsBillReminderSubPage extends StatefulWidget {
  const SettingsBillReminderSubPage({super.key});

  @override
  State<SettingsBillReminderSubPage> createState() => _SettingsBillReminderSubPageState();
}

class _SettingsBillReminderSubPageState extends State<SettingsBillReminderSubPage> {
  bool _canExactAlarm = true;
  AppLifecycleListener? _lifecycleListener;

  @override
  void initState() {
    super.initState();
    ReminderPreferencesStorage.load();
    _lifecycleListener = AppLifecycleListener(onResume: _checkExactAlarm);
    _checkExactAlarm();
  }

  @override
  void dispose() {
    _lifecycleListener?.dispose();
    super.dispose();
  }

  Future<void> _checkExactAlarm() async {
    final canExact = await LocalNotificationService.instance.canScheduleExactAlarms();
    if (mounted) setState(() => _canExactAlarm = canExact);
  }

  Future<void> _requestExactAlarm() async {
    final subs = context.read<FinanceBloc>().state.subscriptions;
    final opened = await LocalNotificationService.instance.requestExactAlarmsPermission();
    await _checkExactAlarm();
    if (!mounted) return;
    if (_canExactAlarm) {
      await LocalNotificationService.instance.syncAllSubscriptionReminders(subs);
    } else if (!opened) {
      AppSnackBar.showInfo(
        context,
        'Izin Alarm Tepat Waktu',
        message: 'Buka Pengaturan Aplikasi > Alarm & Pengingat untuk mengaktifkan jadwal tepat waktu.',
      );
    }
  }

  String _subtitleForDay(int d) =>
      d == 0 ? 'Notifikasi tepat pada hari jatuh tempo' : '$d hari sebelum tanggal jatuh tempo';

  Future<void> _onToggleDay(int d) async {
    HapticFeedback.lightImpact();
    final active = ReminderPreferencesStorage.enabledDays;
    if (active.contains(d) && active.length <= 1) {
      final l10n = AppL10n.of(context);
      AppSnackBar.showInfo(context, l10n.settingsBillReminderLabel, message: 'Minimal 1 jadwal pengingat harus tetap aktif.');
      return;
    }
    await ReminderPreferencesStorage.toggleDay(d);
    if (!mounted) return;
    final subs = context.read<FinanceBloc>().state.subscriptions;
    await LocalNotificationService.instance.syncAllSubscriptionReminders(subs);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppL10n.of(context);
    return ValueListenableBuilder<Set<int>>(
      valueListenable: ReminderPreferencesStorage.notifier,
      builder: (_, activeDays, _) {
        return ListView(
          physics: const BouncingScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(24, 12, 24, 48),
          children: [
            SettingsStyle.sectionHeader('JADWAL PENGINGAT'),
            const SizedBox(height: 6),
            for (final d in ReminderPreferencesStorage.availableOptions)
              SettingsStyle.optionRow(
                key: Key('reminder_day_chip_$d'),
                title: _billReminderLabel(l10n, d),
                subtitle: _subtitleForDay(d),
                selected: activeDays.contains(d),
                onTap: () => _onToggleDay(d),
              ),
            const SizedBox(height: 12),
            Text('Minimal 1 jadwal pengingat harus tetap aktif.', style: SettingsStyle.sub),
            if (!_canExactAlarm) ...[
              const SizedBox(height: 12),
              SettingsStyle.menuRow(
                key: const Key('settings_exact_alarm_permission_row'),
                title: 'Izin Alarm Tepat Waktu',
                valueText: 'Aktifkan',
                titleColor: AppColors.neoCoral,
                valueColor: AppColors.neoCoral,
                onTap: _requestExactAlarm,
              ),
            ],
          ],
        );
      },
    );
  }
}
