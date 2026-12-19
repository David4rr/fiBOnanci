import '../../../l10n/app_localizations.dart';

enum SettingsSubRoute {
  hideBalance('Samarkan Nominal Saldo', 'Sembunyikan nominal sensitif di layar utama'),
  refreshRate('Mode Layar 120Hz', 'Animasi lebih halus di layar dengan refresh rate tinggi'),
  blurEffects('Efek Blur', 'Efek blur tambahan untuk status bar transparan progresive blur'),
  biometricLock('Kunci Biometrik / PIN', 'Amankan akses aplikasi dengan sidik jari, wajah, atau PIN'),
  privacyScreen('Pelindung Layar Privasi', 'Sembunyikan pratinjau aplikasi di Recent Apps'),
  theme('Tema Tampilan', 'Pilih mode terang, gelap, atau ikuti sistem'),
  language('Bahasa Aplikasi', 'Pilih bahasa antarmuka aplikasi'),
  encryption('Enkripsi Database', 'Informasi perlindungan data lokal terenkripsi'),
  currency('Mata Uang Utama', 'Pilih mata uang tampilan & atur kurs patokan IDR'),
  incomeTarget('Target Pemasukan Bulanan', 'Patokan rasio tagihan & tabungan di Audit Kesehatan'),
  cycleDay('Tanggal Mulai Siklus', 'Tanggal awal perhitungan siklus anggaran bulanan'),
  stsWallets('Rekening Safe-to-Spend', 'Pilih rekening yang dihitung dalam dana aman harian'),
  categories('Kategori Transaksi', 'Kelola daftar kategori pengeluaran & pemasukan'),
  notifListener('Listener Notifikasi Bank', 'Status koneksi, mode review, dan pemecahan masalah'),
  bankApps('Aplikasi Bank & E-Wallet', 'Daftar aplikasi finansial yang didukung parser otomatis'),
  exportData('Ekspor Data Transaksi', 'Simpan laporan transaksi ke file CSV atau Excel (.xls)'),
  clearTransactions('Bersihkan Riwayat Transaksi', 'Hapus seluruh mutasi & reset saldo profil aktif'),
  deleteProfile('Hapus Profil', 'Hapus atau reset akun profil aktif dari perangkat'),
  voiceAi('Tanya AI', 'Atur penyedia API AI (Gemini, Grok, OpenAI, dll.)'),
  aboutApp('Tentang Aplikasi', 'Informasi versi, lisensi, & status rilis'),
  billReminders('Pengingat Tagihan', 'Pilih jadwal notifikasi sebelum tagihan jatuh tempo');

  final String title;
  final String subtitle;
  const SettingsSubRoute(this.title, this.subtitle);

  String localizedTitle(AppLocalizations l10n) => switch (this) {
        SettingsSubRoute.hideBalance => l10n.settingsHideBalance,
        SettingsSubRoute.refreshRate => l10n.settingsHighRefreshRate,
        SettingsSubRoute.blurEffects => l10n.localeName.startsWith('en') ? 'Blur Effects' : 'Efek Blur',
        SettingsSubRoute.biometricLock => l10n.settingsBiometricLock,
        SettingsSubRoute.privacyScreen => l10n.settingsPrivacyScreen,
        SettingsSubRoute.theme => l10n.settingsThemeLabel,
        SettingsSubRoute.language => l10n.settingsLanguageLabel,
        SettingsSubRoute.encryption => l10n.settingsEncryptionLabel,
        SettingsSubRoute.currency => l10n.settingsRouteCurrencyTitle,
        SettingsSubRoute.incomeTarget => l10n.settingsRouteIncomeTargetTitle,
        SettingsSubRoute.cycleDay => l10n.settingsRouteCycleDayTitle,
        SettingsSubRoute.stsWallets => l10n.settingsRouteStsWalletsTitle,
        SettingsSubRoute.categories => l10n.settingsRouteCategoriesTitle,
        SettingsSubRoute.notifListener => l10n.settingsNotifListenerLabel,
        SettingsSubRoute.bankApps => l10n.settingsRouteBankAppsTitle,
        SettingsSubRoute.exportData => l10n.settingsRouteExportDataTitle,
        SettingsSubRoute.clearTransactions => l10n.settingsRouteClearTxTitle,
        SettingsSubRoute.deleteProfile => l10n.settingsRouteDeleteProfileTitle,
        SettingsSubRoute.voiceAi => l10n.settingsRouteVoiceAiTitle,
        SettingsSubRoute.aboutApp => l10n.settingsRouteAboutAppTitle,
        SettingsSubRoute.billReminders => l10n.settingsBillReminderLabel,
      };

  String localizedSubtitle(AppLocalizations l10n) {
    final isEn = l10n.localeName.startsWith('en');
    return switch (this) {
      SettingsSubRoute.hideBalance => isEn
          ? 'Mask balances across dashboard and wallets'
          : 'Sembunyikan nominal saldo di layar utama',
      SettingsSubRoute.refreshRate => isEn
          ? 'Smoother animations on supported displays'
          : 'Animasi lebih halus di layar yang mendukung',
      SettingsSubRoute.blurEffects => isEn
          ? 'Extra translucent blur for transparent progressive status bar'
          : 'Efek blur tambahan pada status bar transparan progresive blur',
      SettingsSubRoute.biometricLock => isEn
          ? 'Protect app access with biometrics or PIN'
          : 'Amankan akses aplikasi dengan biometrik atau PIN',
      SettingsSubRoute.privacyScreen => isEn
          ? 'Hide screen preview in Recent Apps'
          : 'Sembunyikan pratinjau aplikasi di Recent Apps',
      SettingsSubRoute.theme => isEn
          ? 'Choose light, dark, or follow system'
          : 'Pilih mode terang, gelap, atau ikuti sistem',
      SettingsSubRoute.language => isEn
          ? 'Select your preferred interface language'
          : 'Pilih bahasa antarmuka aplikasi',
      SettingsSubRoute.encryption => isEn
          ? 'How your local database is protected'
          : 'Cara data lokal Anda dilindungi di perangkat',
      SettingsSubRoute.currency => l10n.settingsRouteCurrencySub,
      SettingsSubRoute.incomeTarget => l10n.settingsRouteIncomeTargetSub,
      SettingsSubRoute.cycleDay => l10n.settingsRouteCycleDaySub,
      SettingsSubRoute.stsWallets => l10n.settingsRouteStsWalletsSub,
      SettingsSubRoute.categories => l10n.settingsRouteCategoriesSub,
      SettingsSubRoute.notifListener => isEn
          ? 'Listener health, review mode, and troubleshooting'
          : 'Status koneksi, mode review, dan optimasi baterai',
      SettingsSubRoute.bankApps => l10n.settingsRouteBankAppsSub,
      SettingsSubRoute.exportData => l10n.settingsRouteExportDataSub,
      SettingsSubRoute.clearTransactions => l10n.settingsRouteClearTxSub,
      SettingsSubRoute.deleteProfile => l10n.settingsRouteDeleteProfileSub,
      SettingsSubRoute.voiceAi => l10n.settingsRouteVoiceAiSub,
      SettingsSubRoute.aboutApp => l10n.settingsRouteAboutAppSub,
      SettingsSubRoute.billReminders => isEn
          ? 'Choose alert schedule before bill due date'
          : 'Pilih jadwal notifikasi sebelum tagihan jatuh tempo',
    };
  }
}
