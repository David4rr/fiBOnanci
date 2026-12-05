import 'package:flutter/material.dart';

import '../../../bloc/finance/finance_state.dart';
import '../../../l10n/app_localizations.dart';
import '../../widgets/common/common_widgets.dart';
import 'settings_about_app_sub_page.dart';
import 'settings_automation_data_section.dart';
import 'settings_bill_reminder_selector.dart';
import 'settings_budget_cycle_section.dart';
import 'settings_category_section.dart';
import 'settings_export_sub_page.dart';
import 'settings_financial_section.dart';
import 'settings_misc_sub_pages.dart';
import 'settings_voice_ai_sub_page.dart';

export 'settings_about_app_sub_page.dart';
export 'settings_automation_data_section.dart';
export 'settings_budget_cycle_section.dart';
export 'settings_category_section.dart';
export 'settings_export_sub_page.dart';
export 'settings_financial_section.dart';
export 'settings_misc_sub_pages.dart';
export 'settings_style.dart';

enum SettingsSubRoute {
  currency('Mata Uang Utama', 'Pilih mata uang tampilan & atur kurs patokan IDR'),
  incomeTarget('Target Pemasukan Bulanan', 'Patokan rasio tagihan & tabungan di Audit Kesehatan'),
  cycleDay('Tanggal Mulai Siklus', 'Tanggal awal perhitungan siklus anggaran bulanan'),
  stsWallets('Rekening Safe-to-Spend', 'Pilih rekening yang dihitung dalam dana aman harian'),
  categories('Kategori Transaksi', 'Kelola daftar kategori pengeluaran & pemasukan'),
  bankApps('Aplikasi Bank & E-Wallet', 'Daftar aplikasi finansial yang didukung parser otomatis'),
  exportData('Ekspor Data Transaksi', 'Simpan laporan transaksi ke file CSV atau Excel (.xls)'),
  clearTransactions('Bersihkan Riwayat Transaksi', 'Hapus seluruh mutasi & reset saldo profil aktif'),
  deleteProfile('Hapus Profil', 'Hapus atau reset akun profil aktif dari perangkat'),
  voiceAi('AI Smart Voice', 'Atur Gemini API Key untuk parsing suara bebas'),
  aboutApp('Tentang Aplikasi', 'Informasi versi, lisensi, & status rilis'),
  billReminders('Pengingat Tagihan', 'Pilih jadwal notifikasi sebelum tagihan jatuh tempo');
  final String title;
  final String subtitle;
  const SettingsSubRoute(this.title, this.subtitle);

  String localizedTitle(AppLocalizations l10n) => switch (this) {
    SettingsSubRoute.currency => l10n.settingsRouteCurrencyTitle,
    SettingsSubRoute.incomeTarget => l10n.settingsRouteIncomeTargetTitle,
    SettingsSubRoute.cycleDay => l10n.settingsRouteCycleDayTitle,
    SettingsSubRoute.stsWallets => l10n.settingsRouteStsWalletsTitle,
    SettingsSubRoute.categories => l10n.settingsRouteCategoriesTitle,
    SettingsSubRoute.bankApps => l10n.settingsRouteBankAppsTitle,
    SettingsSubRoute.exportData => l10n.settingsRouteExportDataTitle,
    SettingsSubRoute.clearTransactions => l10n.settingsRouteClearTxTitle,
    SettingsSubRoute.deleteProfile => l10n.settingsRouteDeleteProfileTitle,
    SettingsSubRoute.voiceAi => l10n.settingsRouteVoiceAiTitle,
    SettingsSubRoute.aboutApp => l10n.settingsRouteAboutAppTitle,
    SettingsSubRoute.billReminders => l10n.settingsBillReminderLabel,
  };

  String localizedSubtitle(AppLocalizations l10n) => switch (this) {
    SettingsSubRoute.currency => l10n.settingsRouteCurrencySub,
    SettingsSubRoute.incomeTarget => l10n.settingsRouteIncomeTargetSub,
    SettingsSubRoute.cycleDay => l10n.settingsRouteCycleDaySub,
    SettingsSubRoute.stsWallets => l10n.settingsRouteStsWalletsSub,
    SettingsSubRoute.categories => l10n.settingsRouteCategoriesSub,
    SettingsSubRoute.bankApps => l10n.settingsRouteBankAppsSub,
    SettingsSubRoute.exportData => l10n.settingsRouteExportDataSub,
    SettingsSubRoute.clearTransactions => l10n.settingsRouteClearTxSub,
    SettingsSubRoute.deleteProfile => l10n.settingsRouteDeleteProfileSub,
    SettingsSubRoute.voiceAi => l10n.settingsRouteVoiceAiSub,
    SettingsSubRoute.aboutApp => l10n.settingsRouteAboutAppSub,
    SettingsSubRoute.billReminders => 'Pilih jadwal notifikasi sebelum tagihan jatuh tempo',
  };
}

class ProfileSettingsTab extends StatefulWidget {
  final FinanceState state;
  final SettingsSubRoute? activeRoute;
  final ValueChanged<SettingsSubRoute?>? onNavigate;

  const ProfileSettingsTab({
    super.key,
    required this.state,
    this.activeRoute,
    this.onNavigate,
  });

  @override
  State<ProfileSettingsTab> createState() => _ProfileSettingsTabState();
}

class _ProfileSettingsTabState extends State<ProfileSettingsTab> {
  SettingsSubRoute? _localRoute;
  SettingsSubRoute? _displayedSubRoute;
  bool _wasSubRouteOpen = false;
  late final PageController _pageController = PageController(initialPage: _route != null ? 1 : 0);

  SettingsSubRoute? get _route => widget.onNavigate != null ? widget.activeRoute : _localRoute;

  @override
  void initState() {
    super.initState();
    _displayedSubRoute = _route;
    _wasSubRouteOpen = _route != null;
  }

  @override
  void didUpdateWidget(covariant ProfileSettingsTab oldWidget) {
    super.didUpdateWidget(oldWidget);
    final r = _route;
    if (r != null) _displayedSubRoute = r;
    final isOpen = r != null;
    if (isOpen != _wasSubRouteOpen) {
      _wasSubRouteOpen = isOpen;
      FocusManager.instance.primaryFocus?.unfocus();
      SmoothPageView.animateTo(_pageController, isOpen ? 1 : 0);
    }
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  void _navigate(SettingsSubRoute? route) {
    FocusManager.instance.primaryFocus?.unfocus();
    if (route != null) _displayedSubRoute = route;
    if (widget.onNavigate != null) {
      widget.onNavigate!(route);
    } else {
      _wasSubRouteOpen = route != null;
      setState(() => _localRoute = route);
      SmoothPageView.animateTo(_pageController, route != null ? 1 : 0);
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = widget.state;
    final subRoute = _route ?? _displayedSubRoute;

    return SmoothPageView(
      controller: _pageController,
      children: [
        ListView(
          key: const ValueKey('settings_root'),
            physics: const BouncingScrollPhysics(),
            padding: const EdgeInsets.fromLTRB(24, 12, 24, 48),
            children: [
              SettingsAutomationDataSection(state: state, onNavigate: _navigate, isGlobal: true),
              const SizedBox(height: 28),
              SettingsFinancialSection(state: state, onNavigate: _navigate),
              SettingsBudgetCycleSection(state: state, onNavigate: _navigate),
              const SizedBox(height: 28),
              SettingsAutomationDataSection(state: state, onNavigate: _navigate, isGlobal: false),
            ],
        ),
        switch (subRoute) {
          SettingsSubRoute.currency => SettingsCurrencySubPage(key: const ValueKey('sub_currency'), state: state),
          SettingsSubRoute.incomeTarget => SettingsIncomeTargetSubPage(key: const ValueKey('sub_income'), state: state, onSaved: () => _navigate(null)),
            SettingsSubRoute.cycleDay => SettingsCycleDaySubPage(key: const ValueKey('sub_cycle'), state: state),
            SettingsSubRoute.stsWallets => SettingsStsWalletsSubPage(key: const ValueKey('sub_wallets'), state: state),
            SettingsSubRoute.categories => SettingsCategorySection(key: const ValueKey('sub_categories'), categories: state.categories),
            SettingsSubRoute.bankApps => const SettingsBankAppsSubPage(key: ValueKey('sub_banks')),
            SettingsSubRoute.exportData => SettingsExportSubPage(key: const ValueKey('sub_export'), state: state),
            SettingsSubRoute.clearTransactions => SettingsClearTxSubPage(key: const ValueKey('sub_clear'), state: state, onCleared: () => _navigate(null)),
            SettingsSubRoute.deleteProfile => SettingsDeleteProfileSubPage(key: const ValueKey('sub_delete_profile'), state: state, onDeleted: () => _navigate(null)),
            SettingsSubRoute.voiceAi => const SettingsVoiceAiSubPage(key: ValueKey('sub_voice_ai')),
            SettingsSubRoute.aboutApp => const SettingsAboutAppSubPage(key: ValueKey('sub_about_app')),
            SettingsSubRoute.billReminders => const SettingsBillReminderSubPage(key: ValueKey('sub_bill_reminders')),
            null => const SizedBox.shrink(),
        },
      ],
    );
  }
}
