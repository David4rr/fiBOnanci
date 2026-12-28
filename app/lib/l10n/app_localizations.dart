import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';
import 'app_localizations_id.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations? of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations);
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('en'),
    Locale('id'),
  ];

  /// No description provided for @navDashboard.
  ///
  /// In id, this message translates to:
  /// **'Home'**
  String get navDashboard;

  /// No description provided for @navWallets.
  ///
  /// In id, this message translates to:
  /// **'Wallets'**
  String get navWallets;

  /// No description provided for @navSubscriptions.
  ///
  /// In id, this message translates to:
  /// **'Tagihan'**
  String get navSubscriptions;

  /// No description provided for @navHistory.
  ///
  /// In id, this message translates to:
  /// **'Riwayat'**
  String get navHistory;

  /// No description provided for @historyButton.
  ///
  /// In id, this message translates to:
  /// **'Riwayat'**
  String get historyButton;

  /// No description provided for @profileTitle.
  ///
  /// In id, this message translates to:
  /// **'Profil Pengguna'**
  String get profileTitle;

  /// No description provided for @profileSubtitle.
  ///
  /// In id, this message translates to:
  /// **'Ringkasan identitas & performa finansial'**
  String get profileSubtitle;

  /// No description provided for @financialReportTitle.
  ///
  /// In id, this message translates to:
  /// **'Laporan Keuangan'**
  String get financialReportTitle;

  /// No description provided for @financialReportSubtitle.
  ///
  /// In id, this message translates to:
  /// **'Analisis arus kas, kategori, & distribusi rekening'**
  String get financialReportSubtitle;

  /// No description provided for @financialHealthTitle.
  ///
  /// In id, this message translates to:
  /// **'Audit Kesehatan Finansial'**
  String get financialHealthTitle;

  /// No description provided for @financialHealthSubtitle.
  ///
  /// In id, this message translates to:
  /// **'Berdasarkan rasio arus kas, aset, & tagihan riil'**
  String get financialHealthSubtitle;

  /// No description provided for @settingsTitle.
  ///
  /// In id, this message translates to:
  /// **'Pengaturan'**
  String get settingsTitle;

  /// No description provided for @settingsSubtitle.
  ///
  /// In id, this message translates to:
  /// **'Preferensi, kategori, & data lokal'**
  String get settingsSubtitle;

  /// No description provided for @settingsGlobalHeader.
  ///
  /// In id, this message translates to:
  /// **'PENGATURAN GLOBAL • SEMUA PROFIL'**
  String get settingsGlobalHeader;

  /// No description provided for @settingsHideBalance.
  ///
  /// In id, this message translates to:
  /// **'Samarkan Nominal Saldo'**
  String get settingsHideBalance;

  /// No description provided for @settingsHighRefreshRate.
  ///
  /// In id, this message translates to:
  /// **'Mode Layar 120Hz (High FPS)'**
  String get settingsHighRefreshRate;

  /// No description provided for @settingsBiometricLock.
  ///
  /// In id, this message translates to:
  /// **'Kunci Biometrik / PIN Aplikasi'**
  String get settingsBiometricLock;

  /// No description provided for @settingsPrivacyScreen.
  ///
  /// In id, this message translates to:
  /// **'Pelindung Layar Privasi (Recent Apps)'**
  String get settingsPrivacyScreen;

  /// No description provided for @settingsThemeLabel.
  ///
  /// In id, this message translates to:
  /// **'Tema Tampilan'**
  String get settingsThemeLabel;

  /// No description provided for @settingsThemeSystem.
  ///
  /// In id, this message translates to:
  /// **'Sistem'**
  String get settingsThemeSystem;

  /// No description provided for @settingsThemeLight.
  ///
  /// In id, this message translates to:
  /// **'Terang'**
  String get settingsThemeLight;

  /// No description provided for @settingsThemeDark.
  ///
  /// In id, this message translates to:
  /// **'Gelap'**
  String get settingsThemeDark;

  /// No description provided for @settingsLanguageLabel.
  ///
  /// In id, this message translates to:
  /// **'Bahasa Aplikasi'**
  String get settingsLanguageLabel;

  /// No description provided for @settingsLanguageName.
  ///
  /// In id, this message translates to:
  /// **'Indonesia'**
  String get settingsLanguageName;

  /// No description provided for @settingsEncryptionLabel.
  ///
  /// In id, this message translates to:
  /// **'Enkripsi Database (SQLCipher)'**
  String get settingsEncryptionLabel;

  /// No description provided for @settingsEncryptionActive.
  ///
  /// In id, this message translates to:
  /// **'AES-256 Aktif'**
  String get settingsEncryptionActive;

  /// No description provided for @settingsCategoriesLabel.
  ///
  /// In id, this message translates to:
  /// **'Kategori Transaksi'**
  String get settingsCategoriesLabel;

  /// No description provided for @settingsNotifListenerLabel.
  ///
  /// In id, this message translates to:
  /// **'Listener Notifikasi Bank'**
  String get settingsNotifListenerLabel;

  /// No description provided for @settingsBankAppsLabel.
  ///
  /// In id, this message translates to:
  /// **'Aplikasi Bank & E-Wallet'**
  String get settingsBankAppsLabel;

  /// No description provided for @settingsAboutAppLabel.
  ///
  /// In id, this message translates to:
  /// **'Tentang Aplikasi & Pembaruan'**
  String get settingsAboutAppLabel;

  /// No description provided for @settingsDataBackupHeader.
  ///
  /// In id, this message translates to:
  /// **'DATA & CADANGAN • @{username}'**
  String settingsDataBackupHeader(String username);

  /// No description provided for @settingsDangerZoneHeader.
  ///
  /// In id, this message translates to:
  /// **'ZONA BAHAYA • @{username}'**
  String settingsDangerZoneHeader(String username);

  /// No description provided for @settingsExportCsv.
  ///
  /// In id, this message translates to:
  /// **'Ekspor Transaksi (CSV / Excel)'**
  String get settingsExportCsv;

  /// No description provided for @settingsExportJson.
  ///
  /// In id, this message translates to:
  /// **'Simpan Cadangan (JSON)'**
  String get settingsExportJson;

  /// No description provided for @settingsImportJson.
  ///
  /// In id, this message translates to:
  /// **'Pulihkan Cadangan (Import JSON)'**
  String get settingsImportJson;

  /// No description provided for @settingsClearTx.
  ///
  /// In id, this message translates to:
  /// **'Bersihkan Riwayat Transaksi'**
  String get settingsClearTx;

  /// No description provided for @settingsDeleteProfile.
  ///
  /// In id, this message translates to:
  /// **'Hapus / Reset Profil Aktif'**
  String get settingsDeleteProfile;

  /// No description provided for @reportExpenses.
  ///
  /// In id, this message translates to:
  /// **'Pengeluaran'**
  String get reportExpenses;

  /// No description provided for @reportIncome.
  ///
  /// In id, this message translates to:
  /// **'Pemasukan'**
  String get reportIncome;

  /// No description provided for @reportAllFlow.
  ///
  /// In id, this message translates to:
  /// **'Semua Arus'**
  String get reportAllFlow;

  /// No description provided for @reportWeek.
  ///
  /// In id, this message translates to:
  /// **'Minggu'**
  String get reportWeek;

  /// No description provided for @reportMonth.
  ///
  /// In id, this message translates to:
  /// **'Bulan'**
  String get reportMonth;

  /// No description provided for @reportQuarter.
  ///
  /// In id, this message translates to:
  /// **'Kuartal'**
  String get reportQuarter;

  /// No description provided for @reportTransactionsCount.
  ///
  /// In id, this message translates to:
  /// **'{count} Transaksi'**
  String reportTransactionsCount(int count);

  /// No description provided for @reportAssetsTitle.
  ///
  /// In id, this message translates to:
  /// **'POSISI ASET & KEWAJIBAN'**
  String get reportAssetsTitle;

  /// No description provided for @reportTotalNetWorth.
  ///
  /// In id, this message translates to:
  /// **'Total Kekayaan Bersih'**
  String get reportTotalNetWorth;

  /// No description provided for @reportActiveWalletBalance.
  ///
  /// In id, this message translates to:
  /// **'Saldo Rekening Aktif'**
  String get reportActiveWalletBalance;

  /// No description provided for @reportPocketBalance.
  ///
  /// In id, this message translates to:
  /// **'Dana Kantong Tabungan'**
  String get reportPocketBalance;

  /// No description provided for @reportCommittedBills.
  ///
  /// In id, this message translates to:
  /// **'Komitmen Tagihan Bulanan'**
  String get reportCommittedBills;

  /// No description provided for @reportWalletActivityTitle.
  ///
  /// In id, this message translates to:
  /// **'AKTIVITAS PER REKENING'**
  String get reportWalletActivityTitle;

  /// No description provided for @reportEmptyWallets.
  ///
  /// In id, this message translates to:
  /// **'Belum ada rekening aktif'**
  String get reportEmptyWallets;

  /// No description provided for @reportEmptyTitle.
  ///
  /// In id, this message translates to:
  /// **'Belum ada transaksi'**
  String get reportEmptyTitle;

  /// No description provided for @reportEmptyDesc.
  ///
  /// In id, this message translates to:
  /// **'Catat transaksi pada periode ini untuk melihat rincian kategori.'**
  String get reportEmptyDesc;

  /// No description provided for @dashboardSafeToSpendFiltered.
  ///
  /// In id, this message translates to:
  /// **'Safe to Spend ({count} Akun)'**
  String dashboardSafeToSpendFiltered(int count);

  /// No description provided for @dashboardRealAccounts.
  ///
  /// In id, this message translates to:
  /// **'{count} Akun Riil'**
  String dashboardRealAccounts(int count);

  /// No description provided for @dashboardTotalWealth.
  ///
  /// In id, this message translates to:
  /// **'Total Kekayaan'**
  String get dashboardTotalWealth;

  /// No description provided for @dashboardBillsThisMonth.
  ///
  /// In id, this message translates to:
  /// **'{count} Tagihan Bln Ini'**
  String dashboardBillsThisMonth(int count);

  /// No description provided for @dashboardHistoryTitle.
  ///
  /// In id, this message translates to:
  /// **'Riwayat Transaksi'**
  String get dashboardHistoryTitle;

  /// No description provided for @dashboardSearchResults.
  ///
  /// In id, this message translates to:
  /// **'Hasil Pencarian ({count})'**
  String dashboardSearchResults(int count);

  /// No description provided for @dashboardViewAll.
  ///
  /// In id, this message translates to:
  /// **'Lihat Semua'**
  String get dashboardViewAll;

  /// No description provided for @walletsMainAccounts.
  ///
  /// In id, this message translates to:
  /// **'Rekening Utama ({count})'**
  String walletsMainAccounts(int count);

  /// No description provided for @walletsSavingsPockets.
  ///
  /// In id, this message translates to:
  /// **'Kantong Tabungan ({count})'**
  String walletsSavingsPockets(int count);

  /// No description provided for @walletsTotalRealBalance.
  ///
  /// In id, this message translates to:
  /// **'TOTAL SALDO RIIL'**
  String get walletsTotalRealBalance;

  /// No description provided for @walletsFlowIn.
  ///
  /// In id, this message translates to:
  /// **'Masuk'**
  String get walletsFlowIn;

  /// No description provided for @walletsFlowOut.
  ///
  /// In id, this message translates to:
  /// **'Keluar'**
  String get walletsFlowOut;

  /// No description provided for @subsTitle.
  ///
  /// In id, this message translates to:
  /// **'Tagihan & Langganan'**
  String get subsTitle;

  /// No description provided for @subsRegisteredCount.
  ///
  /// In id, this message translates to:
  /// **'{count} Kartu Terdaftar • Diurutkan jatuh tempo'**
  String subsRegisteredCount(int count);

  /// No description provided for @subsEmptyTitle.
  ///
  /// In id, this message translates to:
  /// **'Belum Ada Tagihan Rutin'**
  String get subsEmptyTitle;

  /// No description provided for @subsEmptyDesc.
  ///
  /// In id, this message translates to:
  /// **'Daftarkan langganan Netflix, Spotify, atau cicilan agar jatuh tempo tercatat rapi.'**
  String get subsEmptyDesc;

  /// No description provided for @subsEmptyHint.
  ///
  /// In id, this message translates to:
  /// **'Ketuk tombol + di bawah untuk menambahkan'**
  String get subsEmptyHint;

  /// No description provided for @subsSearchHint.
  ///
  /// In id, this message translates to:
  /// **'Cari tagihan, langganan, rekening...'**
  String get subsSearchHint;

  /// No description provided for @subsFilterTitle.
  ///
  /// In id, this message translates to:
  /// **'Filter Tagihan'**
  String get subsFilterTitle;

  /// No description provided for @subsFilterStatusHeader.
  ///
  /// In id, this message translates to:
  /// **'STATUS PEMBAYARAN'**
  String get subsFilterStatusHeader;

  /// No description provided for @profileMenuTitle.
  ///
  /// In id, this message translates to:
  /// **'Menu Profil'**
  String get profileMenuTitle;

  /// No description provided for @profileMenuNew.
  ///
  /// In id, this message translates to:
  /// **'Tambah akun profil baru'**
  String get profileMenuNew;

  /// No description provided for @profileMenuHealth.
  ///
  /// In id, this message translates to:
  /// **'Audit komprehensif keuangan'**
  String get profileMenuHealth;

  /// No description provided for @profileMenuReport.
  ///
  /// In id, this message translates to:
  /// **'Ringkasan arus kas & kategori'**
  String get profileMenuReport;

  /// No description provided for @profileMenuSettings.
  ///
  /// In id, this message translates to:
  /// **'Mata uang, kategori, & data lokal'**
  String get profileMenuSettings;

  /// No description provided for @profileMenuShare.
  ///
  /// In id, this message translates to:
  /// **'Bagikan kartu profil finansial'**
  String get profileMenuShare;

  /// No description provided for @profileDataHeader.
  ///
  /// In id, this message translates to:
  /// **'DATA UMUM & DETAIL AKUN'**
  String get profileDataHeader;

  /// No description provided for @profileOccupation.
  ///
  /// In id, this message translates to:
  /// **'Profesi / Pekerjaan'**
  String get profileOccupation;

  /// No description provided for @profilePhone.
  ///
  /// In id, this message translates to:
  /// **'No. Handphone'**
  String get profilePhone;

  /// No description provided for @profileBio.
  ///
  /// In id, this message translates to:
  /// **'Bio / Catatan'**
  String get profileBio;

  /// No description provided for @profilePrimaryCurrency.
  ///
  /// In id, this message translates to:
  /// **'Mata Uang Utama'**
  String get profilePrimaryCurrency;

  /// No description provided for @profileIncomeTarget.
  ///
  /// In id, this message translates to:
  /// **'Target Pemasukan'**
  String get profileIncomeTarget;

  /// No description provided for @profileConnectedWallets.
  ///
  /// In id, this message translates to:
  /// **'Rekening Terhubung'**
  String get profileConnectedWallets;

  /// No description provided for @profileConnectedWalletsVal.
  ///
  /// In id, this message translates to:
  /// **'{count} Akun'**
  String profileConnectedWalletsVal(int count);

  /// No description provided for @profileTotalTx.
  ///
  /// In id, this message translates to:
  /// **'Total Transaksi'**
  String get profileTotalTx;

  /// No description provided for @profileTotalTxVal.
  ///
  /// In id, this message translates to:
  /// **'{count} Tercatat'**
  String profileTotalTxVal(int count);

  /// No description provided for @settingsAndroidOnly.
  ///
  /// In id, this message translates to:
  /// **'Hanya Android'**
  String get settingsAndroidOnly;

  /// No description provided for @settingsActive.
  ///
  /// In id, this message translates to:
  /// **'Aktif'**
  String get settingsActive;

  /// No description provided for @settingsOff.
  ///
  /// In id, this message translates to:
  /// **'Mati'**
  String get settingsOff;

  /// No description provided for @settingsCategoriesCount.
  ///
  /// In id, this message translates to:
  /// **'{count} Kategori'**
  String settingsCategoriesCount(int count);

  /// No description provided for @settingsSupportedCount.
  ///
  /// In id, this message translates to:
  /// **'{count} Didukung'**
  String settingsSupportedCount(int count);

  /// No description provided for @settingsProfileHeader.
  ///
  /// In id, this message translates to:
  /// **'PENGATURAN PROFIL • @{username}'**
  String settingsProfileHeader(String username);

  /// No description provided for @settingsIncomeTargetTitle.
  ///
  /// In id, this message translates to:
  /// **'Target Pemasukan Bulanan'**
  String get settingsIncomeTargetTitle;

  /// No description provided for @settingsSetAction.
  ///
  /// In id, this message translates to:
  /// **'Atur'**
  String get settingsSetAction;

  /// No description provided for @settingsCycleDayTitle.
  ///
  /// In id, this message translates to:
  /// **'Tanggal Mulai Siklus'**
  String get settingsCycleDayTitle;

  /// No description provided for @settingsCycleDayValue.
  ///
  /// In id, this message translates to:
  /// **'Tgl {day} ({rem} hr)'**
  String settingsCycleDayValue(int day, int rem);

  /// No description provided for @settingsStsWalletsTitle.
  ///
  /// In id, this message translates to:
  /// **'Rekening Safe-to-Spend'**
  String get settingsStsWalletsTitle;

  /// No description provided for @settingsAllCount.
  ///
  /// In id, this message translates to:
  /// **'Semua ({count})'**
  String settingsAllCount(int count);

  /// No description provided for @settingsActiveCount.
  ///
  /// In id, this message translates to:
  /// **'{count} Aktif'**
  String settingsActiveCount(int count);

  /// No description provided for @profileSafe.
  ///
  /// In id, this message translates to:
  /// **'Aman'**
  String get profileSafe;

  /// No description provided for @profileDaily.
  ///
  /// In id, this message translates to:
  /// **'Harian'**
  String get profileDaily;

  /// No description provided for @profileScore.
  ///
  /// In id, this message translates to:
  /// **'SKOR'**
  String get profileScore;

  /// No description provided for @profileAccounts.
  ///
  /// In id, this message translates to:
  /// **'Rekening'**
  String get profileAccounts;

  /// No description provided for @profileTransactions.
  ///
  /// In id, this message translates to:
  /// **'Transaksi'**
  String get profileTransactions;

  /// No description provided for @profileRecurringBills.
  ///
  /// In id, this message translates to:
  /// **'Tagihan Rutin'**
  String get profileRecurringBills;

  /// No description provided for @pocketsEmptyTitle.
  ///
  /// In id, this message translates to:
  /// **'Belum Ada Kantong Tabungan'**
  String get pocketsEmptyTitle;

  /// No description provided for @pocketsEmptyDesc.
  ///
  /// In id, this message translates to:
  /// **'Pisahkan dana untuk Tabungan, Dana Darurat, atau Impianmu agar aman dari belanja harian.'**
  String get pocketsEmptyDesc;

  /// No description provided for @pocketsEmptyHint.
  ///
  /// In id, this message translates to:
  /// **'Ketuk tombol + di bawah untuk membuat'**
  String get pocketsEmptyHint;

  /// No description provided for @walletTrendHeadline.
  ///
  /// In id, this message translates to:
  /// **'Tren Arus Kas (Semua Rekening)'**
  String get walletTrendHeadline;

  /// No description provided for @walletTrendSubtitle.
  ///
  /// In id, this message translates to:
  /// **'30 Hari'**
  String get walletTrendSubtitle;

  /// No description provided for @stsTotalRealBalance.
  ///
  /// In id, this message translates to:
  /// **'Total Saldo Riil'**
  String get stsTotalRealBalance;

  /// No description provided for @stsSelectedBalance.
  ///
  /// In id, this message translates to:
  /// **'Saldo Rekening Terpilih'**
  String get stsSelectedBalance;

  /// No description provided for @stsPendingBills.
  ///
  /// In id, this message translates to:
  /// **'Sisa Tagihan Bulan Ini'**
  String get stsPendingBills;

  /// No description provided for @stsSelectedBills.
  ///
  /// In id, this message translates to:
  /// **'Tagihan Terkait Terpilih'**
  String get stsSelectedBills;

  /// No description provided for @stsMonthlySafe.
  ///
  /// In id, this message translates to:
  /// **'Sisa Aman Bulan Ini'**
  String get stsMonthlySafe;

  /// No description provided for @stsDailyAllowance.
  ///
  /// In id, this message translates to:
  /// **'Alokasi Harian ({days} hr)'**
  String stsDailyAllowance(int days);

  /// No description provided for @walletScreenTitle.
  ///
  /// In id, this message translates to:
  /// **'Rekening & Dompet'**
  String get walletScreenTitle;

  /// No description provided for @walletConnectedSubtitle.
  ///
  /// In id, this message translates to:
  /// **'{count} rekening terhubung'**
  String walletConnectedSubtitle(int count);

  /// No description provided for @searchTransactionsHint.
  ///
  /// In id, this message translates to:
  /// **'Cari transaksi, rekening, merchant...'**
  String get searchTransactionsHint;

  /// No description provided for @searchFilterTitle.
  ///
  /// In id, this message translates to:
  /// **'Filter Transaksi'**
  String get searchFilterTitle;

  /// No description provided for @searchFilterTypeHeader.
  ///
  /// In id, this message translates to:
  /// **'TIPE TRANSAKSI'**
  String get searchFilterTypeHeader;

  /// No description provided for @dashboardEmptyWalletTitle.
  ///
  /// In id, this message translates to:
  /// **'Belum Ada Rekening Terhubung'**
  String get dashboardEmptyWalletTitle;

  /// No description provided for @dashboardEmptyWalletDesc.
  ///
  /// In id, this message translates to:
  /// **'Tambahkan rekening atau dompet digital untuk mulai melacak keuangan dan alokasi safe-to-spend.'**
  String get dashboardEmptyWalletDesc;

  /// No description provided for @dashboardEmptyWalletHint.
  ///
  /// In id, this message translates to:
  /// **'Ketuk tombol + di bawah untuk menambahkan'**
  String get dashboardEmptyWalletHint;

  /// No description provided for @dashboardNoMatchingTx.
  ///
  /// In id, this message translates to:
  /// **'Tidak ada transaksi yang cocok'**
  String get dashboardNoMatchingTx;

  /// No description provided for @dashboardNoTxToday.
  ///
  /// In id, this message translates to:
  /// **'Belum ada transaksi hari ini'**
  String get dashboardNoTxToday;

  /// No description provided for @walletCardAvailableBalance.
  ///
  /// In id, this message translates to:
  /// **'SALDO TERSEDIA'**
  String get walletCardAvailableBalance;

  /// No description provided for @dashboardWelcome.
  ///
  /// In id, this message translates to:
  /// **'Hallo {username} selamat datang kembali!'**
  String dashboardWelcome(String username);

  /// No description provided for @hintCategoryName.
  ///
  /// In id, this message translates to:
  /// **'Nama kategori baru...'**
  String get hintCategoryName;

  /// No description provided for @hintPocketName.
  ///
  /// In id, this message translates to:
  /// **'Nama Kantong (cth: Tabungan Pensiun, Liburan)'**
  String get hintPocketName;

  /// No description provided for @hintWalletName.
  ///
  /// In id, this message translates to:
  /// **'Nama Rekening (cth: BCA, Kas Tunai, Jago)'**
  String get hintWalletName;

  /// No description provided for @hintInitialBalance.
  ///
  /// In id, this message translates to:
  /// **'Saldo Awal ({symbol})'**
  String hintInitialBalance(String symbol);

  /// No description provided for @hintAccountNumber.
  ///
  /// In id, this message translates to:
  /// **'Nomor Rekening (Opsional, cth: 5410982341)'**
  String get hintAccountNumber;

  /// No description provided for @hintNotesOptional.
  ///
  /// In id, this message translates to:
  /// **'Catatan (Opsional)'**
  String get hintNotesOptional;

  /// No description provided for @hintSubscriptionTitle.
  ///
  /// In id, this message translates to:
  /// **'cth: Netflix, Spotify, Listrik PLN, Kosan'**
  String get hintSubscriptionTitle;

  /// No description provided for @walletDetailTitle.
  ///
  /// In id, this message translates to:
  /// **'Detail Rekening'**
  String get walletDetailTitle;

  /// No description provided for @walletDetailSubtitle.
  ///
  /// In id, this message translates to:
  /// **'Informasi & Mutasi'**
  String get walletDetailSubtitle;

  /// No description provided for @walletBalanceAdjustTitle.
  ///
  /// In id, this message translates to:
  /// **'Penyesuaian Saldo: {name}'**
  String walletBalanceAdjustTitle(String name);

  /// No description provided for @walletBalanceAdjustSubtitle.
  ///
  /// In id, this message translates to:
  /// **'Ubah saldo awal & preferensi rekening'**
  String get walletBalanceAdjustSubtitle;

  /// No description provided for @walletActionEditBalance.
  ///
  /// In id, this message translates to:
  /// **'Ubah Saldo'**
  String get walletActionEditBalance;

  /// No description provided for @walletActionLogTx.
  ///
  /// In id, this message translates to:
  /// **'Catat Transaksi'**
  String get walletActionLogTx;

  /// No description provided for @cardCategoryTrend.
  ///
  /// In id, this message translates to:
  /// **'Tren {category} (Sen–Min)'**
  String cardCategoryTrend(String category);

  /// No description provided for @subRecurringMonthly.
  ///
  /// In id, this message translates to:
  /// **'tagihan rutin /bulan'**
  String get subRecurringMonthly;

  /// No description provided for @subRecurringYearly.
  ///
  /// In id, this message translates to:
  /// **'tagihan rutin /tahun'**
  String get subRecurringYearly;

  /// No description provided for @subBadgeCycleMonthly.
  ///
  /// In id, this message translates to:
  /// **'BULANAN'**
  String get subBadgeCycleMonthly;

  /// No description provided for @subBadgeCycleYearly.
  ///
  /// In id, this message translates to:
  /// **'TAHUNAN'**
  String get subBadgeCycleYearly;

  /// No description provided for @subBadgePaid.
  ///
  /// In id, this message translates to:
  /// **'LUNAS'**
  String get subBadgePaid;

  /// No description provided for @subBadgeMonthsLeft.
  ///
  /// In id, this message translates to:
  /// **'Sisa {count} bln'**
  String subBadgeMonthsLeft(int count);

  /// No description provided for @subBadgeInstallmentCompleted.
  ///
  /// In id, this message translates to:
  /// **'CICILAN LUNAS ({paid}/{total})'**
  String subBadgeInstallmentCompleted(int paid, int total);

  /// No description provided for @subBadgeInstallmentPaid.
  ///
  /// In id, this message translates to:
  /// **'CICILAN {paid}/{total} • LUNAS'**
  String subBadgeInstallmentPaid(int paid, String total);

  /// No description provided for @subBadgePaidThisMonth.
  ///
  /// In id, this message translates to:
  /// **'LUNAS BULAN INI'**
  String get subBadgePaidThisMonth;

  /// No description provided for @subBadgeInstallmentPrefix.
  ///
  /// In id, this message translates to:
  /// **'CICILAN {step}/{total} • '**
  String subBadgeInstallmentPrefix(int step, String total);

  /// No description provided for @subBadgeDuePrefix.
  ///
  /// In id, this message translates to:
  /// **'JATUH TEMPO '**
  String get subBadgeDuePrefix;

  /// No description provided for @subBadgeToday.
  ///
  /// In id, this message translates to:
  /// **'HARI INI'**
  String get subBadgeToday;

  /// No description provided for @subBadgeInDays.
  ///
  /// In id, this message translates to:
  /// **'H-{days}'**
  String subBadgeInDays(int days);

  /// No description provided for @subBadgeOnDay.
  ///
  /// In id, this message translates to:
  /// **'TGL {day}'**
  String subBadgeOnDay(int day);

  /// No description provided for @subSpecPaymentAccount.
  ///
  /// In id, this message translates to:
  /// **'Rekening Pembayaran'**
  String get subSpecPaymentAccount;

  /// No description provided for @subSpecCurrentBalance.
  ///
  /// In id, this message translates to:
  /// **'Saldo Rekening Saat Ini'**
  String get subSpecCurrentBalance;

  /// No description provided for @subSpecPaymentMethod.
  ///
  /// In id, this message translates to:
  /// **'Metode Pembayaran'**
  String get subSpecPaymentMethod;

  /// No description provided for @subSpecAutoDeduct.
  ///
  /// In id, this message translates to:
  /// **'Auto-Deduct Aktif'**
  String get subSpecAutoDeduct;

  /// No description provided for @subSpecPeriodStatus.
  ///
  /// In id, this message translates to:
  /// **'Status Periode Ini'**
  String get subSpecPeriodStatus;

  /// No description provided for @subSpecInstallmentDone.
  ///
  /// In id, this message translates to:
  /// **'Cicilan Selesai'**
  String get subSpecInstallmentDone;

  /// No description provided for @subSpecStatusPaid.
  ///
  /// In id, this message translates to:
  /// **'Sudah Lunas'**
  String get subSpecStatusPaid;

  /// No description provided for @subSpecStatusUnpaid.
  ///
  /// In id, this message translates to:
  /// **'Belum Dibayar'**
  String get subSpecStatusUnpaid;

  /// No description provided for @subSpecInstallmentPlan.
  ///
  /// In id, this message translates to:
  /// **'Rencana Cicilan'**
  String get subSpecInstallmentPlan;

  /// No description provided for @subSpecInstallmentProgress.
  ///
  /// In id, this message translates to:
  /// **'{paid} dari {total} bulan lunas'**
  String subSpecInstallmentProgress(int paid, int total);

  /// No description provided for @subSpecRemainingPrincipal.
  ///
  /// In id, this message translates to:
  /// **'Sisa Tagihan Pokok'**
  String get subSpecRemainingPrincipal;

  /// No description provided for @subSpecCompletionDate.
  ///
  /// In id, this message translates to:
  /// **'Tenggat Selesai'**
  String get subSpecCompletionDate;

  /// No description provided for @subSpecBillingCycle.
  ///
  /// In id, this message translates to:
  /// **'Siklus Tagihan'**
  String get subSpecBillingCycle;

  /// No description provided for @subSpecCycleMonthly.
  ///
  /// In id, this message translates to:
  /// **'Bulanan'**
  String get subSpecCycleMonthly;

  /// No description provided for @subSpecCycleYearly.
  ///
  /// In id, this message translates to:
  /// **'Tahunan'**
  String get subSpecCycleYearly;

  /// No description provided for @subSpecDueDate.
  ///
  /// In id, this message translates to:
  /// **'Jatuh Tempo'**
  String get subSpecDueDate;

  /// No description provided for @subSpecDueEveryDay.
  ///
  /// In id, this message translates to:
  /// **'Setiap tanggal {day}'**
  String subSpecDueEveryDay(int day);

  /// No description provided for @txModalTitle.
  ///
  /// In id, this message translates to:
  /// **'Catat Transaksi'**
  String get txModalTitle;

  /// No description provided for @txModalSubExpense.
  ///
  /// In id, this message translates to:
  /// **'Pengeluaran kas atau mutasi keluar'**
  String get txModalSubExpense;

  /// No description provided for @txModalSubIncome.
  ///
  /// In id, this message translates to:
  /// **'Pemasukan gaji atau dana masuk'**
  String get txModalSubIncome;

  /// No description provided for @txModalSubTransfer.
  ///
  /// In id, this message translates to:
  /// **'Transfer antar rekening & profil'**
  String get txModalSubTransfer;

  /// No description provided for @txTypeExpense.
  ///
  /// In id, this message translates to:
  /// **'Pengeluaran'**
  String get txTypeExpense;

  /// No description provided for @txTypeIncome.
  ///
  /// In id, this message translates to:
  /// **'Pemasukan'**
  String get txTypeIncome;

  /// No description provided for @txTypeTransfer.
  ///
  /// In id, this message translates to:
  /// **'Transfer'**
  String get txTypeTransfer;

  /// No description provided for @txSelectCategory.
  ///
  /// In id, this message translates to:
  /// **'Pilih Kategori'**
  String get txSelectCategory;

  /// No description provided for @txSelectSourceAccount.
  ///
  /// In id, this message translates to:
  /// **'Pilih Rekening Asal'**
  String get txSelectSourceAccount;

  /// No description provided for @txSelectAccount.
  ///
  /// In id, this message translates to:
  /// **'Pilih Rekening'**
  String get txSelectAccount;

  /// No description provided for @txCancel.
  ///
  /// In id, this message translates to:
  /// **'Batal'**
  String get txCancel;

  /// No description provided for @txSave.
  ///
  /// In id, this message translates to:
  /// **'Simpan Transaksi'**
  String get txSave;

  /// No description provided for @txErrDestEmptyTitle.
  ///
  /// In id, this message translates to:
  /// **'Rekening Tujuan Kosong'**
  String get txErrDestEmptyTitle;

  /// No description provided for @txErrDestEmptyMsg.
  ///
  /// In id, this message translates to:
  /// **'Pilih rekening tujuan di profil tujuan!'**
  String get txErrDestEmptyMsg;

  /// No description provided for @txErrSameAccountTitle.
  ///
  /// In id, this message translates to:
  /// **'Rekening Sama'**
  String get txErrSameAccountTitle;

  /// No description provided for @txErrSameAccountMsg.
  ///
  /// In id, this message translates to:
  /// **'Pilih rekening tujuan yang berbeda dari rekening asal!'**
  String get txErrSameAccountMsg;

  /// No description provided for @addWalletTitle.
  ///
  /// In id, this message translates to:
  /// **'Tambah Rekening Baru'**
  String get addWalletTitle;

  /// No description provided for @addWalletSubtitle.
  ///
  /// In id, this message translates to:
  /// **'Bank, E-Wallet, atau Kas Tunai'**
  String get addWalletSubtitle;

  /// No description provided for @pickAppTitle.
  ///
  /// In id, this message translates to:
  /// **'Pilih Aplikasi'**
  String get pickAppTitle;

  /// No description provided for @pickAppSubtitle.
  ///
  /// In id, this message translates to:
  /// **'Cari bank atau e-wallet di HP Anda'**
  String get pickAppSubtitle;

  /// No description provided for @addPocketTitle.
  ///
  /// In id, this message translates to:
  /// **'Buat Kantong Alokasi Baru'**
  String get addPocketTitle;

  /// No description provided for @addPocketSubtitle.
  ///
  /// In id, this message translates to:
  /// **'Pisahkan dana tabungan agar tidak terpakai saat belanja harian.'**
  String get addPocketSubtitle;

  /// No description provided for @addPocketTypeHeader.
  ///
  /// In id, this message translates to:
  /// **'TIPE KANTONG'**
  String get addPocketTypeHeader;

  /// No description provided for @addPocketNameLabel.
  ///
  /// In id, this message translates to:
  /// **'Nama Kantong'**
  String get addPocketNameLabel;

  /// No description provided for @addPocketTargetLabel.
  ///
  /// In id, this message translates to:
  /// **'Target Tabungan (Opsional)'**
  String get addPocketTargetLabel;

  /// No description provided for @addPocketInitialLabel.
  ///
  /// In id, this message translates to:
  /// **'Setoran Awal (Opsional)'**
  String get addPocketInitialLabel;

  /// No description provided for @addPocketSourceAccount.
  ///
  /// In id, this message translates to:
  /// **'Ambil Dari Rekening (Jika ada setoran awal)'**
  String get addPocketSourceAccount;

  /// No description provided for @subModalEditInstallment.
  ///
  /// In id, this message translates to:
  /// **'Edit Cicilan'**
  String get subModalEditInstallment;

  /// No description provided for @subModalEditBill.
  ///
  /// In id, this message translates to:
  /// **'Edit Tagihan Rutin'**
  String get subModalEditBill;

  /// No description provided for @subModalAddInstallment.
  ///
  /// In id, this message translates to:
  /// **'Tambah Cicilan Baru'**
  String get subModalAddInstallment;

  /// No description provided for @subModalAddBill.
  ///
  /// In id, this message translates to:
  /// **'Tambah Tagihan Baru'**
  String get subModalAddBill;

  /// No description provided for @subModalSubInstallment.
  ///
  /// In id, this message translates to:
  /// **'Rencana cicilan tenor & jatuh tempo'**
  String get subModalSubInstallment;

  /// No description provided for @subModalSubBill.
  ///
  /// In id, this message translates to:
  /// **'Langganan, tagihan rutin, atau tagihan berkala'**
  String get subModalSubBill;

  /// No description provided for @subModalSaveChanges.
  ///
  /// In id, this message translates to:
  /// **'Simpan Perubahan'**
  String get subModalSaveChanges;

  /// No description provided for @subModalSaveBill.
  ///
  /// In id, this message translates to:
  /// **'Simpan Tagihan'**
  String get subModalSaveBill;

  /// No description provided for @onbWelcomeTagline.
  ///
  /// In id, this message translates to:
  /// **'Kelola keuangan pribadi dengan kecerdasan Safe-to-Spend & privasi 100% on-device.'**
  String get onbWelcomeTagline;

  /// No description provided for @onbCreateAccountTitle.
  ///
  /// In id, this message translates to:
  /// **'Buat Akun Baru'**
  String get onbCreateAccountTitle;

  /// No description provided for @onbCreateAccountSub.
  ///
  /// In id, this message translates to:
  /// **'Pengguna baru: Mulai dari awal dalam 1 menit'**
  String get onbCreateAccountSub;

  /// No description provided for @onbRestoreTitle.
  ///
  /// In id, this message translates to:
  /// **'Pulihkan dari Cadangan'**
  String get onbRestoreTitle;

  /// No description provided for @onbRestoreSub.
  ///
  /// In id, this message translates to:
  /// **'Sudah pernah pakai? Pulihkan berkas .json Anda'**
  String get onbRestoreSub;

  /// No description provided for @onbNameQuestion.
  ///
  /// In id, this message translates to:
  /// **'Halo! Siapa namamu?'**
  String get onbNameQuestion;

  /// No description provided for @onbNameHelper.
  ///
  /// In id, this message translates to:
  /// **'Kami pakai untuk menyapamu di beranda aplikasi.'**
  String get onbNameHelper;

  /// No description provided for @onbNameHint.
  ///
  /// In id, this message translates to:
  /// **'Nama lengkap (contoh: Budi Santoso)'**
  String get onbNameHint;

  /// No description provided for @onbUsernameQuestion.
  ///
  /// In id, this message translates to:
  /// **'Senang kenal, {name}.'**
  String onbUsernameQuestion(String name);

  /// No description provided for @onbUsernameHelper.
  ///
  /// In id, this message translates to:
  /// **'Pilih username untuk profilmu. Pekerjaan boleh dikosongkan.'**
  String get onbUsernameHelper;

  /// No description provided for @onbUsernameHint.
  ///
  /// In id, this message translates to:
  /// **'nama_pengguna'**
  String get onbUsernameHint;

  /// No description provided for @onbUsernameRule.
  ///
  /// In id, this message translates to:
  /// **'Huruf kecil a–z, angka 0–9, dan garis bawah _'**
  String get onbUsernameRule;

  /// No description provided for @onbOccupationHint.
  ///
  /// In id, this message translates to:
  /// **'Pekerjaan (misalnya: Mahasiswa atau Desainer)'**
  String get onbOccupationHint;

  /// No description provided for @onbIncomeQuestion.
  ///
  /// In id, this message translates to:
  /// **'Berapa pemasukanmu per bulan?'**
  String get onbIncomeQuestion;

  /// No description provided for @onbIncomeHelper.
  ///
  /// In id, this message translates to:
  /// **'Gaji, uang saku, atau rata-rata penghasilan. Bisa diubah nanti di pengaturan.'**
  String get onbIncomeHelper;

  /// No description provided for @onbIncomeLabel.
  ///
  /// In id, this message translates to:
  /// **'Pemasukan bulanan'**
  String get onbIncomeLabel;

  /// No description provided for @onbCelebrationTitle.
  ///
  /// In id, this message translates to:
  /// **'Selamat datang, {name}!'**
  String onbCelebrationTitle(String name);

  /// No description provided for @onbCelebrationDesc.
  ///
  /// In id, this message translates to:
  /// **'Brankas dan rekening pertamamu sudah aktif.\nSemua siap, ayo mulai atur keuanganmu!'**
  String get onbCelebrationDesc;

  /// No description provided for @onbSkip.
  ///
  /// In id, this message translates to:
  /// **'Lewati'**
  String get onbSkip;

  /// No description provided for @onbContinue.
  ///
  /// In id, this message translates to:
  /// **'Lanjut'**
  String get onbContinue;

  /// No description provided for @onbStartApp.
  ///
  /// In id, this message translates to:
  /// **'Mulai Aplikasi'**
  String get onbStartApp;

  /// No description provided for @txEditTitle.
  ///
  /// In id, this message translates to:
  /// **'Edit Transaksi'**
  String get txEditTitle;

  /// No description provided for @txEditSubtitle.
  ///
  /// In id, this message translates to:
  /// **'Ubah kategori, rekening, atau nominal'**
  String get txEditSubtitle;

  /// No description provided for @txStorageAccount.
  ///
  /// In id, this message translates to:
  /// **'REKENING PENYIMPANAN'**
  String get txStorageAccount;

  /// No description provided for @txDestAccount.
  ///
  /// In id, this message translates to:
  /// **'Rekening Tujuan'**
  String get txDestAccount;

  /// No description provided for @txCategoryLabel.
  ///
  /// In id, this message translates to:
  /// **'Kategori'**
  String get txCategoryLabel;

  /// No description provided for @txQuickSwipeHint.
  ///
  /// In id, this message translates to:
  /// **'geser →'**
  String get txQuickSwipeHint;

  /// No description provided for @txQuickAllCategories.
  ///
  /// In id, this message translates to:
  /// **'Semua'**
  String get txQuickAllCategories;

  /// No description provided for @txQuickCollapseCategories.
  ///
  /// In id, this message translates to:
  /// **'Ringkas'**
  String get txQuickCollapseCategories;

  /// No description provided for @txQuickAllCategoriesCount.
  ///
  /// In id, this message translates to:
  /// **'Semua kategori · {count}'**
  String txQuickAllCategoriesCount(int count);

  /// No description provided for @txQuickActiveFirst.
  ///
  /// In id, this message translates to:
  /// **'aktif di kiri'**
  String get txQuickActiveFirst;

  /// No description provided for @txQuickSourceHidden.
  ///
  /// In id, this message translates to:
  /// **'{name} disembunyikan'**
  String txQuickSourceHidden(String name);

  /// No description provided for @txQuickTransferFrom.
  ///
  /// In id, this message translates to:
  /// **'Dari rekening'**
  String get txQuickTransferFrom;

  /// No description provided for @txQuickTransferTo.
  ///
  /// In id, this message translates to:
  /// **'Ke rekening'**
  String get txQuickTransferTo;

  /// No description provided for @txQuickEditAccount.
  ///
  /// In id, this message translates to:
  /// **'Rekening'**
  String get txQuickEditAccount;

  /// No description provided for @txDeleteLabel.
  ///
  /// In id, this message translates to:
  /// **'Hapus Transaksi'**
  String get txDeleteLabel;

  /// No description provided for @txSaveChanges.
  ///
  /// In id, this message translates to:
  /// **'Simpan Perubahan'**
  String get txSaveChanges;

  /// No description provided for @txDeleteDialogTitle.
  ///
  /// In id, this message translates to:
  /// **'Hapus Transaksi?'**
  String get txDeleteDialogTitle;

  /// No description provided for @txDeleteDialogContent.
  ///
  /// In id, this message translates to:
  /// **'Transaksi ini akan dihapus permanen dan saldo dompet akan dikembalikan.'**
  String get txDeleteDialogContent;

  /// No description provided for @txDeleteConfirm.
  ///
  /// In id, this message translates to:
  /// **'Hapus'**
  String get txDeleteConfirm;

  /// No description provided for @txDeletedSnackTitle.
  ///
  /// In id, this message translates to:
  /// **'Transaksi Dihapus'**
  String get txDeletedSnackTitle;

  /// No description provided for @txDeletedSnackMsg.
  ///
  /// In id, this message translates to:
  /// **'Transaksi dihapus & saldo dompet dikembalikan semula!'**
  String get txDeletedSnackMsg;

  /// No description provided for @walletEditBalanceSubtitle.
  ///
  /// In id, this message translates to:
  /// **'Ubah saldo awal rekening sesuai saldo riil saat ini di m-banking.'**
  String get walletEditBalanceSubtitle;

  /// No description provided for @walletUpdateBalanceBtn.
  ///
  /// In id, this message translates to:
  /// **'Perbarui Saldo'**
  String get walletUpdateBalanceBtn;

  /// No description provided for @walletDeleteAccountBtn.
  ///
  /// In id, this message translates to:
  /// **'Hapus Rekening'**
  String get walletDeleteAccountBtn;

  /// No description provided for @subDetailInstallmentTitle.
  ///
  /// In id, this message translates to:
  /// **'Detail Cicilan'**
  String get subDetailInstallmentTitle;

  /// No description provided for @subDetailBillTitle.
  ///
  /// In id, this message translates to:
  /// **'Detail Tagihan'**
  String get subDetailBillTitle;

  /// No description provided for @subEditInstallmentBtn.
  ///
  /// In id, this message translates to:
  /// **'Edit Cicilan'**
  String get subEditInstallmentBtn;

  /// No description provided for @subEditBillBtn.
  ///
  /// In id, this message translates to:
  /// **'Edit Tagihan'**
  String get subEditBillBtn;

  /// No description provided for @subDeleteBtn.
  ///
  /// In id, this message translates to:
  /// **'Hapus'**
  String get subDeleteBtn;

  /// No description provided for @filterAll.
  ///
  /// In id, this message translates to:
  /// **'Semua'**
  String get filterAll;

  /// No description provided for @filterAllAccounts.
  ///
  /// In id, this message translates to:
  /// **'Semua Rekening'**
  String get filterAllAccounts;

  /// No description provided for @filterApply.
  ///
  /// In id, this message translates to:
  /// **'Terapkan Filter'**
  String get filterApply;

  /// No description provided for @filterAllStatus.
  ///
  /// In id, this message translates to:
  /// **'Semua Status'**
  String get filterAllStatus;

  /// No description provided for @filterUnpaid.
  ///
  /// In id, this message translates to:
  /// **'Belum Bayar'**
  String get filterUnpaid;

  /// No description provided for @filterPaid.
  ///
  /// In id, this message translates to:
  /// **'Sudah Lunas'**
  String get filterPaid;

  /// No description provided for @notifBannerTitle.
  ///
  /// In id, this message translates to:
  /// **'Akses Notifikasi Belum Aktif'**
  String get notifBannerTitle;

  /// No description provided for @notifBannerSub.
  ///
  /// In id, this message translates to:
  /// **'Ketuk untuk aktifkan pencatatan otomatis bank'**
  String get notifBannerSub;

  /// No description provided for @notifBannerEnable.
  ///
  /// In id, this message translates to:
  /// **'Aktifkan'**
  String get notifBannerEnable;

  /// No description provided for @smartInputSpeakHint.
  ///
  /// In id, this message translates to:
  /// **'Ucapkan transaksi Anda...'**
  String get smartInputSpeakHint;

  /// No description provided for @smartInputTypeHint.
  ///
  /// In id, this message translates to:
  /// **'Ketik kalimat transaksi...'**
  String get smartInputTypeHint;

  /// No description provided for @smartInputContinue.
  ///
  /// In id, this message translates to:
  /// **'Lanjutkan'**
  String get smartInputContinue;

  /// No description provided for @pocketHistoryTitle.
  ///
  /// In id, this message translates to:
  /// **'Riwayat Mutasi'**
  String get pocketHistoryTitle;

  /// No description provided for @pocketHistoryEmpty.
  ///
  /// In id, this message translates to:
  /// **'Belum ada riwayat mutasi'**
  String get pocketHistoryEmpty;

  /// No description provided for @pocketDepositTitle.
  ///
  /// In id, this message translates to:
  /// **'Isi Dana ke Kantong'**
  String get pocketDepositTitle;

  /// No description provided for @pocketWithdrawTitle.
  ///
  /// In id, this message translates to:
  /// **'Tarik Dana ke Rekening'**
  String get pocketWithdrawTitle;

  /// No description provided for @pocketDepositSub.
  ///
  /// In id, this message translates to:
  /// **'Pilih rekening asal untuk memindahkan dana ke {name}.'**
  String pocketDepositSub(String name);

  /// No description provided for @pocketWithdrawSub.
  ///
  /// In id, this message translates to:
  /// **'Pilih rekening tujuan penarikan dari {name}.'**
  String pocketWithdrawSub(String name);

  /// No description provided for @pocketSourceAccount.
  ///
  /// In id, this message translates to:
  /// **'Rekening Sumber'**
  String get pocketSourceAccount;

  /// No description provided for @pocketDestAccount.
  ///
  /// In id, this message translates to:
  /// **'Rekening Tujuan'**
  String get pocketDestAccount;

  /// No description provided for @pocketNoActiveAccounts.
  ///
  /// In id, this message translates to:
  /// **'Belum ada rekening aktif untuk transaksi.'**
  String get pocketNoActiveAccounts;

  /// No description provided for @pocketDepositAmount.
  ///
  /// In id, this message translates to:
  /// **'Nominal Setoran'**
  String get pocketDepositAmount;

  /// No description provided for @pocketWithdrawAmount.
  ///
  /// In id, this message translates to:
  /// **'Nominal Penarikan'**
  String get pocketWithdrawAmount;

  /// No description provided for @pocketWithdrawAll.
  ///
  /// In id, this message translates to:
  /// **'Tarik Semua ({amount})'**
  String pocketWithdrawAll(String amount);

  /// No description provided for @appPickerSearchHint.
  ///
  /// In id, this message translates to:
  /// **'Cari nama app atau package...'**
  String get appPickerSearchHint;

  /// No description provided for @appPickerNotFound.
  ///
  /// In id, this message translates to:
  /// **'Aplikasi tidak ditemukan'**
  String get appPickerNotFound;

  /// No description provided for @subPayCompletedMsg.
  ///
  /// In id, this message translates to:
  /// **'Semua cicilan telah lunas! Rencana pembiayaan ini telah selesai.'**
  String get subPayCompletedMsg;

  /// No description provided for @subPayPeriodDoneMsg.
  ///
  /// In id, this message translates to:
  /// **'Tagihan periode bulan ini telah lunas tercatat di buku kas.'**
  String get subPayPeriodDoneMsg;

  /// No description provided for @subPayInstallmentBtn.
  ///
  /// In id, this message translates to:
  /// **'Bayar Cicilan Bulan Ini ({next}/{total})'**
  String subPayInstallmentBtn(int next, String total);

  /// No description provided for @subPayMarkPaidBtn.
  ///
  /// In id, this message translates to:
  /// **'Tandai Sudah Lunas Bulan Ini'**
  String get subPayMarkPaidBtn;

  /// No description provided for @subPayCustomBtn.
  ///
  /// In id, this message translates to:
  /// **'Bayar {amount} Bulan Ini'**
  String subPayCustomBtn(String amount);

  /// No description provided for @subPaySuccessBtn.
  ///
  /// In id, this message translates to:
  /// **'Berhasil Dibayar!'**
  String get subPaySuccessBtn;

  /// No description provided for @subPaySnackTitle.
  ///
  /// In id, this message translates to:
  /// **'Tagihan {title} Lunas'**
  String subPaySnackTitle(String title);

  /// No description provided for @subPaySnackMsg.
  ///
  /// In id, this message translates to:
  /// **'Saldo {wallet} terpotong otomatis.'**
  String subPaySnackMsg(String wallet);

  /// No description provided for @subTypeRoutine.
  ///
  /// In id, this message translates to:
  /// **'Langganan Rutin'**
  String get subTypeRoutine;

  /// No description provided for @subTypeInstallment.
  ///
  /// In id, this message translates to:
  /// **'Cicilan / Rencana'**
  String get subTypeInstallment;

  /// No description provided for @inboxTitle.
  ///
  /// In id, this message translates to:
  /// **'Kotak Masuk Notifikasi'**
  String get inboxTitle;

  /// No description provided for @inboxTabTransactions.
  ///
  /// In id, this message translates to:
  /// **'Transaksi'**
  String get inboxTabTransactions;

  /// No description provided for @inboxTabReminders.
  ///
  /// In id, this message translates to:
  /// **'Pengingat'**
  String get inboxTabReminders;

  /// No description provided for @inboxEmptyDesc.
  ///
  /// In id, this message translates to:
  /// **'Tidak ada antrean notifikasi tertunda.\nSemua transaksi bank Anda sudah rapi tercatat!'**
  String get inboxEmptyDesc;

  /// No description provided for @inboxOpenNotifSettings.
  ///
  /// In id, this message translates to:
  /// **'Buka Setelan Akses Notifikasi Android'**
  String get inboxOpenNotifSettings;

  /// No description provided for @editProfileTitle.
  ///
  /// In id, this message translates to:
  /// **'Edit Profil'**
  String get editProfileTitle;

  /// No description provided for @newProfileTitle.
  ///
  /// In id, this message translates to:
  /// **'Tambah Profil Baru'**
  String get newProfileTitle;

  /// No description provided for @editProfileFullName.
  ///
  /// In id, this message translates to:
  /// **'Nama Lengkap'**
  String get editProfileFullName;

  /// No description provided for @editProfilePhone.
  ///
  /// In id, this message translates to:
  /// **'No. Handphone / WhatsApp'**
  String get editProfilePhone;

  /// No description provided for @editProfileOccupation.
  ///
  /// In id, this message translates to:
  /// **'Profesi / Pekerjaan'**
  String get editProfileOccupation;

  /// No description provided for @editProfileBio.
  ///
  /// In id, this message translates to:
  /// **'Bio / Catatan Pribadi'**
  String get editProfileBio;

  /// No description provided for @editProfileEmailHint.
  ///
  /// In id, this message translates to:
  /// **'e.g. nama@email.com'**
  String get editProfileEmailHint;

  /// No description provided for @editProfileOccHint.
  ///
  /// In id, this message translates to:
  /// **'e.g. Profesional, Wiraswasta'**
  String get editProfileOccHint;

  /// No description provided for @editProfileBioHint.
  ///
  /// In id, this message translates to:
  /// **'e.g. Membangun kebebasan finansial'**
  String get editProfileBioHint;

  /// No description provided for @dailyPaceTitle.
  ///
  /// In id, this message translates to:
  /// **'Alokasi Harian (Daily Pace)'**
  String get dailyPaceTitle;

  /// No description provided for @dailyPaceSubtitle.
  ///
  /// In id, this message translates to:
  /// **'Batas belanja harian & ritme anggaran'**
  String get dailyPaceSubtitle;

  /// No description provided for @promoTitle.
  ///
  /// In id, this message translates to:
  /// **'Diskon & Promo Tagihan'**
  String get promoTitle;

  /// No description provided for @promoSaved.
  ///
  /// In id, this message translates to:
  /// **'Hemat {amount}'**
  String promoSaved(String amount);

  /// No description provided for @promoSubtitle.
  ///
  /// In id, this message translates to:
  /// **'Punya voucher atau diskon bulan ini?'**
  String get promoSubtitle;

  /// No description provided for @promoClose.
  ///
  /// In id, this message translates to:
  /// **'Tutup'**
  String get promoClose;

  /// No description provided for @promoUse.
  ///
  /// In id, this message translates to:
  /// **'Pakai Promo'**
  String get promoUse;

  /// No description provided for @promoNormalPrice.
  ///
  /// In id, this message translates to:
  /// **'Tarif Normal: {amount}'**
  String promoNormalPrice(String amount);

  /// No description provided for @promoPayAmount.
  ///
  /// In id, this message translates to:
  /// **'Bayar: {amount}'**
  String promoPayAmount(String amount);

  /// No description provided for @promoInputLabel.
  ///
  /// In id, this message translates to:
  /// **'Nominal Bayar Bulan Ini'**
  String get promoInputLabel;

  /// No description provided for @inboxFilterWarning.
  ///
  /// In id, this message translates to:
  /// **'Peringatan'**
  String get inboxFilterWarning;

  /// No description provided for @inboxFilterSystem.
  ///
  /// In id, this message translates to:
  /// **'Sistem'**
  String get inboxFilterSystem;

  /// No description provided for @inboxMarkAllRead.
  ///
  /// In id, this message translates to:
  /// **'Tandai Semua Dibaca'**
  String get inboxMarkAllRead;

  /// No description provided for @walletBindManual.
  ///
  /// In id, this message translates to:
  /// **'Tidak Terhubung (Input Manual)'**
  String get walletBindManual;

  /// No description provided for @walletBindOther.
  ///
  /// In id, this message translates to:
  /// **'Cari / Input Package Lain...'**
  String get walletBindOther;

  /// No description provided for @walletBindConnected.
  ///
  /// In id, this message translates to:
  /// **'Notifikasi transaksi otomatis terhubung ({pkg})'**
  String walletBindConnected(String pkg);

  /// No description provided for @walletBindHint.
  ///
  /// In id, this message translates to:
  /// **'Package Name (contoh: id.krom.bank)'**
  String get walletBindHint;

  /// No description provided for @walletBindTooltip.
  ///
  /// In id, this message translates to:
  /// **'Pilih dari Aplikasi Terpasang'**
  String get walletBindTooltip;

  /// No description provided for @txTransferIn.
  ///
  /// In id, this message translates to:
  /// **'Transfer Masuk'**
  String get txTransferIn;

  /// No description provided for @txTransferOut.
  ///
  /// In id, this message translates to:
  /// **'Transfer Keluar'**
  String get txTransferOut;

  /// No description provided for @exportFormatHeader.
  ///
  /// In id, this message translates to:
  /// **'PILIH FORMAT FILE LAPORAN'**
  String get exportFormatHeader;

  /// No description provided for @exportCsvTitle.
  ///
  /// In id, this message translates to:
  /// **'Simpan File CSV (.csv)'**
  String get exportCsvTitle;

  /// No description provided for @exportCsvSub.
  ///
  /// In id, this message translates to:
  /// **'Format koma terpisah (UTF-8 BOM), kompatibel semua spreadsheet'**
  String get exportCsvSub;

  /// No description provided for @exportExcelTitle.
  ///
  /// In id, this message translates to:
  /// **'Simpan File Excel (.xls)'**
  String get exportExcelTitle;

  /// No description provided for @exportExcelSub.
  ///
  /// In id, this message translates to:
  /// **'Format tabel buku kerja Microsoft Excel / Google Sheets'**
  String get exportExcelSub;

  /// No description provided for @exportSavedTo.
  ///
  /// In id, this message translates to:
  /// **'Berhasil disimpan ke:\n{path}'**
  String exportSavedTo(String path);

  /// No description provided for @walletBindHeader.
  ///
  /// In id, this message translates to:
  /// **'Hubungkan Notifikasi Aplikasi'**
  String get walletBindHeader;

  /// No description provided for @walletBindSearchApp.
  ///
  /// In id, this message translates to:
  /// **'Cari App'**
  String get walletBindSearchApp;

  /// No description provided for @inboxClearAll.
  ///
  /// In id, this message translates to:
  /// **'Hapus Semua'**
  String get inboxClearAll;

  /// No description provided for @inboxClearAllTitle.
  ///
  /// In id, this message translates to:
  /// **'Hapus Semua Pengingat?'**
  String get inboxClearAllTitle;

  /// No description provided for @inboxClearAllContent.
  ///
  /// In id, this message translates to:
  /// **'Semua riwayat pengingat akan dihapus secara permanen.'**
  String get inboxClearAllContent;

  /// No description provided for @inboxRemindersEmpty.
  ///
  /// In id, this message translates to:
  /// **'Belum ada pengingat atau tagihan tercatat.'**
  String get inboxRemindersEmpty;

  /// No description provided for @pocketTypeSavings.
  ///
  /// In id, this message translates to:
  /// **'Simpanan'**
  String get pocketTypeSavings;

  /// No description provided for @pocketTypeRetirement.
  ///
  /// In id, this message translates to:
  /// **'Masa Tua'**
  String get pocketTypeRetirement;

  /// No description provided for @pocketTypeEmergency.
  ///
  /// In id, this message translates to:
  /// **'Dana Darurat'**
  String get pocketTypeEmergency;

  /// No description provided for @pocketTypeGoal.
  ///
  /// In id, this message translates to:
  /// **'Target / Impian'**
  String get pocketTypeGoal;

  /// No description provided for @pocketTotalSaved.
  ///
  /// In id, this message translates to:
  /// **'Total Terkumpul di Kantong'**
  String get pocketTotalSaved;

  /// No description provided for @settingsDeleteProfileMultiDesc.
  ///
  /// In id, this message translates to:
  /// **'Profil @{username} beserta seluruh rekening, transaksi, kantong dana, dan langganannya akan dihapus dari perangkat. Anda akan beralih ke profil lain yang tersimpan.'**
  String settingsDeleteProfileMultiDesc(String username);

  /// No description provided for @settingsDeleteProfileSingleDesc.
  ///
  /// In id, this message translates to:
  /// **'Profil @{username} adalah satu-satunya profil. Menghapus profil ini akan meresetnya kembali ke pengaturan default.'**
  String settingsDeleteProfileSingleDesc(String username);

  /// No description provided for @settingsDeleteProfileConfirm.
  ///
  /// In id, this message translates to:
  /// **'Ya, Hapus Profil @{username}'**
  String settingsDeleteProfileConfirm(String username);

  /// No description provided for @settingsResetProfileConfirm.
  ///
  /// In id, this message translates to:
  /// **'Ya, Reset Profil @{username}'**
  String settingsResetProfileConfirm(String username);

  /// No description provided for @settingsClearTxDesc.
  ///
  /// In id, this message translates to:
  /// **'Semua riwayat transaksi pada profil @{username} akan dihapus dan saldo rekening dikembalikan ke 0.'**
  String settingsClearTxDesc(String username);

  /// No description provided for @settingsClearTxConfirm.
  ///
  /// In id, this message translates to:
  /// **'Ya, Bersihkan Semua Transaksi'**
  String get settingsClearTxConfirm;

  /// No description provided for @calNoSpendDay.
  ///
  /// In id, this message translates to:
  /// **'No-Spend Day'**
  String get calNoSpendDay;

  /// No description provided for @calHematSafe.
  ///
  /// In id, this message translates to:
  /// **'Hemat (Aman)'**
  String get calHematSafe;

  /// No description provided for @calOverPace.
  ///
  /// In id, this message translates to:
  /// **'Melebihi Alokasi'**
  String get calOverPace;

  /// No description provided for @calIncome.
  ///
  /// In id, this message translates to:
  /// **'Pemasukan'**
  String get calIncome;

  /// No description provided for @calExpense.
  ///
  /// In id, this message translates to:
  /// **'Pengeluaran'**
  String get calExpense;

  /// No description provided for @calDailyAllocation.
  ///
  /// In id, this message translates to:
  /// **'Alokasi Harian'**
  String get calDailyAllocation;

  /// No description provided for @calTxOnDate.
  ///
  /// In id, this message translates to:
  /// **'Transaksi Tanggal Ini ({count})'**
  String calTxOnDate(int count);

  /// No description provided for @calNoTxRecorded.
  ///
  /// In id, this message translates to:
  /// **'Tidak ada aktivitas transaksi tercatat'**
  String get calNoTxRecorded;

  /// No description provided for @settingsRouteCurrencyTitle.
  ///
  /// In id, this message translates to:
  /// **'Mata Uang Utama'**
  String get settingsRouteCurrencyTitle;

  /// No description provided for @settingsRouteCurrencySub.
  ///
  /// In id, this message translates to:
  /// **'Pilih mata uang tampilan & atur kurs patokan IDR'**
  String get settingsRouteCurrencySub;

  /// No description provided for @settingsRouteIncomeTargetTitle.
  ///
  /// In id, this message translates to:
  /// **'Target Pemasukan Bulanan'**
  String get settingsRouteIncomeTargetTitle;

  /// No description provided for @settingsRouteIncomeTargetSub.
  ///
  /// In id, this message translates to:
  /// **'Patokan rasio tagihan & tabungan di Audit Kesehatan'**
  String get settingsRouteIncomeTargetSub;

  /// No description provided for @settingsRouteCycleDayTitle.
  ///
  /// In id, this message translates to:
  /// **'Tanggal Mulai Siklus'**
  String get settingsRouteCycleDayTitle;

  /// No description provided for @settingsRouteCycleDaySub.
  ///
  /// In id, this message translates to:
  /// **'Tanggal awal perhitungan siklus anggaran bulanan'**
  String get settingsRouteCycleDaySub;

  /// No description provided for @settingsRouteStsWalletsTitle.
  ///
  /// In id, this message translates to:
  /// **'Rekening Safe-to-Spend'**
  String get settingsRouteStsWalletsTitle;

  /// No description provided for @settingsRouteStsWalletsSub.
  ///
  /// In id, this message translates to:
  /// **'Pilih rekening yang dihitung dalam dana aman harian'**
  String get settingsRouteStsWalletsSub;

  /// No description provided for @settingsRouteCategoriesTitle.
  ///
  /// In id, this message translates to:
  /// **'Kategori Transaksi'**
  String get settingsRouteCategoriesTitle;

  /// No description provided for @settingsRouteCategoriesSub.
  ///
  /// In id, this message translates to:
  /// **'Kelola daftar kategori pengeluaran & pemasukan'**
  String get settingsRouteCategoriesSub;

  /// No description provided for @settingsRouteBankAppsTitle.
  ///
  /// In id, this message translates to:
  /// **'Aplikasi Bank & E-Wallet'**
  String get settingsRouteBankAppsTitle;

  /// No description provided for @settingsRouteBankAppsSub.
  ///
  /// In id, this message translates to:
  /// **'Daftar aplikasi finansial yang didukung parser otomatis'**
  String get settingsRouteBankAppsSub;

  /// No description provided for @settingsRouteExportDataTitle.
  ///
  /// In id, this message translates to:
  /// **'Ekspor Data Transaksi'**
  String get settingsRouteExportDataTitle;

  /// No description provided for @settingsRouteExportDataSub.
  ///
  /// In id, this message translates to:
  /// **'Simpan laporan transaksi ke file CSV atau Excel (.xls)'**
  String get settingsRouteExportDataSub;

  /// No description provided for @settingsRouteClearTxTitle.
  ///
  /// In id, this message translates to:
  /// **'Bersihkan Riwayat Transaksi'**
  String get settingsRouteClearTxTitle;

  /// No description provided for @settingsRouteClearTxSub.
  ///
  /// In id, this message translates to:
  /// **'Hapus seluruh mutasi & reset saldo profil aktif'**
  String get settingsRouteClearTxSub;

  /// No description provided for @settingsRouteDeleteProfileTitle.
  ///
  /// In id, this message translates to:
  /// **'Hapus Profil'**
  String get settingsRouteDeleteProfileTitle;

  /// No description provided for @settingsRouteDeleteProfileSub.
  ///
  /// In id, this message translates to:
  /// **'Hapus atau reset akun profil aktif dari perangkat'**
  String get settingsRouteDeleteProfileSub;

  /// No description provided for @settingsRouteAboutAppTitle.
  ///
  /// In id, this message translates to:
  /// **'Tentang Aplikasi'**
  String get settingsRouteAboutAppTitle;

  /// No description provided for @settingsRouteAboutAppSub.
  ///
  /// In id, this message translates to:
  /// **'Informasi versi, lisensi, & status rilis'**
  String get settingsRouteAboutAppSub;

  /// No description provided for @profileEditTitle.
  ///
  /// In id, this message translates to:
  /// **'Edit Profil'**
  String get profileEditTitle;

  /// No description provided for @profileEditSub.
  ///
  /// In id, this message translates to:
  /// **'Perbarui informasi dan identitas profil'**
  String get profileEditSub;

  /// No description provided for @profileAddTitle.
  ///
  /// In id, this message translates to:
  /// **'Tambah Profil Baru'**
  String get profileAddTitle;

  /// No description provided for @profileAddSub.
  ///
  /// In id, this message translates to:
  /// **'Tambah akun profil baru di perangkat'**
  String get profileAddSub;

  /// No description provided for @healthFourPillars.
  ///
  /// In id, this message translates to:
  /// **'4 Pilar Rasio Keuangan'**
  String get healthFourPillars;

  /// No description provided for @healthIndexPrefix.
  ///
  /// In id, this message translates to:
  /// **'INDEKS'**
  String get healthIndexPrefix;

  /// No description provided for @healthLiquidAssets.
  ///
  /// In id, this message translates to:
  /// **'Likuiditas Rekening'**
  String get healthLiquidAssets;

  /// No description provided for @healthPocketReserves.
  ///
  /// In id, this message translates to:
  /// **'Cadangan Kantong'**
  String get healthPocketReserves;

  /// No description provided for @healthNotesActions.
  ///
  /// In id, this message translates to:
  /// **'CATATAN & TINDAKAN'**
  String get healthNotesActions;

  /// No description provided for @healthTierExcellent.
  ///
  /// In id, this message translates to:
  /// **'Prima'**
  String get healthTierExcellent;

  /// No description provided for @healthTierGood.
  ///
  /// In id, this message translates to:
  /// **'Stabil'**
  String get healthTierGood;

  /// No description provided for @healthTierCaution.
  ///
  /// In id, this message translates to:
  /// **'Waspada'**
  String get healthTierCaution;

  /// No description provided for @healthTierDeficit.
  ///
  /// In id, this message translates to:
  /// **'Kritis'**
  String get healthTierDeficit;

  /// No description provided for @healthHeadlineExcellent.
  ///
  /// In id, this message translates to:
  /// **'Keuanganmu Berada di Kondisi Prima!'**
  String get healthHeadlineExcellent;

  /// No description provided for @healthHeadlineGood.
  ///
  /// In id, this message translates to:
  /// **'Keuangan Stabil, Siap Ditingkatkan.'**
  String get healthHeadlineGood;

  /// No description provided for @healthHeadlineCaution.
  ///
  /// In id, this message translates to:
  /// **'Perlu Penyesuaian Pengeluaran.'**
  String get healthHeadlineCaution;

  /// No description provided for @healthHeadlineDeficit.
  ///
  /// In id, this message translates to:
  /// **'Arus Kas Memerlukan Evaluasi Segera.'**
  String get healthHeadlineDeficit;

  /// No description provided for @healthPillar1Title.
  ///
  /// In id, this message translates to:
  /// **'Dana Darurat (Runway)'**
  String get healthPillar1Title;

  /// No description provided for @healthPillar1DescPocket.
  ///
  /// In id, this message translates to:
  /// **'Cadangan di Kantong Darurat & saldo kas'**
  String get healthPillar1DescPocket;

  /// No description provided for @healthPillar1DescNoPocket.
  ///
  /// In id, this message translates to:
  /// **'Kemampuan bertahan jika tanpa pemasukan'**
  String get healthPillar1DescNoPocket;

  /// No description provided for @healthPillar1Value.
  ///
  /// In id, this message translates to:
  /// **'{months} Bulan'**
  String healthPillar1Value(String months);

  /// No description provided for @healthPillar1Bench.
  ///
  /// In id, this message translates to:
  /// **'Ideal: ≥ 3–6 Bulan'**
  String get healthPillar1Bench;

  /// No description provided for @healthPillar2Title.
  ///
  /// In id, this message translates to:
  /// **'Beban Tagihan Tetap'**
  String get healthPillar2Title;

  /// No description provided for @healthPillar2Desc.
  ///
  /// In id, this message translates to:
  /// **'Porsi langganan & cicilan dari pemasukan'**
  String get healthPillar2Desc;

  /// No description provided for @healthPillar2Bench.
  ///
  /// In id, this message translates to:
  /// **'Ideal: ≤ 30%'**
  String get healthPillar2Bench;

  /// No description provided for @healthPillar3Title.
  ///
  /// In id, this message translates to:
  /// **'Margin Tabungan Bersih'**
  String get healthPillar3Title;

  /// No description provided for @healthPillar3Desc.
  ///
  /// In id, this message translates to:
  /// **'Sisa arus kas yang berhasil disimpan'**
  String get healthPillar3Desc;

  /// No description provided for @healthPillar3Bench.
  ///
  /// In id, this message translates to:
  /// **'Ideal: ≥ 15–20%'**
  String get healthPillar3Bench;

  /// No description provided for @healthPillar4Title.
  ///
  /// In id, this message translates to:
  /// **'Disiplin Belanja Harian'**
  String get healthPillar4Title;

  /// No description provided for @healthPillar4Desc.
  ///
  /// In id, this message translates to:
  /// **'Kepatuhan pengeluaran terhadap batas aman'**
  String get healthPillar4Desc;

  /// No description provided for @healthPillar4Bench.
  ///
  /// In id, this message translates to:
  /// **'Target: Sangat Aman'**
  String get healthPillar4Bench;

  /// No description provided for @healthRecPillar1PocketLow.
  ///
  /// In id, this message translates to:
  /// **'Di Kantong: {current} • Rekomendasi isi {gap} menuju 3 bln ({target})'**
  String healthRecPillar1PocketLow(String current, String gap, String target);

  /// No description provided for @healthRecPillar1PocketMid.
  ///
  /// In id, this message translates to:
  /// **'Kantong Darurat ({current}) aman 3 bln! • Tambah {gap} menuju 6 bln ({target})'**
  String healthRecPillar1PocketMid(String current, String gap, String target);

  /// No description provided for @healthRecPillar1PocketFull.
  ///
  /// In id, this message translates to:
  /// **'Kantong Darurat prima ({current})! • Target 6 bln ({target}) terpenuhi penuh'**
  String healthRecPillar1PocketFull(String current, String target);

  /// No description provided for @healthRecPillar1NoPocketLow.
  ///
  /// In id, this message translates to:
  /// **'Target 3 bln: {target} • Rekomendasi buat Kantong Darurat & isi {gap}'**
  String healthRecPillar1NoPocketLow(String target, String gap);

  /// No description provided for @healthRecPillar1NoPocketOk.
  ///
  /// In id, this message translates to:
  /// **'Saldo rekening {liquid} cukup 3 bln ({target}) • Rekomendasi kunci ke Kantong Darurat agar aman'**
  String healthRecPillar1NoPocketOk(String liquid, String target);

  /// No description provided for @healthRecPillar2Ok.
  ///
  /// In id, this message translates to:
  /// **'Tagihan {bills}/bln • Batas ideal 30%: Maks {maxBills}/bln (Sangat Aman)'**
  String healthRecPillar2Ok(String bills, String maxBills);

  /// No description provided for @healthRecPillar2High.
  ///
  /// In id, this message translates to:
  /// **'Tagihan {bills}/bln lewat 30% ({maxBills}/bln) • Pangkas {excess}'**
  String healthRecPillar2High(String bills, String maxBills, String excess);

  /// No description provided for @healthRecPillar3Ok.
  ///
  /// In id, this message translates to:
  /// **'Tabungan {saved}/bln • Target 20% ({target}/bln) tercapai prima!'**
  String healthRecPillar3Ok(String saved, String target);

  /// No description provided for @healthRecPillar3Mid.
  ///
  /// In id, this message translates to:
  /// **'Tabungan {saved}/bln • Rekomendasi tambah {gap}/bln menuju 20%'**
  String healthRecPillar3Mid(String saved, String gap);

  /// No description provided for @healthRecPillar3Deficit.
  ///
  /// In id, this message translates to:
  /// **'Arus kas defisit • Rem belanja agar bisa menabung target 20% ({target}/bln)'**
  String healthRecPillar3Deficit(String target);

  /// No description provided for @healthRecPillar4Ok.
  ///
  /// In id, this message translates to:
  /// **'Batas belanja aman {daily}/hari • Sisa Safe-to-Spend: {monthly}'**
  String healthRecPillar4Ok(String daily, String monthly);

  /// No description provided for @healthRecPillar4Caution.
  ///
  /// In id, this message translates to:
  /// **'Pacing waspada • Jaga belanja maksimal {daily}/hari agar saldo tidak tergerus'**
  String healthRecPillar4Caution(String daily);

  /// No description provided for @healthRecPillar4Deficit.
  ///
  /// In id, this message translates to:
  /// **'Anggaran defisit • Tunda pengeluaran variabel dan dahulukan kebutuhan esensial'**
  String get healthRecPillar4Deficit;

  /// No description provided for @healthRecEmergency.
  ///
  /// In id, this message translates to:
  /// **'Target dana darurat 3 bulanmu {target}. Prioritaskan transfer berkala ke Kantong Darurat.'**
  String healthRecEmergency(String target);

  /// No description provided for @healthRecBills.
  ///
  /// In id, this message translates to:
  /// **'Beban tagihan rutin mencapai {bills}/bln (batas aman {maxBills}/bln). Evaluasi tagihan yang kurang bernilai guna.'**
  String healthRecBills(String bills, String maxBills);

  /// No description provided for @healthRecSavings.
  ///
  /// In id, this message translates to:
  /// **'Margin tabungan bulan ini baru {saved}. Targetkan simpanan minimal {target} (20%) di awal gajian.'**
  String healthRecSavings(String saved, String target);

  /// No description provided for @healthRecPacing.
  ///
  /// In id, this message translates to:
  /// **'Pacing belanja harian mendekati batas aman ({daily}/hari). Rem pengeluaran variabel agar alokasi tetap terjaga.'**
  String healthRecPacing(String daily);

  /// No description provided for @healthRecNoPockets.
  ///
  /// In id, this message translates to:
  /// **'Kamu belum memiliki Kantong Tabungan. Buat kantong alokasi untuk memisahkan dana jajan dari simpanan.'**
  String get healthRecNoPockets;

  /// No description provided for @healthRecAllGood.
  ///
  /// In id, this message translates to:
  /// **'Kondisi keuanganmu luar biasa prima! Cadangan darurat dan rasio simpanan aman, lanjutkan alokasi jangka panjang.'**
  String get healthRecAllGood;

  /// No description provided for @healthAliveHeadlineExcellent.
  ///
  /// In id, this message translates to:
  /// **'Prima. Ritme dan cadanganmu sudah solid.'**
  String get healthAliveHeadlineExcellent;

  /// No description provided for @healthAliveHeadlineGood.
  ///
  /// In id, this message translates to:
  /// **'Stabil. Satu fokus lagi biar makin tenang.'**
  String get healthAliveHeadlineGood;

  /// No description provided for @healthAliveHeadlineCaution.
  ///
  /// In id, this message translates to:
  /// **'Tipis. Rem belanja dulu sampai gajian tiba.'**
  String get healthAliveHeadlineCaution;

  /// No description provided for @healthAliveHeadlineDeficit.
  ///
  /// In id, this message translates to:
  /// **'Kritis. Fokus amankan tagihan dan kas harian.'**
  String get healthAliveHeadlineDeficit;

  /// No description provided for @healthScoreShareHeader.
  ///
  /// In id, this message translates to:
  /// **'Porsi skor dari 4 indikator'**
  String get healthScoreShareHeader;

  /// No description provided for @healthScoreMissing.
  ///
  /// In id, this message translates to:
  /// **'kurang {points} poin'**
  String healthScoreMissing(String points);

  /// No description provided for @healthScoreFull.
  ///
  /// In id, this message translates to:
  /// **'skor penuh'**
  String get healthScoreFull;

  /// No description provided for @healthShortEmergency.
  ///
  /// In id, this message translates to:
  /// **'Darurat'**
  String get healthShortEmergency;

  /// No description provided for @healthShortBills.
  ///
  /// In id, this message translates to:
  /// **'Tagihan'**
  String get healthShortBills;

  /// No description provided for @healthShortSavings.
  ///
  /// In id, this message translates to:
  /// **'Tabungan'**
  String get healthShortSavings;

  /// No description provided for @healthShortPacing.
  ///
  /// In id, this message translates to:
  /// **'Ritme'**
  String get healthShortPacing;

  /// No description provided for @healthBalanceLiquidShort.
  ///
  /// In id, this message translates to:
  /// **'Dana likuid'**
  String get healthBalanceLiquidShort;

  /// No description provided for @healthBalancePocketShort.
  ///
  /// In id, this message translates to:
  /// **'Kantong'**
  String get healthBalancePocketShort;

  /// No description provided for @healthBalanceReadyPct.
  ///
  /// In id, this message translates to:
  /// **'{pct}% siap pakai'**
  String healthBalanceReadyPct(int pct);

  /// No description provided for @healthBalanceSavedPct.
  ///
  /// In id, this message translates to:
  /// **'{pct}% tersimpan'**
  String healthBalanceSavedPct(int pct);

  /// No description provided for @healthTabFocusTag.
  ///
  /// In id, this message translates to:
  /// **'{name}  ·  Fokus'**
  String healthTabFocusTag(String name);

  /// No description provided for @healthTabCriticalTag.
  ///
  /// In id, this message translates to:
  /// **'{name}  ·  Kritis'**
  String healthTabCriticalTag(String name);

  /// No description provided for @healthTabWeightTag.
  ///
  /// In id, this message translates to:
  /// **'{name}  ·  Bobot {weight}%'**
  String healthTabWeightTag(String name, int weight);

  /// No description provided for @healthDetailLabel.
  ///
  /// In id, this message translates to:
  /// **'Detail'**
  String get healthDetailLabel;

  /// No description provided for @healthCloseLabel.
  ///
  /// In id, this message translates to:
  /// **'Tutup'**
  String get healthCloseLabel;

  /// No description provided for @healthMonthUnit.
  ///
  /// In id, this message translates to:
  /// **'bln'**
  String get healthMonthUnit;

  /// No description provided for @healthCurrentBalanceLabel.
  ///
  /// In id, this message translates to:
  /// **'Saldo saat ini'**
  String get healthCurrentBalanceLabel;

  /// No description provided for @healthCurrentBillLabel.
  ///
  /// In id, this message translates to:
  /// **'Tagihan aktif'**
  String get healthCurrentBillLabel;

  /// No description provided for @healthCurrentSavedLabel.
  ///
  /// In id, this message translates to:
  /// **'Tabungan bulan ini'**
  String get healthCurrentSavedLabel;

  /// No description provided for @healthDailyLimitLabel.
  ///
  /// In id, this message translates to:
  /// **'Batas harian'**
  String get healthDailyLimitLabel;

  /// No description provided for @healthTarget3Months.
  ///
  /// In id, this message translates to:
  /// **'Target 3 bln'**
  String get healthTarget3Months;

  /// No description provided for @healthTargetMax30.
  ///
  /// In id, this message translates to:
  /// **'Batas 30%'**
  String get healthTargetMax30;

  /// No description provided for @healthTargetMin20.
  ///
  /// In id, this message translates to:
  /// **'Target 20%'**
  String get healthTargetMin20;

  /// No description provided for @healthTargetMonthly.
  ///
  /// In id, this message translates to:
  /// **'Sisa bulan ini'**
  String get healthTargetMonthly;

  /// No description provided for @healthMathRow.
  ///
  /// In id, this message translates to:
  /// **'Skor {score} × {weight}% = +{pts} poin'**
  String healthMathRow(int score, int weight, String pts);

  /// No description provided for @healthImpactJump.
  ///
  /// In id, this message translates to:
  /// **'Target: {from} → {to} (+{delta})'**
  String healthImpactJump(int from, int to, String delta);

  /// No description provided for @healthImpactCollapsed.
  ///
  /// In id, this message translates to:
  /// **'Penuh → skor {from} naik ke {to}'**
  String healthImpactCollapsed(int from, int to);

  /// No description provided for @healthImpactOptimal.
  ///
  /// In id, this message translates to:
  /// **'Porsi penuh +{maxPts} poin terjaga'**
  String healthImpactOptimal(int maxPts);

  /// No description provided for @healthCtaFillPocket.
  ///
  /// In id, this message translates to:
  /// **'Isi Kantong'**
  String get healthCtaFillPocket;

  /// No description provided for @healthCtaOpenEmergencyPocket.
  ///
  /// In id, this message translates to:
  /// **'Buka Kantong Darurat'**
  String get healthCtaOpenEmergencyPocket;

  /// No description provided for @healthCtaCreatePocket.
  ///
  /// In id, this message translates to:
  /// **'Buat Kantong'**
  String get healthCtaCreatePocket;

  /// No description provided for @healthCtaCheckBills.
  ///
  /// In id, this message translates to:
  /// **'Cek Tagihan'**
  String get healthCtaCheckBills;

  /// No description provided for @healthCtaOpenPockets.
  ///
  /// In id, this message translates to:
  /// **'Atur Kantong'**
  String get healthCtaOpenPockets;

  /// No description provided for @healthCtaAdjustSafeSpend.
  ///
  /// In id, this message translates to:
  /// **'Atur Safe-to-Spend'**
  String get healthCtaAdjustSafeSpend;

  /// No description provided for @healthBillsCardTitle.
  ///
  /// In id, this message translates to:
  /// **'Beban tagihan'**
  String get healthBillsCardTitle;

  /// No description provided for @healthBillsSafeNote.
  ///
  /// In id, this message translates to:
  /// **'Aman · maks 30%'**
  String get healthBillsSafeNote;

  /// No description provided for @healthBillsHighNote.
  ///
  /// In id, this message translates to:
  /// **'Tinggi · maks 30%'**
  String get healthBillsHighNote;

  /// No description provided for @healthSavingsCardTitle.
  ///
  /// In id, this message translates to:
  /// **'Sisa tabungan'**
  String get healthSavingsCardTitle;

  /// No description provided for @healthSavingsOkNote.
  ///
  /// In id, this message translates to:
  /// **'Surplus · min 20%'**
  String get healthSavingsOkNote;

  /// No description provided for @healthSavingsLowNote.
  ///
  /// In id, this message translates to:
  /// **'Kurang · min 20%'**
  String get healthSavingsLowNote;

  /// No description provided for @healthMin20Tag.
  ///
  /// In id, this message translates to:
  /// **'min 20%'**
  String get healthMin20Tag;

  /// No description provided for @healthPacingCardTitle.
  ///
  /// In id, this message translates to:
  /// **'Ritme belanja'**
  String get healthPacingCardTitle;

  /// No description provided for @healthPacingSub.
  ///
  /// In id, this message translates to:
  /// **'Batas {daily}/hr · {days} hari lagi'**
  String healthPacingSub(String daily, int days);

  /// No description provided for @healthPacingNoData.
  ///
  /// In id, this message translates to:
  /// **'Belum ada saldo operasional'**
  String get healthPacingNoData;

  /// No description provided for @healthDayStart.
  ///
  /// In id, this message translates to:
  /// **'Hari 1'**
  String get healthDayStart;

  /// No description provided for @healthDayNow.
  ///
  /// In id, this message translates to:
  /// **'Hari ini'**
  String get healthDayNow;

  /// No description provided for @healthDayEnd.
  ///
  /// In id, this message translates to:
  /// **'Hari {lastDay}'**
  String healthDayEnd(int lastDay);

  /// No description provided for @healthInsufficientData.
  ///
  /// In id, this message translates to:
  /// **'Belum cukup data bulan ini'**
  String get healthInsufficientData;

  /// No description provided for @inboxJustNow.
  ///
  /// In id, this message translates to:
  /// **'Baru saja'**
  String get inboxJustNow;

  /// No description provided for @inboxMinutesAgo.
  ///
  /// In id, this message translates to:
  /// **'{minutes} mnt lalu'**
  String inboxMinutesAgo(int minutes);

  /// No description provided for @inboxPickWallet.
  ///
  /// In id, this message translates to:
  /// **'Pilih Dompet'**
  String get inboxPickWallet;

  /// No description provided for @inboxSwipeHint.
  ///
  /// In id, this message translates to:
  /// **'Geser kanan untuk terima, kiri untuk tolak'**
  String get inboxSwipeHint;

  /// No description provided for @inboxEditTitle.
  ///
  /// In id, this message translates to:
  /// **'Sesuaikan Transaksi'**
  String get inboxEditTitle;

  /// No description provided for @inboxEditSubWallet.
  ///
  /// In id, this message translates to:
  /// **'Rekening: {walletName}'**
  String inboxEditSubWallet(String walletName);

  /// No description provided for @inboxEditSubDefault.
  ///
  /// In id, this message translates to:
  /// **'Ubah nominal & tipe transaksi'**
  String get inboxEditSubDefault;

  /// No description provided for @inboxEditAmountLabel.
  ///
  /// In id, this message translates to:
  /// **'NOMINAL TRANSAKSI'**
  String get inboxEditAmountLabel;

  /// No description provided for @inboxEditMerchantLabel.
  ///
  /// In id, this message translates to:
  /// **'MERCHANT / PENERIMA / CATATAN'**
  String get inboxEditMerchantLabel;

  /// No description provided for @inboxEditMerchantHint.
  ///
  /// In id, this message translates to:
  /// **'Contoh: Kopi Kenangan, Transfer Budi'**
  String get inboxEditMerchantHint;

  /// No description provided for @inboxEditSaveBtn.
  ///
  /// In id, this message translates to:
  /// **'Simpan Perubahan'**
  String get inboxEditSaveBtn;

  /// No description provided for @inboxReassignTitle.
  ///
  /// In id, this message translates to:
  /// **'Pilih Dompet / Workspace'**
  String get inboxReassignTitle;

  /// No description provided for @inboxReassignSub.
  ///
  /// In id, this message translates to:
  /// **'Alihkan transaksi auto-log ini ke rekening atau akun yang benar.'**
  String get inboxReassignSub;

  /// No description provided for @inboxReassignMainAccount.
  ///
  /// In id, this message translates to:
  /// **'Akun Utama'**
  String get inboxReassignMainAccount;

  /// No description provided for @inboxReassignSuccess.
  ///
  /// In id, this message translates to:
  /// **'Dialihkan ke {profileName} • {walletName}'**
  String inboxReassignSuccess(String profileName, String walletName);

  /// No description provided for @inboxSnackConfirmed.
  ///
  /// In id, this message translates to:
  /// **'Transaksi terkonfirmasi benar'**
  String get inboxSnackConfirmed;

  /// No description provided for @inboxSnackRejected.
  ///
  /// In id, this message translates to:
  /// **'Transaksi dibatalkan & saldo dipulihkan'**
  String get inboxSnackRejected;

  /// No description provided for @inboxSnackEdited.
  ///
  /// In id, this message translates to:
  /// **'Transaksi berhasil disesuaikan'**
  String get inboxSnackEdited;

  /// No description provided for @catAddBtn.
  ///
  /// In id, this message translates to:
  /// **'+ Tambah'**
  String get catAddBtn;

  /// No description provided for @catCancelBtn.
  ///
  /// In id, this message translates to:
  /// **'Batal'**
  String get catCancelBtn;

  /// No description provided for @catSaveBtn.
  ///
  /// In id, this message translates to:
  /// **'Simpan'**
  String get catSaveBtn;

  /// No description provided for @catDefaultFood.
  ///
  /// In id, this message translates to:
  /// **'Makanan & Minuman'**
  String get catDefaultFood;

  /// No description provided for @catDefaultCoffee.
  ///
  /// In id, this message translates to:
  /// **'Kopi & Kafe'**
  String get catDefaultCoffee;

  /// No description provided for @catDefaultTransport.
  ///
  /// In id, this message translates to:
  /// **'Transportasi'**
  String get catDefaultTransport;

  /// No description provided for @catDefaultShopping.
  ///
  /// In id, this message translates to:
  /// **'Belanja & Kebutuhan'**
  String get catDefaultShopping;

  /// No description provided for @catDefaultBills.
  ///
  /// In id, this message translates to:
  /// **'Tagihan & Utilitas'**
  String get catDefaultBills;

  /// No description provided for @catDefaultHousing.
  ///
  /// In id, this message translates to:
  /// **'Rumah & Kos'**
  String get catDefaultHousing;

  /// No description provided for @catDefaultDebt.
  ///
  /// In id, this message translates to:
  /// **'Cicilan & Utang'**
  String get catDefaultDebt;

  /// No description provided for @catDefaultEntertainment.
  ///
  /// In id, this message translates to:
  /// **'Hiburan & Langganan'**
  String get catDefaultEntertainment;

  /// No description provided for @catDefaultTravel.
  ///
  /// In id, this message translates to:
  /// **'Travel & Liburan'**
  String get catDefaultTravel;

  /// No description provided for @catDefaultHealth.
  ///
  /// In id, this message translates to:
  /// **'Kesehatan'**
  String get catDefaultHealth;

  /// No description provided for @catDefaultFitness.
  ///
  /// In id, this message translates to:
  /// **'Olahraga & Kebugaran'**
  String get catDefaultFitness;

  /// No description provided for @catDefaultPersonalCare.
  ///
  /// In id, this message translates to:
  /// **'Perawatan & Kecantikan'**
  String get catDefaultPersonalCare;

  /// No description provided for @catDefaultEducation.
  ///
  /// In id, this message translates to:
  /// **'Pendidikan & Kursus'**
  String get catDefaultEducation;

  /// No description provided for @catDefaultFamily.
  ///
  /// In id, this message translates to:
  /// **'Keluarga & Anak'**
  String get catDefaultFamily;

  /// No description provided for @catDefaultCharity.
  ///
  /// In id, this message translates to:
  /// **'Donasi & Sosial'**
  String get catDefaultCharity;

  /// No description provided for @catDefaultPets.
  ///
  /// In id, this message translates to:
  /// **'Hewan Peliharaan'**
  String get catDefaultPets;

  /// No description provided for @catDefaultSalary.
  ///
  /// In id, this message translates to:
  /// **'Gaji & Pendapatan Pokok'**
  String get catDefaultSalary;

  /// No description provided for @catDefaultBonus.
  ///
  /// In id, this message translates to:
  /// **'Bonus & Freelance'**
  String get catDefaultBonus;

  /// No description provided for @catDefaultBusiness.
  ///
  /// In id, this message translates to:
  /// **'Usaha & Penjualan'**
  String get catDefaultBusiness;

  /// No description provided for @catDefaultInvestment.
  ///
  /// In id, this message translates to:
  /// **'Investasi & Bunga'**
  String get catDefaultInvestment;

  /// No description provided for @catDefaultGifts.
  ///
  /// In id, this message translates to:
  /// **'Hadiah & Cashback'**
  String get catDefaultGifts;

  /// No description provided for @catDefaultOtherIncome.
  ///
  /// In id, this message translates to:
  /// **'Pendapatan Lainnya'**
  String get catDefaultOtherIncome;

  /// No description provided for @catDefaultTransfer.
  ///
  /// In id, this message translates to:
  /// **'Transfer Antar Rekening'**
  String get catDefaultTransfer;

  /// No description provided for @healthStatusComfortable.
  ///
  /// In id, this message translates to:
  /// **'Sangat Aman'**
  String get healthStatusComfortable;

  /// No description provided for @healthStatusCaution.
  ///
  /// In id, this message translates to:
  /// **'Perlu Hati-Hati'**
  String get healthStatusCaution;

  /// No description provided for @healthStatusDeficit.
  ///
  /// In id, this message translates to:
  /// **'Defisit Tagihan'**
  String get healthStatusDeficit;

  /// No description provided for @swipeConfirmCorrect.
  ///
  /// In id, this message translates to:
  /// **'Benar'**
  String get swipeConfirmCorrect;

  /// No description provided for @swipeRejectWrong.
  ///
  /// In id, this message translates to:
  /// **'Salah'**
  String get swipeRejectWrong;

  /// No description provided for @notifStreakExceededTitle.
  ///
  /// In id, this message translates to:
  /// **'Batas Belanja Harian Terlampaui'**
  String get notifStreakExceededTitle;

  /// No description provided for @notifStreakExceededWithStreak.
  ///
  /// In id, this message translates to:
  /// **'Pengeluaran hari ini telah melampaui kuota harian. Pertahankan kendali agar streak hemat {streak} hari tidak terhenti.'**
  String notifStreakExceededWithStreak(int streak);

  /// No description provided for @notifStreakExceededBody.
  ///
  /// In id, this message translates to:
  /// **'Pengeluaran hari ini telah melampaui kuota harian Safe-to-Spend. Tahan pengeluaran sebelum siklus berganti.'**
  String get notifStreakExceededBody;

  /// No description provided for @notifStreakNearTitle.
  ///
  /// In id, this message translates to:
  /// **'Mendekati Batas Belanja Harian'**
  String get notifStreakNearTitle;

  /// No description provided for @notifStreakNearWithStreak.
  ///
  /// In id, this message translates to:
  /// **'Pengeluaran hari ini mencapai {percent}% dari kuota. Batasi belanja agar streak hemat {streak} hari tetap terjaga.'**
  String notifStreakNearWithStreak(int percent, int streak);

  /// No description provided for @notifStreakNearBody.
  ///
  /// In id, this message translates to:
  /// **'Pengeluaran hari ini telah mencapai {percent}% dari alokasi harian Safe-to-Spend.'**
  String notifStreakNearBody(int percent);

  /// No description provided for @notifBillH3Title.
  ///
  /// In id, this message translates to:
  /// **'Tagihan {title} (H-3)'**
  String notifBillH3Title(String title);

  /// No description provided for @notifBillH3Body.
  ///
  /// In id, this message translates to:
  /// **'{amount} jatuh tempo 3 hari lagi (Tgl {day}).'**
  String notifBillH3Body(String amount, int day);

  /// No description provided for @notifBillH1Title.
  ///
  /// In id, this message translates to:
  /// **'Tagihan {title} Besok'**
  String notifBillH1Title(String title);

  /// No description provided for @notifBillH1Body.
  ///
  /// In id, this message translates to:
  /// **'{amount} jatuh tempo besok. Pastikan saldo cukup.'**
  String notifBillH1Body(String amount);

  /// No description provided for @notifBillH0Title.
  ///
  /// In id, this message translates to:
  /// **'Tagihan {title} Hari Ini'**
  String notifBillH0Title(String title);

  /// No description provided for @notifBillH0Body.
  ///
  /// In id, this message translates to:
  /// **'{amount} jatuh tempo hari ini. Buka untuk tandai lunas.'**
  String notifBillH0Body(String amount);

  /// No description provided for @notifAutoDeductTitle.
  ///
  /// In id, this message translates to:
  /// **'Tagihan Berhasil Didebet: {title}'**
  String notifAutoDeductTitle(String title);

  /// No description provided for @notifAutoDeductBody.
  ///
  /// In id, this message translates to:
  /// **'Pembayaran {amount} telah otomatis dipotong dari dompet.'**
  String notifAutoDeductBody(String amount);

  /// No description provided for @dailyPaceRemainingDays.
  ///
  /// In id, this message translates to:
  /// **'Sisa Hari Bulan Ini'**
  String get dailyPaceRemainingDays;

  /// No description provided for @dailyPaceDaysCount.
  ///
  /// In id, this message translates to:
  /// **'{days} Hari'**
  String dailyPaceDaysCount(int days);

  /// No description provided for @dailyPaceSafeLimit.
  ///
  /// In id, this message translates to:
  /// **'Batas Aman Belanja / Hari'**
  String get dailyPaceSafeLimit;

  /// No description provided for @dailyPaceTodayExpense.
  ///
  /// In id, this message translates to:
  /// **'Pengeluaran Hari Ini'**
  String get dailyPaceTodayExpense;

  /// No description provided for @dailyPaceRemainingQuota.
  ///
  /// In id, this message translates to:
  /// **'Sisa Kuota Hari Ini'**
  String get dailyPaceRemainingQuota;

  /// No description provided for @dailyPaceOverQuota.
  ///
  /// In id, this message translates to:
  /// **'Melebihi Kuota'**
  String get dailyPaceOverQuota;

  /// No description provided for @dailyPaceFooter.
  ///
  /// In id, this message translates to:
  /// **'Menjaga belanja rata-rata harian Anda di bawah angka ini akan menjamin keuangan tetap surplus hingga akhir bulan.'**
  String get dailyPaceFooter;

  /// No description provided for @stsStatusPrefix.
  ///
  /// In id, this message translates to:
  /// **'Status: {status}'**
  String stsStatusPrefix(String status);

  /// No description provided for @stsTotalAssetsCount.
  ///
  /// In id, this message translates to:
  /// **'Total Aset ({count} Akun)'**
  String stsTotalAssetsCount(int count);

  /// No description provided for @stsPerDaySuffix.
  ///
  /// In id, this message translates to:
  /// **'/ hr'**
  String get stsPerDaySuffix;

  /// No description provided for @stsAllWalletsDesc.
  ///
  /// In id, this message translates to:
  /// **'Dihitung dari seluruh rekening Anda. Uang ini aman dibelanjakan tanpa khawatir tagihan bulanan gagal bayar.'**
  String get stsAllWalletsDesc;

  /// No description provided for @stsSelectedWalletsDesc.
  ///
  /// In id, this message translates to:
  /// **'Dihitung hanya dari rekening operasional ({count} rekening). Tagihan dan saldo rekening tabungan lain tidak dicampur.'**
  String stsSelectedWalletsDesc(int count);

  /// No description provided for @stsSettingsHint.
  ///
  /// In id, this message translates to:
  /// **'Pilihan rekening operasional dapat diatur di Pengaturan > Siklus Anggaran & Safe-to-Spend.'**
  String get stsSettingsHint;

  /// No description provided for @chartLegendIn.
  ///
  /// In id, this message translates to:
  /// **'Masuk'**
  String get chartLegendIn;

  /// No description provided for @chartLegendOut.
  ///
  /// In id, this message translates to:
  /// **'Keluar'**
  String get chartLegendOut;

  /// No description provided for @walletDeckEmptyTitle.
  ///
  /// In id, this message translates to:
  /// **'Belum Ada Rekening'**
  String get walletDeckEmptyTitle;

  /// No description provided for @walletDeckEmptyDesc.
  ///
  /// In id, this message translates to:
  /// **'Belum ada rekening atau dompet digital yang terhubung.'**
  String get walletDeckEmptyDesc;

  /// No description provided for @walletDeckEmptyHint.
  ///
  /// In id, this message translates to:
  /// **'Ketuk tombol + di bawah untuk menambahkan'**
  String get walletDeckEmptyHint;

  /// No description provided for @manageLabel.
  ///
  /// In id, this message translates to:
  /// **'Kelola'**
  String get manageLabel;

  /// No description provided for @searchTxHint.
  ///
  /// In id, this message translates to:
  /// **'Cari transaksi, rekening, merchant...'**
  String get searchTxHint;

  /// No description provided for @filterTxTitle.
  ///
  /// In id, this message translates to:
  /// **'Filter Transaksi'**
  String get filterTxTitle;

  /// No description provided for @filterTxTypeHeader.
  ///
  /// In id, this message translates to:
  /// **'TIPE TRANSAKSI'**
  String get filterTxTypeHeader;

  /// No description provided for @filterChipTypePrefix.
  ///
  /// In id, this message translates to:
  /// **'Tipe: {label}'**
  String filterChipTypePrefix(String label);

  /// No description provided for @filterChipStatusPrefix.
  ///
  /// In id, this message translates to:
  /// **'Status: {label}'**
  String filterChipStatusPrefix(String label);

  /// No description provided for @walletAvailableBalance.
  ///
  /// In id, this message translates to:
  /// **'Saldo Tersedia'**
  String get walletAvailableBalance;

  /// No description provided for @pocketTxFrom.
  ///
  /// In id, this message translates to:
  /// **'Dari {wallet} • {date}'**
  String pocketTxFrom(String wallet, String date);

  /// No description provided for @pocketTxTo.
  ///
  /// In id, this message translates to:
  /// **'Ke {wallet} • {date}'**
  String pocketTxTo(String wallet, String date);

  /// No description provided for @pocketTxDepositDefault.
  ///
  /// In id, this message translates to:
  /// **'Setoran Kantong'**
  String get pocketTxDepositDefault;

  /// No description provided for @pocketTxWithdrawDefault.
  ///
  /// In id, this message translates to:
  /// **'Penarikan Kantong'**
  String get pocketTxWithdrawDefault;

  /// No description provided for @walletDetailSearchResults.
  ///
  /// In id, this message translates to:
  /// **'Hasil Pencarian ({count})'**
  String walletDetailSearchResults(int count);

  /// No description provided for @walletDetailHistoryTitle.
  ///
  /// In id, this message translates to:
  /// **'Riwayat Transaksi'**
  String get walletDetailHistoryTitle;

  /// No description provided for @walletDetailTxCount.
  ///
  /// In id, this message translates to:
  /// **'{count} transaksi'**
  String walletDetailTxCount(int count);

  /// No description provided for @walletDetailNoMatch.
  ///
  /// In id, this message translates to:
  /// **'Tidak ada transaksi yang cocok'**
  String get walletDetailNoMatch;

  /// No description provided for @walletDetailNoMutations.
  ///
  /// In id, this message translates to:
  /// **'Belum ada mutasi transaksi'**
  String get walletDetailNoMutations;

  /// No description provided for @walletDetailOfflineBadge.
  ///
  /// In id, this message translates to:
  /// **'Offline & Terenkripsi'**
  String get walletDetailOfflineBadge;

  /// No description provided for @walletDetailPickAppTitle.
  ///
  /// In id, this message translates to:
  /// **'Pilih Aplikasi'**
  String get walletDetailPickAppTitle;

  /// No description provided for @walletDetailPickAppSub.
  ///
  /// In id, this message translates to:
  /// **'Cari bank atau e-wallet di HP Anda'**
  String get walletDetailPickAppSub;

  /// No description provided for @walletDetailAdjustTitle.
  ///
  /// In id, this message translates to:
  /// **'Penyesuaian Saldo: {name}'**
  String walletDetailAdjustTitle(String name);

  /// No description provided for @walletDetailAdjustSub.
  ///
  /// In id, this message translates to:
  /// **'Ubah saldo awal & preferensi rekening'**
  String get walletDetailAdjustSub;

  /// No description provided for @walletDetailTxTitle.
  ///
  /// In id, this message translates to:
  /// **'Catat Transaksi'**
  String get walletDetailTxTitle;

  /// No description provided for @walletDetailTxSub.
  ///
  /// In id, this message translates to:
  /// **'Rekening: {name}'**
  String walletDetailTxSub(String name);

  /// No description provided for @historySearchCount.
  ///
  /// In id, this message translates to:
  /// **'Hasil Pencarian: {count} Transaksi'**
  String historySearchCount(int count);

  /// No description provided for @historyFilterCount.
  ///
  /// In id, this message translates to:
  /// **'Hasil Filter: {count} Transaksi'**
  String historyFilterCount(int count);

  /// No description provided for @historyDayTxCount.
  ///
  /// In id, this message translates to:
  /// **'//  {count} TRANSAKSI'**
  String historyDayTxCount(int count);

  /// No description provided for @historyEmptyDate.
  ///
  /// In id, this message translates to:
  /// **'Tidak Ada Transaksi di Tanggal Ini'**
  String get historyEmptyDate;

  /// No description provided for @historyTitleCalendar.
  ///
  /// In id, this message translates to:
  /// **'Aktivitas\nKeuangan'**
  String get historyTitleCalendar;

  /// No description provided for @historyTitleDefault.
  ///
  /// In id, this message translates to:
  /// **'Riwayat\nTransaksi'**
  String get historyTitleDefault;

  /// No description provided for @historySubCalendar.
  ///
  /// In id, this message translates to:
  /// **'Kalender Aktivitas & Arus Kas'**
  String get historySubCalendar;

  /// No description provided for @historySubFiltered.
  ///
  /// In id, this message translates to:
  /// **'Total Pengeluaran: {amount}'**
  String historySubFiltered(String amount);

  /// No description provided for @historyTooltipCard.
  ///
  /// In id, this message translates to:
  /// **'Tampilan Kartu'**
  String get historyTooltipCard;

  /// No description provided for @historyTooltipCalendar.
  ///
  /// In id, this message translates to:
  /// **'Kalender Aktivitas'**
  String get historyTooltipCalendar;

  /// No description provided for @txEditSubDefault.
  ///
  /// In id, this message translates to:
  /// **'Ubah rincian mutasi transaksi'**
  String get txEditSubDefault;

  /// No description provided for @txWalletDefault.
  ///
  /// In id, this message translates to:
  /// **'Rekening'**
  String get txWalletDefault;

  /// No description provided for @pocketMutationsCount.
  ///
  /// In id, this message translates to:
  /// **'{count} mutasi'**
  String pocketMutationsCount(int count);

  /// No description provided for @pocketDeleteLabel.
  ///
  /// In id, this message translates to:
  /// **'Hapus Kantong'**
  String get pocketDeleteLabel;

  /// No description provided for @pocketDepositBtn.
  ///
  /// In id, this message translates to:
  /// **'Isi Dana'**
  String get pocketDepositBtn;

  /// No description provided for @pocketWithdrawBtn.
  ///
  /// In id, this message translates to:
  /// **'Tarik Dana'**
  String get pocketWithdrawBtn;

  /// No description provided for @pocketDepositSheetTitle.
  ///
  /// In id, this message translates to:
  /// **'Isi Dana ke Kantong'**
  String get pocketDepositSheetTitle;

  /// No description provided for @pocketWithdrawSheetTitle.
  ///
  /// In id, this message translates to:
  /// **'Tarik Dana ke Rekening'**
  String get pocketWithdrawSheetTitle;

  /// No description provided for @pocketDepositSheetSub.
  ///
  /// In id, this message translates to:
  /// **'Pilih rekening asal untuk memindahkan dana ke {name}.'**
  String pocketDepositSheetSub(String name);

  /// No description provided for @pocketWithdrawSheetSub.
  ///
  /// In id, this message translates to:
  /// **'Pilih rekening tujuan penarikan dari {name}.'**
  String pocketWithdrawSheetSub(String name);

  /// No description provided for @pocketNameRequired.
  ///
  /// In id, this message translates to:
  /// **'Nama kantong wajib diisi'**
  String get pocketNameRequired;

  /// No description provided for @pocketInsufficientBalance.
  ///
  /// In id, this message translates to:
  /// **'Saldo tidak cukup (Maks {max})'**
  String pocketInsufficientBalance(String max);

  /// No description provided for @pocketCreateNow.
  ///
  /// In id, this message translates to:
  /// **'Buat Kantong Sekarang'**
  String get pocketCreateNow;

  /// No description provided for @subsNotFoundTitle.
  ///
  /// In id, this message translates to:
  /// **'Tagihan Tidak Ditemukan'**
  String get subsNotFoundTitle;

  /// No description provided for @subsNotFoundQuery.
  ///
  /// In id, this message translates to:
  /// **'Tidak ada tagihan yang cocok dengan \"{query}\".'**
  String subsNotFoundQuery(String query);

  /// No description provided for @subsNotFoundFilter.
  ///
  /// In id, this message translates to:
  /// **'Tidak ada tagihan dalam filter ini.'**
  String get subsNotFoundFilter;

  /// No description provided for @subsHintExample.
  ///
  /// In id, this message translates to:
  /// **'cth: Netflix, Spotify, Listrik PLN, Kosan'**
  String get subsHintExample;

  /// No description provided for @subsDeleteInstallment.
  ///
  /// In id, this message translates to:
  /// **'Hapus Cicilan Ini'**
  String get subsDeleteInstallment;

  /// No description provided for @subsDeleteSub.
  ///
  /// In id, this message translates to:
  /// **'Hapus Langganan Ini'**
  String get subsDeleteSub;

  /// No description provided for @walletDeletedTitle.
  ///
  /// In id, this message translates to:
  /// **'Rekening Dihapus'**
  String get walletDeletedTitle;

  /// No description provided for @walletSaveBtn.
  ///
  /// In id, this message translates to:
  /// **'Simpan Rekening'**
  String get walletSaveBtn;

  /// No description provided for @pocketDeletedTitle.
  ///
  /// In id, this message translates to:
  /// **'Kantong Dihapus'**
  String get pocketDeletedTitle;

  /// No description provided for @profileMenuNewTitle.
  ///
  /// In id, this message translates to:
  /// **'Profil Baru'**
  String get profileMenuNewTitle;

  /// No description provided for @profileMenuHealthTitle.
  ///
  /// In id, this message translates to:
  /// **'Detail Kesehatan Keuangan'**
  String get profileMenuHealthTitle;

  /// No description provided for @profileMenuHealthSub.
  ///
  /// In id, this message translates to:
  /// **'Audit komprehensif 4 pilar kesehatan keuangan'**
  String get profileMenuHealthSub;

  /// No description provided for @profileMenuShareTitle.
  ///
  /// In id, this message translates to:
  /// **'Bagikan Profil'**
  String get profileMenuShareTitle;

  /// No description provided for @profileMenuShareSub.
  ///
  /// In id, this message translates to:
  /// **'Bagikan kartu profil finansial'**
  String get profileMenuShareSub;

  /// No description provided for @profileCopiedTitle.
  ///
  /// In id, this message translates to:
  /// **'Profil Disalin'**
  String get profileCopiedTitle;

  /// No description provided for @profileCopiedMsg.
  ///
  /// In id, this message translates to:
  /// **'Kartu profil berhasil disalin ke clipboard!'**
  String get profileCopiedMsg;

  /// No description provided for @profileUpdatedTitle.
  ///
  /// In id, this message translates to:
  /// **'Profil Diperbarui'**
  String get profileUpdatedTitle;

  /// No description provided for @profileUpdatedMsg.
  ///
  /// In id, this message translates to:
  /// **'Profil \"{username}\" berhasil diperbarui!'**
  String profileUpdatedMsg(String username);

  /// No description provided for @profileCreatedTitle.
  ///
  /// In id, this message translates to:
  /// **'Profil Dibuat'**
  String get profileCreatedTitle;

  /// No description provided for @profileCreatedMsg.
  ///
  /// In id, this message translates to:
  /// **'Profil \"{username}\" berhasil dibuat!'**
  String profileCreatedMsg(String username);

  /// No description provided for @profileCreateBtn.
  ///
  /// In id, this message translates to:
  /// **'Buat Profil Baru'**
  String get profileCreateBtn;

  /// No description provided for @profileDeleteTitle.
  ///
  /// In id, this message translates to:
  /// **'Hapus Profil?'**
  String get profileDeleteTitle;

  /// No description provided for @profileResetTitle.
  ///
  /// In id, this message translates to:
  /// **'Reset Profil?'**
  String get profileResetTitle;

  /// No description provided for @profileDeleteMsg.
  ///
  /// In id, this message translates to:
  /// **'Profil \"{username}\" akan dihapus. Anda dapat beralih ke profil lain yang masih tersimpan.'**
  String profileDeleteMsg(String username);

  /// No description provided for @profileResetMsg.
  ///
  /// In id, this message translates to:
  /// **'Profil \"{username}\" adalah satu-satunya profil. Profil akan direset ke pengaturan default.'**
  String profileResetMsg(String username);

  /// No description provided for @profileDeletedTitle.
  ///
  /// In id, this message translates to:
  /// **'Profil Dihapus'**
  String get profileDeletedTitle;

  /// No description provided for @profileResetDoneTitle.
  ///
  /// In id, this message translates to:
  /// **'Profil Direset'**
  String get profileResetDoneTitle;

  /// No description provided for @profileDeletedMsg.
  ///
  /// In id, this message translates to:
  /// **'Profil \"{username}\" berhasil dihapus.'**
  String profileDeletedMsg(String username);

  /// No description provided for @profileResetDoneMsg.
  ///
  /// In id, this message translates to:
  /// **'Profil berhasil direset.'**
  String get profileResetDoneMsg;

  /// No description provided for @profileCardRealBalance.
  ///
  /// In id, this message translates to:
  /// **'SALDO RIIL'**
  String get profileCardRealBalance;

  /// No description provided for @profileCardBills.
  ///
  /// In id, this message translates to:
  /// **'TAGIHAN'**
  String get profileCardBills;

  /// No description provided for @profileCardSafe.
  ///
  /// In id, this message translates to:
  /// **'SISA AMAN'**
  String get profileCardSafe;

  /// No description provided for @avatarTitle.
  ///
  /// In id, this message translates to:
  /// **'Foto Profil'**
  String get avatarTitle;

  /// No description provided for @avatarActiveSub.
  ///
  /// In id, this message translates to:
  /// **'Foto kustom aktif • Ketuk untuk ganti'**
  String get avatarActiveSub;

  /// No description provided for @avatarEmptySub.
  ///
  /// In id, this message translates to:
  /// **'Ketuk untuk pilih dari galeri atau kamera'**
  String get avatarEmptySub;

  /// No description provided for @avatarErrorTitle.
  ///
  /// In id, this message translates to:
  /// **'Gagal Mengambil Foto'**
  String get avatarErrorTitle;

  /// No description provided for @avatarPickerTitle.
  ///
  /// In id, this message translates to:
  /// **'Pilih Sumber Foto'**
  String get avatarPickerTitle;

  /// No description provided for @avatarPickerSub.
  ///
  /// In id, this message translates to:
  /// **'Galeri perangkat atau kamera'**
  String get avatarPickerSub;

  /// No description provided for @avatarGalleryTitle.
  ///
  /// In id, this message translates to:
  /// **'Galeri Foto'**
  String get avatarGalleryTitle;

  /// No description provided for @avatarGallerySub.
  ///
  /// In id, this message translates to:
  /// **'Pilih gambar dari galeri perangkat'**
  String get avatarGallerySub;

  /// No description provided for @avatarCameraTitle.
  ///
  /// In id, this message translates to:
  /// **'Kamera'**
  String get avatarCameraTitle;

  /// No description provided for @avatarCameraSub.
  ///
  /// In id, this message translates to:
  /// **'Ambil foto baru langsung dari kamera'**
  String get avatarCameraSub;

  /// No description provided for @avatarRemoveTitle.
  ///
  /// In id, this message translates to:
  /// **'Hapus Foto Profil'**
  String get avatarRemoveTitle;

  /// No description provided for @avatarRemoveSub.
  ///
  /// In id, this message translates to:
  /// **'Gunakan inisial nama sebagai avatar'**
  String get avatarRemoveSub;

  /// No description provided for @settingsMonthlyTargetHeader.
  ///
  /// In id, this message translates to:
  /// **'NOMINAL TARGET BULANAN ({currency})'**
  String settingsMonthlyTargetHeader(String currency);

  /// No description provided for @settingsCyclePresetHeader.
  ///
  /// In id, this message translates to:
  /// **'PRESET TANGGAL SIKLUS'**
  String get settingsCyclePresetHeader;

  /// No description provided for @settingsCycleDayEveryMonth.
  ///
  /// In id, this message translates to:
  /// **'Tanggal {day} setiap bulan'**
  String settingsCycleDayEveryMonth(int day);

  /// No description provided for @settingsCycleCustomHeader.
  ///
  /// In id, this message translates to:
  /// **'TANGGAL KUSTOM (1–31)'**
  String get settingsCycleCustomHeader;

  /// No description provided for @settingsCycleDatePrefix.
  ///
  /// In id, this message translates to:
  /// **'Tanggal '**
  String get settingsCycleDatePrefix;

  /// No description provided for @settingsCycleApplyBtn.
  ///
  /// In id, this message translates to:
  /// **'Terapkan'**
  String get settingsCycleApplyBtn;

  /// No description provided for @settingsCycleDaysRemaining.
  ///
  /// In id, this message translates to:
  /// **'{days} hari tersisa pada siklus berjalan saat ini.'**
  String settingsCycleDaysRemaining(int days);

  /// No description provided for @settingsStsOperationalHeader.
  ///
  /// In id, this message translates to:
  /// **'REKENING DANA OPERASIONAL'**
  String get settingsStsOperationalHeader;

  /// No description provided for @settingsStsAllWallets.
  ///
  /// In id, this message translates to:
  /// **'Semua Rekening ({count})'**
  String settingsStsAllWallets(int count);

  /// No description provided for @onboardingWalletQuestion.
  ///
  /// In id, this message translates to:
  /// **'Di mana uangmu sekarang?'**
  String get onboardingWalletQuestion;

  /// No description provided for @onboardingWalletHelper.
  ///
  /// In id, this message translates to:
  /// **'Tambahkan rekening pertamamu. Rekening lainnya bisa ditambahkan nanti.'**
  String get onboardingWalletHelper;

  /// No description provided for @onboardingWalletHint.
  ///
  /// In id, this message translates to:
  /// **'Misal: BCA, Jago, atau Kas Dompet'**
  String get onboardingWalletHint;

  /// No description provided for @onboardingWalletTypeLabel.
  ///
  /// In id, this message translates to:
  /// **'Jenis rekening'**
  String get onboardingWalletTypeLabel;

  /// No description provided for @onboardingWalletTypeCash.
  ///
  /// In id, this message translates to:
  /// **'Tunai'**
  String get onboardingWalletTypeCash;

  /// No description provided for @onboardingWalletBalanceLabel.
  ///
  /// In id, this message translates to:
  /// **'Saldo saat ini'**
  String get onboardingWalletBalanceLabel;

  /// No description provided for @walletDeletedMsg.
  ///
  /// In id, this message translates to:
  /// **'Rekening \"{name}\" berhasil dihapus.'**
  String walletDeletedMsg(String name);

  /// No description provided for @catTimelineTapHint.
  ///
  /// In id, this message translates to:
  /// **'Ketuk kapsul untuk detail'**
  String get catTimelineTapHint;

  /// No description provided for @catTimelineTxCount.
  ///
  /// In id, this message translates to:
  /// **'{count} transaksi'**
  String catTimelineTxCount(int count);

  /// No description provided for @catTimelineDelete.
  ///
  /// In id, this message translates to:
  /// **'Hapus Kategori'**
  String get catTimelineDelete;

  /// No description provided for @catEditAction.
  ///
  /// In id, this message translates to:
  /// **'Ubah'**
  String get catEditAction;

  /// No description provided for @catDeleteConfirmTitle.
  ///
  /// In id, this message translates to:
  /// **'Hapus Kategori?'**
  String get catDeleteConfirmTitle;

  /// No description provided for @catDeleteConfirmBody.
  ///
  /// In id, this message translates to:
  /// **'Kategori \"{name}\" akan dihapus dari daftar pilihan.'**
  String catDeleteConfirmBody(String name);

  /// No description provided for @onboardingWalletBalanceHelper.
  ///
  /// In id, this message translates to:
  /// **'Opsional. Biarkan 0 jika ingin mulai dari nol.'**
  String get onboardingWalletBalanceHelper;

  /// No description provided for @onbTopBarReady.
  ///
  /// In id, this message translates to:
  /// **'Siap!'**
  String get onbTopBarReady;

  /// No description provided for @onbTopBarStep.
  ///
  /// In id, this message translates to:
  /// **'Langkah {step} dari {total}'**
  String onbTopBarStep(int step, int total);

  /// No description provided for @onbUsernameTakenTitle.
  ///
  /// In id, this message translates to:
  /// **'Username sudah dipakai'**
  String get onbUsernameTakenTitle;

  /// No description provided for @onbUsernameTakenMsg.
  ///
  /// In id, this message translates to:
  /// **'Pilih username lain untuk profil baru ini.'**
  String get onbUsernameTakenMsg;

  /// No description provided for @onbIncomePerDay.
  ///
  /// In id, this message translates to:
  /// **'≈ {amount} per hari'**
  String onbIncomePerDay(String amount);

  /// No description provided for @kofiPromptTitle.
  ///
  /// In id, this message translates to:
  /// **'Suka pakai fiBOnanci?'**
  String get kofiPromptTitle;

  /// No description provided for @kofiPromptBody.
  ///
  /// In id, this message translates to:
  /// **'fiBOnanci 100% gratis, offline, dan tanpa iklan. Kalau aplikasi ini membantu mengatur keuanganmu, traktir kopi untuk developer di Ko-fi yuk.'**
  String get kofiPromptBody;

  /// No description provided for @kofiPromptSupportBtn.
  ///
  /// In id, this message translates to:
  /// **'Dukung di Ko-fi'**
  String get kofiPromptSupportBtn;

  /// No description provided for @kofiPromptLaterBtn.
  ///
  /// In id, this message translates to:
  /// **'Nanti saja'**
  String get kofiPromptLaterBtn;

  /// No description provided for @kofiPromptNeverBtn.
  ///
  /// In id, this message translates to:
  /// **'Jangan tampilkan lagi'**
  String get kofiPromptNeverBtn;

  /// No description provided for @kofiAboutRowTitle.
  ///
  /// In id, this message translates to:
  /// **'Dukung Developer (Ko-fi)'**
  String get kofiAboutRowTitle;

  /// No description provided for @aboutSectionUpdates.
  ///
  /// In id, this message translates to:
  /// **'STATUS & PEMBARUAN APLIKASI'**
  String get aboutSectionUpdates;

  /// No description provided for @aboutSectionSpecs.
  ///
  /// In id, this message translates to:
  /// **'TENTANG & ARSITEKTUR APLIKASI'**
  String get aboutSectionSpecs;

  /// No description provided for @aboutAutoUpdate.
  ///
  /// In id, this message translates to:
  /// **'Pembaruan Otomatis'**
  String get aboutAutoUpdate;

  /// No description provided for @aboutConnectingGithub.
  ///
  /// In id, this message translates to:
  /// **'Menghubungkan ke GitHub Releases...'**
  String get aboutConnectingGithub;

  /// No description provided for @aboutVersionReady.
  ///
  /// In id, this message translates to:
  /// **'Versi v{version} Siap Diunduh!'**
  String aboutVersionReady(String version);

  /// No description provided for @aboutDownloadInstallBtn.
  ///
  /// In id, this message translates to:
  /// **'Unduh & Pasang Pembaruan'**
  String get aboutDownloadInstallBtn;

  /// No description provided for @aboutReleaseNotesTitle.
  ///
  /// In id, this message translates to:
  /// **'Catatan Rilis:'**
  String get aboutReleaseNotesTitle;

  /// No description provided for @aboutUpToDate.
  ///
  /// In id, this message translates to:
  /// **'Aplikasi Sudah Versi Terbaru (v{version})'**
  String aboutUpToDate(String version);

  /// No description provided for @aboutNotChecked.
  ///
  /// In id, this message translates to:
  /// **'Belum diperiksa ke repositori rilis'**
  String get aboutNotChecked;

  /// No description provided for @aboutCheckNowBtn.
  ///
  /// In id, this message translates to:
  /// **'Periksa Pembaruan Sekarang'**
  String get aboutCheckNowBtn;

  /// No description provided for @aboutPrivacyDesc.
  ///
  /// In id, this message translates to:
  /// **'Data keuangan Anda disimpan 100% offline di perangkat tanpa cloud atau tracking. Koneksi internet hanya digunakan secara opsional saat memeriksa pembaruan atau membuka halaman dukungan Ko-fi.'**
  String get aboutPrivacyDesc;

  /// No description provided for @aboutLicenseTitle.
  ///
  /// In id, this message translates to:
  /// **'Lisensi Perangkat Lunak'**
  String get aboutLicenseTitle;

  /// No description provided for @aboutStorageTitle.
  ///
  /// In id, this message translates to:
  /// **'Penyimpanan Database'**
  String get aboutStorageTitle;

  /// No description provided for @aboutParserTitle.
  ///
  /// In id, this message translates to:
  /// **'Parser Notifikasi Bank'**
  String get aboutParserTitle;

  /// No description provided for @aboutGithubTitle.
  ///
  /// In id, this message translates to:
  /// **'Repositori GitHub'**
  String get aboutGithubTitle;

  /// No description provided for @aboutReleasesTitle.
  ///
  /// In id, this message translates to:
  /// **'Catatan Rilis Lengkap'**
  String get aboutReleasesTitle;

  /// No description provided for @aboutOpenBrowser.
  ///
  /// In id, this message translates to:
  /// **'Buka di Aplikasi'**
  String get aboutOpenBrowser;

  /// No description provided for @webViewErrorTitle.
  ///
  /// In id, this message translates to:
  /// **'Halaman tidak dapat dimuat'**
  String get webViewErrorTitle;

  /// No description provided for @webViewErrorBody.
  ///
  /// In id, this message translates to:
  /// **'Pastikan perangkat terhubung ke internet lalu coba lagi.'**
  String get webViewErrorBody;

  /// No description provided for @webViewRetryBtn.
  ///
  /// In id, this message translates to:
  /// **'Coba Lagi'**
  String get webViewRetryBtn;

  /// No description provided for @onbLangTitle.
  ///
  /// In id, this message translates to:
  /// **'Pilih Bahasa'**
  String get onbLangTitle;

  /// No description provided for @onbLangSubtitle.
  ///
  /// In id, this message translates to:
  /// **'Pilih bahasa yang ingin digunakan. Kamu bisa mengubahnya kapan saja di Pengaturan.'**
  String get onbLangSubtitle;

  /// No description provided for @onbLangIdTitle.
  ///
  /// In id, this message translates to:
  /// **'Bahasa Indonesia'**
  String get onbLangIdTitle;

  /// No description provided for @onbLangIdSub.
  ///
  /// In id, this message translates to:
  /// **'Antarmuka bahasa Indonesia'**
  String get onbLangIdSub;

  /// No description provided for @onbLangEnTitle.
  ///
  /// In id, this message translates to:
  /// **'English'**
  String get onbLangEnTitle;

  /// No description provided for @onbLangEnSub.
  ///
  /// In id, this message translates to:
  /// **'Antarmuka bahasa Inggris'**
  String get onbLangEnSub;

  /// No description provided for @onlineRequiredBadge.
  ///
  /// In id, this message translates to:
  /// **'Memeriksa rilis terbaru via GitHub saat dibuka'**
  String get onlineRequiredBadge;

  /// No description provided for @aboutCheckOfflineError.
  ///
  /// In id, this message translates to:
  /// **'Gagal memeriksa pembaruan. Coba lagi nanti.'**
  String get aboutCheckOfflineError;

  /// No description provided for @kofiRequiresInternetHint.
  ///
  /// In id, this message translates to:
  /// **'Membuka halaman Ko-fi membutuhkan koneksi internet'**
  String get kofiRequiresInternetHint;

  /// No description provided for @subModalPaymentSource.
  ///
  /// In id, this message translates to:
  /// **'SUMBER DANA PEMBAYARAN'**
  String get subModalPaymentSource;

  /// No description provided for @subModalAutoDeductTitle.
  ///
  /// In id, this message translates to:
  /// **'Auto-Deduct Saldo'**
  String get subModalAutoDeductTitle;

  /// No description provided for @subModalAutoDeductSubtitle.
  ///
  /// In id, this message translates to:
  /// **'Potong saldo otomatis saat tgl jatuh tempo'**
  String get subModalAutoDeductSubtitle;

  /// No description provided for @subDeletedSnackTitle.
  ///
  /// In id, this message translates to:
  /// **'Tagihan Dihapus'**
  String get subDeletedSnackTitle;

  /// No description provided for @subDeletedSnackMsg.
  ///
  /// In id, this message translates to:
  /// **'Tagihan berhasil dihapus & saldo rekening dikembalikan.'**
  String get subDeletedSnackMsg;

  /// No description provided for @subDeletedSnackTag.
  ///
  /// In id, this message translates to:
  /// **'HAPUS'**
  String get subDeletedSnackTag;

  /// No description provided for @subDeleteThisBtn.
  ///
  /// In id, this message translates to:
  /// **'Hapus Langganan Ini'**
  String get subDeleteThisBtn;

  /// No description provided for @subDueDateHeader.
  ///
  /// In id, this message translates to:
  /// **'TANGGAL JATUH TEMPO'**
  String get subDueDateHeader;

  /// No description provided for @subDueDayEveryMonth.
  ///
  /// In id, this message translates to:
  /// **'Tgl {day} setiap bulan'**
  String subDueDayEveryMonth(int day);

  /// No description provided for @subInstallmentDeadlineHeader.
  ///
  /// In id, this message translates to:
  /// **'TENGGAT WAKTU CICILAN (WAJIB)'**
  String get subInstallmentDeadlineHeader;

  /// No description provided for @subInstallmentFinishDate.
  ///
  /// In id, this message translates to:
  /// **'Selesai {date}'**
  String subInstallmentFinishDate(String date);

  /// No description provided for @subInstallmentCustomBtn.
  ///
  /// In id, this message translates to:
  /// **'Custom'**
  String get subInstallmentCustomBtn;

  /// No description provided for @subTenorDurationLabel.
  ///
  /// In id, this message translates to:
  /// **'Durasi Tenor'**
  String get subTenorDurationLabel;

  /// No description provided for @subTenorMonthsShort.
  ///
  /// In id, this message translates to:
  /// **'Bln'**
  String get subTenorMonthsShort;

  /// No description provided for @subInstallmentCardSubtitle.
  ///
  /// In id, this message translates to:
  /// **'cicilan /bulan (tenor {cycles} bln)'**
  String subInstallmentCardSubtitle(int cycles);

  /// No description provided for @subSpecPaymentProgress.
  ///
  /// In id, this message translates to:
  /// **'Progress Pembayaran'**
  String get subSpecPaymentProgress;

  /// No description provided for @profileShareTitle.
  ///
  /// In id, this message translates to:
  /// **'Bagikan Profil'**
  String get profileShareTitle;

  /// No description provided for @profileShareSubtitle.
  ///
  /// In id, this message translates to:
  /// **'Kartu identitas finansial siap bagikan'**
  String get profileShareSubtitle;

  /// No description provided for @profileShareCardBtn.
  ///
  /// In id, this message translates to:
  /// **'Bagikan Kartu'**
  String get profileShareCardBtn;

  /// No description provided for @profileSharePrivateToggle.
  ///
  /// In id, this message translates to:
  /// **'Privat'**
  String get profileSharePrivateToggle;

  /// No description provided for @profileShareNominalToggle.
  ///
  /// In id, this message translates to:
  /// **'Nominal'**
  String get profileShareNominalToggle;

  /// No description provided for @profileShareImgErrorTitle.
  ///
  /// In id, this message translates to:
  /// **'Gagal Memuat Gambar'**
  String get profileShareImgErrorTitle;

  /// No description provided for @profileShareImgErrorMsg.
  ///
  /// In id, this message translates to:
  /// **'Kartu belum siap dibagikan.'**
  String get profileShareImgErrorMsg;

  /// No description provided for @profileShareExportErrorTitle.
  ///
  /// In id, this message translates to:
  /// **'Gagal Membagikan'**
  String get profileShareExportErrorTitle;

  /// No description provided for @profileShareExportErrorMsg.
  ///
  /// In id, this message translates to:
  /// **'Terjadi kesalahan saat ekspor gambar.'**
  String get profileShareExportErrorMsg;

  /// No description provided for @profileShareHealthLabel.
  ///
  /// In id, this message translates to:
  /// **'SKOR KESEHATAN'**
  String get profileShareHealthLabel;

  /// No description provided for @profileShareStreakDays.
  ///
  /// In id, this message translates to:
  /// **'{days} HARI'**
  String profileShareStreakDays(int days);

  /// No description provided for @profileShareSavingCol.
  ///
  /// In id, this message translates to:
  /// **'SAVING'**
  String get profileShareSavingCol;

  /// No description provided for @profileShareCommitmentCol.
  ///
  /// In id, this message translates to:
  /// **'KOMITMEN'**
  String get profileShareCommitmentCol;

  /// No description provided for @profileShareRunwayCol.
  ///
  /// In id, this message translates to:
  /// **'RUNWAY'**
  String get profileShareRunwayCol;

  /// No description provided for @profileShareBalanceCol.
  ///
  /// In id, this message translates to:
  /// **'SALDO'**
  String get profileShareBalanceCol;

  /// No description provided for @profileShareSafeCol.
  ///
  /// In id, this message translates to:
  /// **'SAFE/BLN'**
  String get profileShareSafeCol;

  /// No description provided for @catFlowAddTitle.
  ///
  /// In id, this message translates to:
  /// **'Tambah Kategori'**
  String get catFlowAddTitle;

  /// No description provided for @catFlowEditTitle.
  ///
  /// In id, this message translates to:
  /// **'Edit Kategori'**
  String get catFlowEditTitle;

  /// No description provided for @catFlowStepName.
  ///
  /// In id, this message translates to:
  /// **'Nama'**
  String get catFlowStepName;

  /// No description provided for @catFlowStepIcon.
  ///
  /// In id, this message translates to:
  /// **'Ikon'**
  String get catFlowStepIcon;

  /// No description provided for @catFlowStepColor.
  ///
  /// In id, this message translates to:
  /// **'Warna'**
  String get catFlowStepColor;

  /// No description provided for @catFlowStepType.
  ///
  /// In id, this message translates to:
  /// **'Tipe'**
  String get catFlowStepType;

  /// No description provided for @catFlowNamePrompt.
  ///
  /// In id, this message translates to:
  /// **'Beri nama kategori baru'**
  String get catFlowNamePrompt;

  /// No description provided for @catFlowIconPrompt.
  ///
  /// In id, this message translates to:
  /// **'Pilih ikon yang paling cocok'**
  String get catFlowIconPrompt;

  /// No description provided for @catFlowColorPrompt.
  ///
  /// In id, this message translates to:
  /// **'Pilih warna aksen kapsul'**
  String get catFlowColorPrompt;

  /// No description provided for @catFlowTypePrompt.
  ///
  /// In id, this message translates to:
  /// **'Kategori ini untuk arus apa?'**
  String get catFlowTypePrompt;

  /// No description provided for @catFlowIconSearch.
  ///
  /// In id, this message translates to:
  /// **'Cari ikon...'**
  String get catFlowIconSearch;

  /// No description provided for @catFlowNextBtn.
  ///
  /// In id, this message translates to:
  /// **'Lanjut'**
  String get catFlowNextBtn;

  /// No description provided for @catFlowSaveBtn.
  ///
  /// In id, this message translates to:
  /// **'Simpan Kategori'**
  String get catFlowSaveBtn;

  /// No description provided for @catFlowUpdateBtn.
  ///
  /// In id, this message translates to:
  /// **'Simpan Perubahan'**
  String get catFlowUpdateBtn;

  /// No description provided for @catBranchFrequent.
  ///
  /// In id, this message translates to:
  /// **'Sering'**
  String get catBranchFrequent;

  /// No description provided for @catBranchOccasional.
  ///
  /// In id, this message translates to:
  /// **'Sesekali'**
  String get catBranchOccasional;

  /// No description provided for @catBranchUnused.
  ///
  /// In id, this message translates to:
  /// **'Belum'**
  String get catBranchUnused;

  /// No description provided for @catBranchUnusedFull.
  ///
  /// In id, this message translates to:
  /// **'Belum dipakai'**
  String get catBranchUnusedFull;

  /// No description provided for @catBranchLegendThick.
  ///
  /// In id, this message translates to:
  /// **'Tebal = porsi besar'**
  String get catBranchLegendThick;

  /// No description provided for @catBranchLegendDot.
  ///
  /// In id, this message translates to:
  /// **'Putus = belum dipakai'**
  String get catBranchLegendDot;

  /// No description provided for @catBranchTxMeta.
  ///
  /// In id, this message translates to:
  /// **'{count} transaksi'**
  String catBranchTxMeta(int count);

  /// No description provided for @catBranchNewMeta.
  ///
  /// In id, this message translates to:
  /// **'0 tx · baru'**
  String get catBranchNewMeta;

  /// No description provided for @catBranchEditMeta.
  ///
  /// In id, this message translates to:
  /// **'{count} tx · {pct}%'**
  String catBranchEditMeta(int count, int pct);

  /// No description provided for @catBranchNewHint.
  ///
  /// In id, this message translates to:
  /// **'Otomatis menebal & pindah ke Sering saat dipakai'**
  String get catBranchNewHint;

  /// No description provided for @catBranchEditHintFrequent.
  ///
  /// In id, this message translates to:
  /// **'Jalur tebal & solid karena aktif ≥5×'**
  String get catBranchEditHintFrequent;

  /// No description provided for @catBranchEditHintOccasional.
  ///
  /// In id, this message translates to:
  /// **'Jalur sedang karena aktif 1–4×'**
  String get catBranchEditHintOccasional;

  /// No description provided for @catBranchEditHintUnused.
  ///
  /// In id, this message translates to:
  /// **'Garis putus-putus karena belum ada transaksi'**
  String get catBranchEditHintUnused;

  /// No description provided for @catFlowAddSub.
  ///
  /// In id, this message translates to:
  /// **'Garis menunjukkan tujuan cabang'**
  String get catFlowAddSub;

  /// No description provided for @catFlowEditSub.
  ///
  /// In id, this message translates to:
  /// **'Jalur & ketebalan sesuai porsi asli'**
  String get catFlowEditSub;

  /// No description provided for @catFlowColorLabel.
  ///
  /// In id, this message translates to:
  /// **'Warna'**
  String get catFlowColorLabel;

  /// No description provided for @catFlowIconLabel.
  ///
  /// In id, this message translates to:
  /// **'Ikon'**
  String get catFlowIconLabel;

  /// No description provided for @catFlowHexOpen.
  ///
  /// In id, this message translates to:
  /// **'# HEX'**
  String get catFlowHexOpen;

  /// No description provided for @catFlowHexClose.
  ///
  /// In id, this message translates to:
  /// **'Tutup HEX'**
  String get catFlowHexClose;

  /// No description provided for @catFlowSearchOpen.
  ///
  /// In id, this message translates to:
  /// **'Cari ikon ›'**
  String get catFlowSearchOpen;

  /// No description provided for @catFlowSearchClose.
  ///
  /// In id, this message translates to:
  /// **'Tutup cari'**
  String get catFlowSearchClose;

  /// No description provided for @catFlowRootExpense.
  ///
  /// In id, this message translates to:
  /// **'Keluar'**
  String get catFlowRootExpense;

  /// No description provided for @catFlowRootIncome.
  ///
  /// In id, this message translates to:
  /// **'Masuk'**
  String get catFlowRootIncome;

  /// No description provided for @catFlowSlideDelete.
  ///
  /// In id, this message translates to:
  /// **'Geser untuk hapus kategori'**
  String get catFlowSlideDelete;

  /// No description provided for @catUndoBtn.
  ///
  /// In id, this message translates to:
  /// **'Batal'**
  String get catUndoBtn;

  /// No description provided for @catDeletedUndoNoTx.
  ///
  /// In id, this message translates to:
  /// **'Kategori \"{name}\" dihapus'**
  String catDeletedUndoNoTx(String name);

  /// No description provided for @catDeletedUndoWithTx.
  ///
  /// In id, this message translates to:
  /// **'\"{name}\" dihapus · {count} tx tetap tersimpan'**
  String catDeletedUndoWithTx(String name, int count);

  /// No description provided for @pocketBalanceLabel.
  ///
  /// In id, this message translates to:
  /// **'Saldo: {amount}'**
  String pocketBalanceLabel(String amount);

  /// No description provided for @pocketAmountLabel.
  ///
  /// In id, this message translates to:
  /// **'Nominal'**
  String get pocketAmountLabel;

  /// No description provided for @pocketConfirmBtn.
  ///
  /// In id, this message translates to:
  /// **'Konfirmasi'**
  String get pocketConfirmBtn;

  /// No description provided for @pocketErrAmountZero.
  ///
  /// In id, this message translates to:
  /// **'Masukkan nominal lebih dari {zero}'**
  String pocketErrAmountZero(String zero);

  /// No description provided for @pocketErrSelectWallet.
  ///
  /// In id, this message translates to:
  /// **'Pilih rekening terlebih dahulu'**
  String get pocketErrSelectWallet;

  /// No description provided for @pocketErrInvalidWallet.
  ///
  /// In id, this message translates to:
  /// **'Rekening tidak valid'**
  String get pocketErrInvalidWallet;

  /// No description provided for @pocketErrWalletInsufficient.
  ///
  /// In id, this message translates to:
  /// **'Saldo {wallet} tidak cukup ({balance})'**
  String pocketErrWalletInsufficient(String wallet, String balance);

  /// No description provided for @pocketErrPocketInsufficient.
  ///
  /// In id, this message translates to:
  /// **'Saldo kantong tidak cukup ({balance})'**
  String pocketErrPocketInsufficient(String balance);

  /// No description provided for @settingsRouteVoiceAiTitle.
  ///
  /// In id, this message translates to:
  /// **'Tanya AI'**
  String get settingsRouteVoiceAiTitle;

  /// No description provided for @settingsRouteVoiceAiSub.
  ///
  /// In id, this message translates to:
  /// **'Atur penyedia API AI (Gemini, Grok, OpenAI, dll.)'**
  String get settingsRouteVoiceAiSub;

  /// No description provided for @settingsVoiceAiActiveLocal.
  ///
  /// In id, this message translates to:
  /// **'Aktif (Local)'**
  String get settingsVoiceAiActiveLocal;

  /// No description provided for @settingsVoiceAiActiveGemini.
  ///
  /// In id, this message translates to:
  /// **'Aktif (Gemini)'**
  String get settingsVoiceAiActiveGemini;

  /// No description provided for @settingsVoiceAiOffline.
  ///
  /// In id, this message translates to:
  /// **'Offline'**
  String get settingsVoiceAiOffline;

  /// No description provided for @settingsVoiceAiEnable.
  ///
  /// In id, this message translates to:
  /// **'Aktifkan Tanya AI'**
  String get settingsVoiceAiEnable;

  /// No description provided for @settingsVoiceAiModeLocal.
  ///
  /// In id, this message translates to:
  /// **'Local LLM (Offline)'**
  String get settingsVoiceAiModeLocal;

  /// No description provided for @settingsVoiceAiModeApi.
  ///
  /// In id, this message translates to:
  /// **'API Key (Gemini)'**
  String get settingsVoiceAiModeApi;

  /// No description provided for @settingsVoiceAiApiKeyLabel.
  ///
  /// In id, this message translates to:
  /// **'Gemini API Key'**
  String get settingsVoiceAiApiKeyLabel;

  /// No description provided for @settingsVoiceAiSaveBtn.
  ///
  /// In id, this message translates to:
  /// **'Simpan Konfigurasi'**
  String get settingsVoiceAiSaveBtn;

  /// No description provided for @settingsVoiceAiSaving.
  ///
  /// In id, this message translates to:
  /// **'Menyimpan...'**
  String get settingsVoiceAiSaving;

  /// No description provided for @settingsVoiceAiErrKeyTitle.
  ///
  /// In id, this message translates to:
  /// **'API Key Kosong'**
  String get settingsVoiceAiErrKeyTitle;

  /// No description provided for @settingsVoiceAiErrKeyMsg.
  ///
  /// In id, this message translates to:
  /// **'Masukkan Gemini API Key terlebih dahulu.'**
  String get settingsVoiceAiErrKeyMsg;

  /// No description provided for @settingsVoiceAiErrModelTitle.
  ///
  /// In id, this message translates to:
  /// **'Model Belum Ada'**
  String get settingsVoiceAiErrModelTitle;

  /// No description provided for @settingsVoiceAiErrModelMsg.
  ///
  /// In id, this message translates to:
  /// **'Unduh atau pilih file model Local LLM terlebih dahulu.'**
  String get settingsVoiceAiErrModelMsg;

  /// No description provided for @settingsVoiceAiSavedActive.
  ///
  /// In id, this message translates to:
  /// **'Tanya AI Aktif'**
  String get settingsVoiceAiSavedActive;

  /// No description provided for @settingsVoiceAiSavedOff.
  ///
  /// In id, this message translates to:
  /// **'Tanya AI Nonaktif'**
  String get settingsVoiceAiSavedOff;

  /// No description provided for @settingsVoiceAiSavedLocalMsg.
  ///
  /// In id, this message translates to:
  /// **'Menggunakan Local LLM offline.'**
  String get settingsVoiceAiSavedLocalMsg;

  /// No description provided for @settingsVoiceAiSavedApiMsg.
  ///
  /// In id, this message translates to:
  /// **'Menggunakan Gemini Flash API.'**
  String get settingsVoiceAiSavedApiMsg;

  /// No description provided for @settingsVoiceAiSavedOffMsg.
  ///
  /// In id, this message translates to:
  /// **'Fitur Tanya AI dinonaktifkan.'**
  String get settingsVoiceAiSavedOffMsg;

  /// No description provided for @settingsVoiceAiHint.
  ///
  /// In id, this message translates to:
  /// **'Digunakan untuk Tanya AI di Laporan Keuangan (dan bantuan opsional format notifikasi tak dikenal jika diaktifkan di Pengaturan Notifikasi). API key disimpan terenkripsi di perangkat. Input suara & OCR tetap berjalan offline (Tier 1).'**
  String get settingsVoiceAiHint;

  /// No description provided for @settingsVoiceAiNoModel.
  ///
  /// In id, this message translates to:
  /// **'Belum ada model terpasang'**
  String get settingsVoiceAiNoModel;

  /// No description provided for @settingsVoiceAiModelReadySub.
  ///
  /// In id, this message translates to:
  /// **'Terpasang ({sizeMb} MB) • 100% Offline'**
  String settingsVoiceAiModelReadySub(String sizeMb);

  /// No description provided for @settingsVoiceAiModelEmptySub.
  ///
  /// In id, this message translates to:
  /// **'Pilih preset untuk unduh atau impor file .task/.bin'**
  String get settingsVoiceAiModelEmptySub;

  /// No description provided for @settingsVoiceAiPresetHeader.
  ///
  /// In id, this message translates to:
  /// **'Pilih Model Ringan (MediaPipe .task)'**
  String get settingsVoiceAiPresetHeader;

  /// No description provided for @settingsVoiceAiUrlLabel.
  ///
  /// In id, this message translates to:
  /// **'URL Download Model (.task / .bin)'**
  String get settingsVoiceAiUrlLabel;

  /// No description provided for @settingsVoiceAiConnecting.
  ///
  /// In id, this message translates to:
  /// **'Menghubungkan...'**
  String get settingsVoiceAiConnecting;

  /// No description provided for @settingsVoiceAiDownloadBtn.
  ///
  /// In id, this message translates to:
  /// **'Unduh Model'**
  String get settingsVoiceAiDownloadBtn;

  /// No description provided for @settingsVoiceAiPickFileBtn.
  ///
  /// In id, this message translates to:
  /// **'Pilih File'**
  String get settingsVoiceAiPickFileBtn;

  /// No description provided for @settingsVoiceAiCancelBtn.
  ///
  /// In id, this message translates to:
  /// **'Batal'**
  String get settingsVoiceAiCancelBtn;

  /// No description provided for @settingsVoiceAiDownloadDoneTitle.
  ///
  /// In id, this message translates to:
  /// **'Model Siap'**
  String get settingsVoiceAiDownloadDoneTitle;

  /// No description provided for @settingsVoiceAiDownloadDoneMsg.
  ///
  /// In id, this message translates to:
  /// **'{name} berhasil diunduh.'**
  String settingsVoiceAiDownloadDoneMsg(String name);

  /// No description provided for @settingsVoiceAiDownloadErrTitle.
  ///
  /// In id, this message translates to:
  /// **'Gagal Mengunduh'**
  String get settingsVoiceAiDownloadErrTitle;

  /// No description provided for @settingsVoiceAiDownloadErrMsg.
  ///
  /// In id, this message translates to:
  /// **'Periksa koneksi atau URL model (.task / .bin), atau impor file langsung dari HP.'**
  String get settingsVoiceAiDownloadErrMsg;

  /// No description provided for @settingsVoiceAiImportedTitle.
  ///
  /// In id, this message translates to:
  /// **'Model Diimpor'**
  String get settingsVoiceAiImportedTitle;

  /// No description provided for @pocketWishAddPhoto.
  ///
  /// In id, this message translates to:
  /// **'Tambah Foto Impian (Opsional)'**
  String get pocketWishAddPhoto;

  /// No description provided for @pocketWishChangePhoto.
  ///
  /// In id, this message translates to:
  /// **'Ganti'**
  String get pocketWishChangePhoto;

  /// No description provided for @pocketWishRemovePhoto.
  ///
  /// In id, this message translates to:
  /// **'Hapus'**
  String get pocketWishRemovePhoto;

  /// No description provided for @pocketAutoSweepTitle.
  ///
  /// In id, this message translates to:
  /// **'Otomatis Masukkan Sisa Kuota Harian (Bagi Rata)'**
  String get pocketAutoSweepTitle;

  /// No description provided for @pocketAutoSweepSub.
  ///
  /// In id, this message translates to:
  /// **'Sisa kuota Safe-to-Spend kemarin dialokasikan otomatis'**
  String get pocketAutoSweepSub;

  /// No description provided for @pocketReminderTitle.
  ///
  /// In id, this message translates to:
  /// **'Pengingat Progres Tabungan'**
  String get pocketReminderTitle;

  /// No description provided for @pocketReminderSub.
  ///
  /// In id, this message translates to:
  /// **'Kirim notifikasi saat celengan terisi otomatis'**
  String get pocketReminderSub;

  /// No description provided for @pocketAutoSweepBadge.
  ///
  /// In id, this message translates to:
  /// **'Auto'**
  String get pocketAutoSweepBadge;

  /// No description provided for @pocketAutoSweepActiveBadge.
  ///
  /// In id, this message translates to:
  /// **'Auto-Sweep Aktif'**
  String get pocketAutoSweepActiveBadge;

  /// No description provided for @pocketGoalReachedMsg.
  ///
  /// In id, this message translates to:
  /// **'Target Tercapai! Impian \"{name}\" sudah 100% terkumpul.'**
  String pocketGoalReachedMsg(String name);

  /// No description provided for @pocketEditBtn.
  ///
  /// In id, this message translates to:
  /// **'Edit Celengan & Auto-Sweep'**
  String get pocketEditBtn;

  /// No description provided for @pocketSaveChangesBtn.
  ///
  /// In id, this message translates to:
  /// **'Simpan Perubahan'**
  String get pocketSaveChangesBtn;

  /// No description provided for @pocketSweepNotifTitle.
  ///
  /// In id, this message translates to:
  /// **'Celengan Impian Terisi Otomatis'**
  String get pocketSweepNotifTitle;

  /// No description provided for @pocketSweepNotifBody.
  ///
  /// In id, this message translates to:
  /// **'Sisa kuota harian dialokasikan ke: {summary}.'**
  String pocketSweepNotifBody(String summary);

  /// No description provided for @aboutReportBugTitle.
  ///
  /// In id, this message translates to:
  /// **'Laporkan Bug / Kontak'**
  String get aboutReportBugTitle;

  /// No description provided for @aboutReportBugCopied.
  ///
  /// In id, this message translates to:
  /// **'Email disalin: {email}'**
  String aboutReportBugCopied(String email);

  /// No description provided for @bugReportModalTitle.
  ///
  /// In id, this message translates to:
  /// **'Laporkan Bug'**
  String get bugReportModalTitle;

  /// No description provided for @bugReportSubjectLabel.
  ///
  /// In id, this message translates to:
  /// **'Judul / Ringkasan'**
  String get bugReportSubjectLabel;

  /// No description provided for @bugReportSubjectHint.
  ///
  /// In id, this message translates to:
  /// **'Contoh: Saldo tidak sinkron'**
  String get bugReportSubjectHint;

  /// No description provided for @bugReportDescLabel.
  ///
  /// In id, this message translates to:
  /// **'Detail Masalah'**
  String get bugReportDescLabel;

  /// No description provided for @bugReportDescHint.
  ///
  /// In id, this message translates to:
  /// **'Jelaskan bug atau langkah kejadiannya...'**
  String get bugReportDescHint;

  /// No description provided for @bugReportDescRequired.
  ///
  /// In id, this message translates to:
  /// **'Tuliskan detail masalah terlebih dahulu'**
  String get bugReportDescRequired;

  /// No description provided for @bugReportDeviceInfoNote.
  ///
  /// In id, this message translates to:
  /// **'Versi aplikasi & info perangkat akan disertakan otomatis.'**
  String get bugReportDeviceInfoNote;

  /// No description provided for @bugReportSendBtn.
  ///
  /// In id, this message translates to:
  /// **'Kirim via Email'**
  String get bugReportSendBtn;

  /// No description provided for @settingsBillReminderLabel.
  ///
  /// In id, this message translates to:
  /// **'Pengingat Tagihan'**
  String get settingsBillReminderLabel;

  /// No description provided for @settingsBillReminderDayH.
  ///
  /// In id, this message translates to:
  /// **'Hari H'**
  String get settingsBillReminderDayH;

  /// No description provided for @settingsBillReminderDaysBefore.
  ///
  /// In id, this message translates to:
  /// **'H-{days}'**
  String settingsBillReminderDaysBefore(int days);

  /// No description provided for @notifBillDaysBeforeBody.
  ///
  /// In id, this message translates to:
  /// **'Siapkan {amount} untuk jatuh tempo {days} hari lagi.'**
  String notifBillDaysBeforeBody(String amount, int days);

  /// No description provided for @reportAskAiBtn.
  ///
  /// In id, this message translates to:
  /// **'Tanya AI'**
  String get reportAskAiBtn;

  /// No description provided for @reportAiTitle.
  ///
  /// In id, this message translates to:
  /// **'Konsultasi AI'**
  String get reportAiTitle;

  /// No description provided for @reportAiSubLocal.
  ///
  /// In id, this message translates to:
  /// **'Analisis via API AI Cloud'**
  String get reportAiSubLocal;

  /// No description provided for @reportAiSubGemini.
  ///
  /// In id, this message translates to:
  /// **'Analisis via Gemini Flash'**
  String get reportAiSubGemini;

  /// No description provided for @reportAiInputHint.
  ///
  /// In id, this message translates to:
  /// **'Tanya kondisi keuangan atau rencana beli...'**
  String get reportAiInputHint;

  /// No description provided for @reportAiQuickEval.
  ///
  /// In id, this message translates to:
  /// **'Evaluasi bulan ini'**
  String get reportAiQuickEval;

  /// No description provided for @reportAiQuickLeak.
  ///
  /// In id, this message translates to:
  /// **'Cek kebocoran'**
  String get reportAiQuickLeak;

  /// No description provided for @reportAiQuickBills.
  ///
  /// In id, this message translates to:
  /// **'Audit tagihan'**
  String get reportAiQuickBills;

  /// No description provided for @reportAiEmptyPrompt.
  ///
  /// In id, this message translates to:
  /// **'Pilih pertanyaan cepat di atas atau ketik pertanyaanmu.'**
  String get reportAiEmptyPrompt;

  /// No description provided for @reportAiErr.
  ///
  /// In id, this message translates to:
  /// **'Gagal memproses jawaban AI. Coba lagi.'**
  String get reportAiErr;

  /// No description provided for @reportAiAnalysisVia.
  ///
  /// In id, this message translates to:
  /// **'Analisis via {provider}'**
  String reportAiAnalysisVia(String provider);

  /// No description provided for @reportAiNewChat.
  ///
  /// In id, this message translates to:
  /// **'Obrolan baru'**
  String get reportAiNewChat;

  /// No description provided for @dashboardCashflowToday.
  ///
  /// In id, this message translates to:
  /// **'Hari ini'**
  String get dashboardCashflowToday;

  /// No description provided for @voiceListening.
  ///
  /// In id, this message translates to:
  /// **'Mendengarkan...'**
  String get voiceListening;

  /// No description provided for @voiceInputTitle.
  ///
  /// In id, this message translates to:
  /// **'Input Suara'**
  String get voiceInputTitle;

  /// No description provided for @voiceNoDefault.
  ///
  /// In id, this message translates to:
  /// **'Tanpa default'**
  String get voiceNoDefault;

  /// No description provided for @voiceAmountPlaceholder.
  ///
  /// In id, this message translates to:
  /// **'Nominal?'**
  String get voiceAmountPlaceholder;

  /// No description provided for @voicePickOrigin.
  ///
  /// In id, this message translates to:
  /// **'Pilih asal ▾'**
  String get voicePickOrigin;

  /// No description provided for @voicePickDest.
  ///
  /// In id, this message translates to:
  /// **'Pilih tujuan ▾'**
  String get voicePickDest;

  /// No description provided for @voicePickCategory.
  ///
  /// In id, this message translates to:
  /// **'Pilih kategori ▾'**
  String get voicePickCategory;

  /// No description provided for @voicePickWallet.
  ///
  /// In id, this message translates to:
  /// **'Pilih rekening ▾'**
  String get voicePickWallet;

  /// No description provided for @voiceWalletDefaultTag.
  ///
  /// In id, this message translates to:
  /// **'{wallet} · default'**
  String voiceWalletDefaultTag(String wallet);

  /// No description provided for @voiceSaveBtn.
  ///
  /// In id, this message translates to:
  /// **'Simpan'**
  String get voiceSaveBtn;

  /// No description provided for @voiceRecordedTitle.
  ///
  /// In id, this message translates to:
  /// **'Tercatat!'**
  String get voiceRecordedTitle;

  /// No description provided for @catPickIconHeader.
  ///
  /// In id, this message translates to:
  /// **'PILIH IKON'**
  String get catPickIconHeader;

  /// No description provided for @catIconUtensils.
  ///
  /// In id, this message translates to:
  /// **'Makanan'**
  String get catIconUtensils;

  /// No description provided for @catIconCoffee.
  ///
  /// In id, this message translates to:
  /// **'Kopi & Kafe'**
  String get catIconCoffee;

  /// No description provided for @catIconShoppingBag.
  ///
  /// In id, this message translates to:
  /// **'Belanja'**
  String get catIconShoppingBag;

  /// No description provided for @catIconStorefront.
  ///
  /// In id, this message translates to:
  /// **'Toko & Pasar'**
  String get catIconStorefront;

  /// No description provided for @catIconCar.
  ///
  /// In id, this message translates to:
  /// **'Transportasi'**
  String get catIconCar;

  /// No description provided for @catIconGas.
  ///
  /// In id, this message translates to:
  /// **'Bahan Bakar'**
  String get catIconGas;

  /// No description provided for @catIconReceipt.
  ///
  /// In id, this message translates to:
  /// **'Tagihan'**
  String get catIconReceipt;

  /// No description provided for @catIconBolt.
  ///
  /// In id, this message translates to:
  /// **'Listrik'**
  String get catIconBolt;

  /// No description provided for @catIconWifi.
  ///
  /// In id, this message translates to:
  /// **'Internet & Pulsa'**
  String get catIconWifi;

  /// No description provided for @catIconFilm.
  ///
  /// In id, this message translates to:
  /// **'Hiburan'**
  String get catIconFilm;

  /// No description provided for @catIconMusic.
  ///
  /// In id, this message translates to:
  /// **'Musik'**
  String get catIconMusic;

  /// No description provided for @catIconHealth.
  ///
  /// In id, this message translates to:
  /// **'Kesehatan'**
  String get catIconHealth;

  /// No description provided for @catIconFitness.
  ///
  /// In id, this message translates to:
  /// **'Olahraga'**
  String get catIconFitness;

  /// No description provided for @catIconSpa.
  ///
  /// In id, this message translates to:
  /// **'Perawatan'**
  String get catIconSpa;

  /// No description provided for @catIconEducation.
  ///
  /// In id, this message translates to:
  /// **'Pendidikan'**
  String get catIconEducation;

  /// No description provided for @catIconFamily.
  ///
  /// In id, this message translates to:
  /// **'Keluarga'**
  String get catIconFamily;

  /// No description provided for @catIconHome.
  ///
  /// In id, this message translates to:
  /// **'Rumah & Kost'**
  String get catIconHome;

  /// No description provided for @catIconCreditCard.
  ///
  /// In id, this message translates to:
  /// **'Cicilan'**
  String get catIconCreditCard;

  /// No description provided for @catIconFlight.
  ///
  /// In id, this message translates to:
  /// **'Travel'**
  String get catIconFlight;

  /// No description provided for @catIconPets.
  ///
  /// In id, this message translates to:
  /// **'Hewan'**
  String get catIconPets;

  /// No description provided for @catIconDonation.
  ///
  /// In id, this message translates to:
  /// **'Donasi'**
  String get catIconDonation;

  /// No description provided for @catIconWork.
  ///
  /// In id, this message translates to:
  /// **'Pekerjaan'**
  String get catIconWork;

  /// No description provided for @catIconBanknote.
  ///
  /// In id, this message translates to:
  /// **'Gaji & Kas'**
  String get catIconBanknote;

  /// No description provided for @catIconBank.
  ///
  /// In id, this message translates to:
  /// **'Bank & Lainnya'**
  String get catIconBank;

  /// No description provided for @catIconGift.
  ///
  /// In id, this message translates to:
  /// **'Hadiah'**
  String get catIconGift;

  /// No description provided for @catIconBonus.
  ///
  /// In id, this message translates to:
  /// **'Bonus'**
  String get catIconBonus;

  /// No description provided for @catIconInvestment.
  ///
  /// In id, this message translates to:
  /// **'Investasi'**
  String get catIconInvestment;

  /// No description provided for @catIconOther.
  ///
  /// In id, this message translates to:
  /// **'Lainnya'**
  String get catIconOther;

  /// No description provided for @settingsVoiceAiErrKeyEmpty.
  ///
  /// In id, this message translates to:
  /// **'Masukkan API key terlebih dahulu.'**
  String get settingsVoiceAiErrKeyEmpty;

  /// No description provided for @settingsVoiceAiErrModelInvalid.
  ///
  /// In id, this message translates to:
  /// **'Masukkan ID model yang valid.'**
  String get settingsVoiceAiErrModelInvalid;

  /// No description provided for @settingsVoiceAiErrEndpointInvalid.
  ///
  /// In id, this message translates to:
  /// **'Masukkan URL endpoint HTTPS publik yang valid.'**
  String get settingsVoiceAiErrEndpointInvalid;

  /// No description provided for @settingsVoiceAiSaveErrTitle.
  ///
  /// In id, this message translates to:
  /// **'Gagal menyimpan pengaturan'**
  String get settingsVoiceAiSaveErrTitle;

  /// No description provided for @settingsVoiceAiSaveErrMsg.
  ///
  /// In id, this message translates to:
  /// **'Periksa penyimpanan terenkripsi, ID model, atau URL HTTPS.'**
  String get settingsVoiceAiSaveErrMsg;

  /// No description provided for @settingsVoiceAiSavingAuto.
  ///
  /// In id, this message translates to:
  /// **'Menyimpan otomatis...'**
  String get settingsVoiceAiSavingAuto;

  /// No description provided for @settingsVoiceAiStatusActive.
  ///
  /// In id, this message translates to:
  /// **'Aktif • {provider} • Tersimpan otomatis'**
  String settingsVoiceAiStatusActive(String provider);

  /// No description provided for @settingsVoiceAiStatusInactive.
  ///
  /// In id, this message translates to:
  /// **'Nonaktif • Tersimpan otomatis'**
  String get settingsVoiceAiStatusInactive;

  /// No description provided for @settingsVoiceAiProviderLabel.
  ///
  /// In id, this message translates to:
  /// **'Penyedia AI'**
  String get settingsVoiceAiProviderLabel;

  /// No description provided for @settingsVoiceAiProviderHint.
  ///
  /// In id, this message translates to:
  /// **'Pilih penyedia'**
  String get settingsVoiceAiProviderHint;

  /// No description provided for @settingsVoiceAiProviderApiKeyLabel.
  ///
  /// In id, this message translates to:
  /// **'{provider} API Key'**
  String settingsVoiceAiProviderApiKeyLabel(String provider);

  /// No description provided for @settingsVoiceAiEndpointLabel.
  ///
  /// In id, this message translates to:
  /// **'URL Endpoint HTTPS'**
  String get settingsVoiceAiEndpointLabel;

  /// No description provided for @settingsVoiceAiEndpointBad.
  ///
  /// In id, this message translates to:
  /// **'Harus berupa URL HTTPS publik yang valid.'**
  String get settingsVoiceAiEndpointBad;

  /// No description provided for @settingsVoiceAiModelLabel.
  ///
  /// In id, this message translates to:
  /// **'ID Model'**
  String get settingsVoiceAiModelLabel;

  /// No description provided for @settingsVoiceAiModelBad.
  ///
  /// In id, this message translates to:
  /// **'Format ID model tidak valid.'**
  String get settingsVoiceAiModelBad;

  /// No description provided for @splitSectionTitle.
  ///
  /// In id, this message translates to:
  /// **'Split Bill / Talangan'**
  String get splitSectionTitle;

  /// No description provided for @splitModeEqual.
  ///
  /// In id, this message translates to:
  /// **'Bagi Rata'**
  String get splitModeEqual;

  /// No description provided for @splitModeCustom.
  ///
  /// In id, this message translates to:
  /// **'Kustom'**
  String get splitModeCustom;

  /// No description provided for @splitIncludeSelf.
  ///
  /// In id, this message translates to:
  /// **'Termasuk porsi saya'**
  String get splitIncludeSelf;

  /// No description provided for @splitFriendHint.
  ///
  /// In id, this message translates to:
  /// **'Nama teman (mis. Budi)'**
  String get splitFriendHint;

  /// No description provided for @splitFillRest.
  ///
  /// In id, this message translates to:
  /// **'Sisa'**
  String get splitFillRest;

  /// No description provided for @splitPaidDirect.
  ///
  /// In id, this message translates to:
  /// **'Bayar langsung'**
  String get splitPaidDirect;

  /// No description provided for @splitOwedToYou.
  ///
  /// In id, this message translates to:
  /// **'Utang ke kamu'**
  String get splitOwedToYou;

  /// No description provided for @splitWalletFallback.
  ///
  /// In id, this message translates to:
  /// **'rekening'**
  String get splitWalletFallback;

  /// No description provided for @splitPaidFromWallet.
  ///
  /// In id, this message translates to:
  /// **'Keluar dari {wallet}'**
  String splitPaidFromWallet(String wallet);

  /// No description provided for @splitDiffVsBill.
  ///
  /// In id, this message translates to:
  /// **'Selisih {diff}'**
  String splitDiffVsBill(String diff);

  /// No description provided for @splitReset.
  ///
  /// In id, this message translates to:
  /// **'Reset'**
  String get splitReset;

  /// No description provided for @splitAdjustPaid.
  ///
  /// In id, this message translates to:
  /// **'Sesuaikan nominal bayar (bulat / selisih)'**
  String get splitAdjustPaid;

  /// No description provided for @splitYourShare.
  ///
  /// In id, this message translates to:
  /// **'Porsi kamu: {amount}'**
  String splitYourShare(String amount);

  /// No description provided for @splitOwedTotal.
  ///
  /// In id, this message translates to:
  /// **'Talangan: {amount}'**
  String splitOwedTotal(String amount);

  /// No description provided for @splitDirectPaidTotal.
  ///
  /// In id, this message translates to:
  /// **'Bayar langsung teman: {amount}'**
  String splitDirectPaidTotal(String amount);

  /// No description provided for @splitErrInvalidBill.
  ///
  /// In id, this message translates to:
  /// **'Total transaksi split bill tidak valid.'**
  String get splitErrInvalidBill;

  /// No description provided for @splitErrEmptyShares.
  ///
  /// In id, this message translates to:
  /// **'Minimal satu teman patungan harus ditambahkan.'**
  String get splitErrEmptyShares;

  /// No description provided for @splitErrEmptyName.
  ///
  /// In id, this message translates to:
  /// **'Nama teman patungan tidak boleh kosong.'**
  String get splitErrEmptyName;

  /// No description provided for @splitErrNameTooLong.
  ///
  /// In id, this message translates to:
  /// **'Nama teman maksimal {max} karakter.'**
  String splitErrNameTooLong(int max);

  /// No description provided for @splitErrInvalidShare.
  ///
  /// In id, this message translates to:
  /// **'Nominal patungan untuk {name} tidak valid.'**
  String splitErrInvalidShare(String name);

  /// No description provided for @splitErrExceedsTotal.
  ///
  /// In id, this message translates to:
  /// **'Melebihi total ({amount})'**
  String splitErrExceedsTotal(String amount);

  /// No description provided for @splitErrInvalidDebit.
  ///
  /// In id, this message translates to:
  /// **'Nominal keluar rekening tidak valid.'**
  String get splitErrInvalidDebit;

  /// No description provided for @splitErrDebitZero.
  ///
  /// In id, this message translates to:
  /// **'Nominal keluar rekening 0 — tidak ada yang dipotong.'**
  String get splitErrDebitZero;

  /// No description provided for @splitErrDebitBelowOwed.
  ///
  /// In id, this message translates to:
  /// **'Kurang {amount} dari piutang'**
  String splitErrDebitBelowOwed(String amount);

  /// No description provided for @splitStatusOffset.
  ///
  /// In id, this message translates to:
  /// **'Impas'**
  String get splitStatusOffset;

  /// No description provided for @splitStatusPaid.
  ///
  /// In id, this message translates to:
  /// **'Lunas'**
  String get splitStatusPaid;

  /// No description provided for @splitStatusPaidDeleted.
  ///
  /// In id, this message translates to:
  /// **'Lunas (rek. dihapus)'**
  String get splitStatusPaidDeleted;

  /// No description provided for @splitSummaryReturned.
  ///
  /// In id, this message translates to:
  /// **'Balik: {amount}'**
  String splitSummaryReturned(String amount);

  /// No description provided for @splitSummaryOffset.
  ///
  /// In id, this message translates to:
  /// **'Impas: {amount}'**
  String splitSummaryOffset(String amount);

  /// No description provided for @splitTileOffset.
  ///
  /// In id, this message translates to:
  /// **'Impas (saldo tetap)'**
  String get splitTileOffset;

  /// No description provided for @splitTileReimburse.
  ///
  /// In id, this message translates to:
  /// **'Pelunasan patungan'**
  String get splitTileReimburse;

  /// No description provided for @splitTileAllPaid.
  ///
  /// In id, this message translates to:
  /// **'Split · Lunas'**
  String get splitTileAllPaid;

  /// No description provided for @splitTileProgress.
  ///
  /// In id, this message translates to:
  /// **'Split · {settled}/{total} lunas'**
  String splitTileProgress(int settled, int total);

  /// No description provided for @settleDepositHeader.
  ///
  /// In id, this message translates to:
  /// **'MASUK KE REKENING'**
  String get settleDepositHeader;

  /// No description provided for @settleMarkOffsetBtn.
  ///
  /// In id, this message translates to:
  /// **'Tandai Impas'**
  String get settleMarkOffsetBtn;

  /// No description provided for @settleMarkPaidBtn.
  ///
  /// In id, this message translates to:
  /// **'Tandai Lunas'**
  String get settleMarkPaidBtn;

  /// No description provided for @settleCopyWa.
  ///
  /// In id, this message translates to:
  /// **'Salin WA'**
  String get settleCopyWa;

  /// No description provided for @settleReminderCopied.
  ///
  /// In id, this message translates to:
  /// **'Teks reminder disalin'**
  String get settleReminderCopied;

  /// No description provided for @settleOffsetDoneTitle.
  ///
  /// In id, this message translates to:
  /// **'Piutang ditandai impas'**
  String get settleOffsetDoneTitle;

  /// No description provided for @settleOffsetDoneMsg.
  ///
  /// In id, this message translates to:
  /// **'Tercatat sebagai pengeluaran tanpa mengubah saldo rekening.'**
  String get settleOffsetDoneMsg;

  /// No description provided for @settlePaidDoneTitle.
  ///
  /// In id, this message translates to:
  /// **'Piutang ditandai lunas'**
  String get settlePaidDoneTitle;

  /// No description provided for @settlePaidDoneMsg.
  ///
  /// In id, this message translates to:
  /// **'Saldo rekening bertambah tanpa tercatat sebagai pemasukan.'**
  String get settlePaidDoneMsg;

  /// No description provided for @settleDeleteTitle.
  ///
  /// In id, this message translates to:
  /// **'Hapus piutang?'**
  String get settleDeleteTitle;

  /// No description provided for @settleDeleteContent.
  ///
  /// In id, this message translates to:
  /// **'Porsi {name} akan dihapus dari daftar piutang.'**
  String settleDeleteContent(String name);

  /// No description provided for @txEditInvalidWalletTitle.
  ///
  /// In id, this message translates to:
  /// **'Rekening Tidak Valid'**
  String get txEditInvalidWalletTitle;

  /// No description provided for @txEditInvalidWalletMsg.
  ///
  /// In id, this message translates to:
  /// **'Rekening asal dan tujuan tidak boleh sama!'**
  String get txEditInvalidWalletMsg;

  /// No description provided for @txEditSplitActiveTitle.
  ///
  /// In id, this message translates to:
  /// **'Split Bill Aktif'**
  String get txEditSplitActiveTitle;

  /// No description provided for @txEditSplitActiveMsg.
  ///
  /// In id, this message translates to:
  /// **'Hapus porsi teman dulu sebelum mengubah tipe transaksi.'**
  String get txEditSplitActiveMsg;

  /// No description provided for @txEditBelowSettledMsg.
  ///
  /// In id, this message translates to:
  /// **'Nominal lebih kecil dari porsi yang sudah dilunasi.'**
  String get txEditBelowSettledMsg;

  /// No description provided for @txUpdatedTitle.
  ///
  /// In id, this message translates to:
  /// **'Transaksi Diperbarui'**
  String get txUpdatedTitle;

  /// No description provided for @txUpdatedMsg.
  ///
  /// In id, this message translates to:
  /// **'Perubahan transaksi & saldo dompet berhasil diperbarui!'**
  String get txUpdatedMsg;

  /// No description provided for @settingsVoiceAiModelPickerLabel.
  ///
  /// In id, this message translates to:
  /// **'Model'**
  String get settingsVoiceAiModelPickerLabel;

  /// No description provided for @settingsVoiceAiModelNeedKey.
  ///
  /// In id, this message translates to:
  /// **'Masukkan API key untuk mendeteksi model otomatis'**
  String get settingsVoiceAiModelNeedKey;

  /// No description provided for @settingsVoiceAiModelNeedEndpoint.
  ///
  /// In id, this message translates to:
  /// **'Masukkan URL endpoint HTTPS valid untuk mendeteksi model'**
  String get settingsVoiceAiModelNeedEndpoint;

  /// No description provided for @settingsVoiceAiModelDetecting.
  ///
  /// In id, this message translates to:
  /// **'Mendeteksi model tersedia...'**
  String get settingsVoiceAiModelDetecting;

  /// No description provided for @settingsVoiceAiModelSelectHint.
  ///
  /// In id, this message translates to:
  /// **'Pilih model tersedia'**
  String get settingsVoiceAiModelSelectHint;

  /// No description provided for @settingsVoiceAiModelSearchHint.
  ///
  /// In id, this message translates to:
  /// **'Cari model...'**
  String get settingsVoiceAiModelSearchHint;

  /// No description provided for @settingsVoiceAiModelSheetTitle.
  ///
  /// In id, this message translates to:
  /// **'Model Tersedia'**
  String get settingsVoiceAiModelSheetTitle;

  /// No description provided for @settingsVoiceAiModelCount.
  ///
  /// In id, this message translates to:
  /// **'{count} model'**
  String settingsVoiceAiModelCount(int count);

  /// No description provided for @settingsVoiceAiModelRetry.
  ///
  /// In id, this message translates to:
  /// **'Coba lagi'**
  String get settingsVoiceAiModelRetry;

  /// No description provided for @settingsVoiceAiModelManualToggle.
  ///
  /// In id, this message translates to:
  /// **'Isi manual'**
  String get settingsVoiceAiModelManualToggle;

  /// No description provided for @settingsVoiceAiModelUseDetected.
  ///
  /// In id, this message translates to:
  /// **'Pakai daftar otomatis'**
  String get settingsVoiceAiModelUseDetected;

  /// No description provided for @settingsVoiceAiModelNoMatch.
  ///
  /// In id, this message translates to:
  /// **'Model tidak ditemukan'**
  String get settingsVoiceAiModelNoMatch;

  /// No description provided for @settingsVoiceAiModelErrAuth.
  ///
  /// In id, this message translates to:
  /// **'API key ditolak oleh penyedia. Periksa kembali key Anda.'**
  String get settingsVoiceAiModelErrAuth;

  /// No description provided for @settingsVoiceAiModelErrUnsupported.
  ///
  /// In id, this message translates to:
  /// **'Endpoint ini tidak menyediakan daftar model otomatis.'**
  String get settingsVoiceAiModelErrUnsupported;

  /// No description provided for @settingsVoiceAiModelErrEmpty.
  ///
  /// In id, this message translates to:
  /// **'Tidak ada model chat yang tersedia untuk key ini.'**
  String get settingsVoiceAiModelErrEmpty;

  /// No description provided for @settingsVoiceAiModelErrNetwork.
  ///
  /// In id, this message translates to:
  /// **'Gagal mendeteksi model. Periksa koneksi atau API key.'**
  String get settingsVoiceAiModelErrNetwork;

  /// No description provided for @dashboardCardEarning.
  ///
  /// In id, this message translates to:
  /// **'Masuk'**
  String get dashboardCardEarning;

  /// No description provided for @dashboardCardSpending.
  ///
  /// In id, this message translates to:
  /// **'Keluar'**
  String get dashboardCardSpending;

  /// No description provided for @dashboardCardSplit.
  ///
  /// In id, this message translates to:
  /// **'Split Bill'**
  String get dashboardCardSplit;

  /// No description provided for @dashboardEarningUp.
  ///
  /// In id, this message translates to:
  /// **'Pemasukan bulan ini naik {pct}% dari bulan lalu.'**
  String dashboardEarningUp(String pct);

  /// No description provided for @dashboardEarningDown.
  ///
  /// In id, this message translates to:
  /// **'Pemasukan bulan ini turun {pct}% dari bulan lalu.'**
  String dashboardEarningDown(String pct);

  /// No description provided for @dashboardEarningFlat.
  ///
  /// In id, this message translates to:
  /// **'Pemasukan bulan ini sama dengan bulan lalu.'**
  String get dashboardEarningFlat;

  /// No description provided for @dashboardEarningNoPrev.
  ///
  /// In id, this message translates to:
  /// **'Total bulan ini: {amount}'**
  String dashboardEarningNoPrev(String amount);

  /// No description provided for @dashboardGoalLabel.
  ///
  /// In id, this message translates to:
  /// **'Target'**
  String get dashboardGoalLabel;

  /// No description provided for @dashboardNetFlowLabel.
  ///
  /// In id, this message translates to:
  /// **'Arus bersih'**
  String get dashboardNetFlowLabel;

  /// No description provided for @dashboardRadarEmpty.
  ///
  /// In id, this message translates to:
  /// **'Belum ada data'**
  String get dashboardRadarEmpty;

  /// No description provided for @dashboardRadarThisMonth.
  ///
  /// In id, this message translates to:
  /// **'Bulan Ini'**
  String get dashboardRadarThisMonth;

  /// No description provided for @dashboardRadarLastMonth.
  ///
  /// In id, this message translates to:
  /// **'Bulan Lalu'**
  String get dashboardRadarLastMonth;

  /// No description provided for @dashboardRadarWalletBank.
  ///
  /// In id, this message translates to:
  /// **'Bank'**
  String get dashboardRadarWalletBank;

  /// No description provided for @dashboardRadarWalletEwallet.
  ///
  /// In id, this message translates to:
  /// **'E-Wallet'**
  String get dashboardRadarWalletEwallet;

  /// No description provided for @dashboardRadarWalletCash.
  ///
  /// In id, this message translates to:
  /// **'Tunai'**
  String get dashboardRadarWalletCash;

  /// No description provided for @dashboardRadarActive.
  ///
  /// In id, this message translates to:
  /// **'Aktif'**
  String get dashboardRadarActive;

  /// No description provided for @dashboardSplitPendingCount.
  ///
  /// In id, this message translates to:
  /// **'{count} orang belum lunas'**
  String dashboardSplitPendingCount(int count);

  /// No description provided for @dashboardSplitTitle.
  ///
  /// In id, this message translates to:
  /// **'Piutang Split Bill'**
  String get dashboardSplitTitle;

  /// No description provided for @dashboardSplitSubtitle.
  ///
  /// In id, this message translates to:
  /// **'Ingatkan teman atau tandai lunas.'**
  String get dashboardSplitSubtitle;

  /// No description provided for @dashboardSafeMonthLabel.
  ///
  /// In id, this message translates to:
  /// **'Aman bulan ini'**
  String get dashboardSafeMonthLabel;

  /// No description provided for @dashboardSafeMonthFiltered.
  ///
  /// In id, this message translates to:
  /// **'Aman ({count} akun)'**
  String dashboardSafeMonthFiltered(int count);

  /// No description provided for @dashboardStreakDays.
  ///
  /// In id, this message translates to:
  /// **'{count} hari'**
  String dashboardStreakDays(int count);

  /// No description provided for @dashboardDaysLeftShort.
  ///
  /// In id, this message translates to:
  /// **'{count}h lagi'**
  String dashboardDaysLeftShort(int count);

  /// No description provided for @dashboardDailyRemaining.
  ///
  /// In id, this message translates to:
  /// **'Sisa hari ini'**
  String get dashboardDailyRemaining;

  /// No description provided for @dashboardDailyIntact.
  ///
  /// In id, this message translates to:
  /// **'Kuota hari ini utuh'**
  String get dashboardDailyIntact;

  /// No description provided for @dashboardActiveWalletsCount.
  ///
  /// In id, this message translates to:
  /// **'{count} rekening aktif'**
  String dashboardActiveWalletsCount(int count);

  /// No description provided for @dashboardBillsLabel.
  ///
  /// In id, this message translates to:
  /// **'Tagihan'**
  String get dashboardBillsLabel;

  /// No description provided for @dashboardBillsUnpaidCount.
  ///
  /// In id, this message translates to:
  /// **'{count} belum lunas'**
  String dashboardBillsUnpaidCount(int count);

  /// No description provided for @dashboardBillsAllPaid.
  ///
  /// In id, this message translates to:
  /// **'Lunas bulan ini'**
  String get dashboardBillsAllPaid;

  /// No description provided for @dashboardBillsNone.
  ///
  /// In id, this message translates to:
  /// **'Belum ada tagihan'**
  String get dashboardBillsNone;

  /// No description provided for @dashboardCashflowTitle.
  ///
  /// In id, this message translates to:
  /// **'Arus Kas Hari Ini'**
  String get dashboardCashflowTitle;

  /// No description provided for @dashboardHistoryShortTitle.
  ///
  /// In id, this message translates to:
  /// **'Riwayat'**
  String get dashboardHistoryShortTitle;

  /// No description provided for @dashboardHistoryCountToday.
  ///
  /// In id, this message translates to:
  /// **'{count} hari ini'**
  String dashboardHistoryCountToday(int count);

  /// No description provided for @dashboardEmptyTodayHint.
  ///
  /// In id, this message translates to:
  /// **'Ketuk + untuk catat manual, suara, atau foto struk.'**
  String get dashboardEmptyTodayHint;

  /// No description provided for @streakDaysUnit.
  ///
  /// In id, this message translates to:
  /// **'hari'**
  String get streakDaysUnit;

  /// No description provided for @streakDaysShort.
  ///
  /// In id, this message translates to:
  /// **'{count} hari'**
  String streakDaysShort(int count);

  /// No description provided for @streakHeroActiveSub.
  ///
  /// In id, this message translates to:
  /// **'hari hemat · s.d. kemarin'**
  String get streakHeroActiveSub;

  /// No description provided for @streakHeroBrokenSub.
  ///
  /// In id, this message translates to:
  /// **'padam · lewat kuota {amount}'**
  String streakHeroBrokenSub(String amount);

  /// No description provided for @streakHeroEmptySub.
  ///
  /// In id, this message translates to:
  /// **'belum menyala · kunci 23:59'**
  String get streakHeroEmptySub;

  /// No description provided for @streakTodayQuotaLabel.
  ///
  /// In id, this message translates to:
  /// **'kuota hari ini'**
  String get streakTodayQuotaLabel;

  /// No description provided for @streakTodayLeft.
  ///
  /// In id, this message translates to:
  /// **'sisa {amount}'**
  String streakTodayLeft(String amount);

  /// No description provided for @streakTodayOver.
  ///
  /// In id, this message translates to:
  /// **'+{amount} lewat'**
  String streakTodayOver(String amount);

  /// No description provided for @streakTodayEmpty.
  ///
  /// In id, this message translates to:
  /// **'kuota {amount}'**
  String streakTodayEmpty(String amount);

  /// No description provided for @streakBestLabel.
  ///
  /// In id, this message translates to:
  /// **'Rekor terbaik'**
  String get streakBestLabel;

  /// No description provided for @streakMonthHematLabel.
  ///
  /// In id, this message translates to:
  /// **'Hemat {month}'**
  String streakMonthHematLabel(String month);

  /// No description provided for @streakNoSpendLabel.
  ///
  /// In id, this message translates to:
  /// **'Nol keluar'**
  String get streakNoSpendLabel;

  /// No description provided for @streakHeatmapTitle.
  ///
  /// In id, this message translates to:
  /// **'Peta Hemat Harian'**
  String get streakHeatmapTitle;

  /// No description provided for @streakHeatmapWeeks.
  ///
  /// In id, this message translates to:
  /// **'14 minggu terakhir'**
  String get streakHeatmapWeeks;

  /// No description provided for @streakLegendOver.
  ///
  /// In id, this message translates to:
  /// **'Lewat'**
  String get streakLegendOver;

  /// No description provided for @streakLegendTight.
  ///
  /// In id, this message translates to:
  /// **'Mepet'**
  String get streakLegendTight;

  /// No description provided for @streakLegendZero.
  ///
  /// In id, this message translates to:
  /// **'Rp 0'**
  String get streakLegendZero;

  /// No description provided for @streakStatusSafe.
  ///
  /// In id, this message translates to:
  /// **'Aman · sisa {amount}'**
  String streakStatusSafe(String amount);

  /// No description provided for @streakStatusZero.
  ///
  /// In id, this message translates to:
  /// **'Nol keluar · aman'**
  String get streakStatusZero;

  /// No description provided for @streakStatusOver.
  ///
  /// In id, this message translates to:
  /// **'Lewat kuota {amount}'**
  String streakStatusOver(String amount);

  /// No description provided for @streakStatusOverToday.
  ///
  /// In id, this message translates to:
  /// **'Lewat · besok nyalakan ulang'**
  String get streakStatusOverToday;

  /// No description provided for @streakStatusDayOne.
  ///
  /// In id, this message translates to:
  /// **'Hari ke-1 berjalan'**
  String get streakStatusDayOne;

  /// No description provided for @streakSpentLabel.
  ///
  /// In id, this message translates to:
  /// **'Terpakai {amount}'**
  String streakSpentLabel(String amount);

  /// No description provided for @streakQuotaLabel.
  ///
  /// In id, this message translates to:
  /// **'Kuota {amount}'**
  String streakQuotaLabel(String amount);

  /// No description provided for @streakTxHint.
  ///
  /// In id, this message translates to:
  /// **'{count} transaksi · ketuk kotak peta untuk ganti tanggal'**
  String streakTxHint(int count);

  /// No description provided for @streakEmptyTitle.
  ///
  /// In id, this message translates to:
  /// **'Belum ada transaksi hari ini.'**
  String get streakEmptyTitle;

  /// No description provided for @streakEmptySub.
  ///
  /// In id, this message translates to:
  /// **'Catat pengeluaran pertama untuk menyalakan api pertama malam ini pukul 23:59.'**
  String get streakEmptySub;

  /// No description provided for @streakEmptyDayTitle.
  ///
  /// In id, this message translates to:
  /// **'Tidak ada transaksi pada tanggal ini.'**
  String get streakEmptyDayTitle;

  /// No description provided for @streakViewMonth.
  ///
  /// In id, this message translates to:
  /// **'Bulan'**
  String get streakViewMonth;

  /// No description provided for @noteVoiceTooltip.
  ///
  /// In id, this message translates to:
  /// **'Dikte catatan'**
  String get noteVoiceTooltip;

  /// No description provided for @noteVoiceStopTooltip.
  ///
  /// In id, this message translates to:
  /// **'Hentikan dikte'**
  String get noteVoiceStopTooltip;

  /// No description provided for @noteVoiceUnavailableTitle.
  ///
  /// In id, this message translates to:
  /// **'Input suara tidak tersedia'**
  String get noteVoiceUnavailableTitle;

  /// No description provided for @noteVoiceUnavailableMsg.
  ///
  /// In id, this message translates to:
  /// **'Fitur ini belum tersedia di perangkat ini.'**
  String get noteVoiceUnavailableMsg;

  /// No description provided for @noteVoicePermissionDeniedMsg.
  ///
  /// In id, this message translates to:
  /// **'Izinkan akses mikrofon untuk mendikte catatan.'**
  String get noteVoicePermissionDeniedMsg;

  /// No description provided for @noteVoiceFailedMsg.
  ///
  /// In id, this message translates to:
  /// **'Gagal memulai input suara. Coba lagi.'**
  String get noteVoiceFailedMsg;

  /// No description provided for @healthBalanceSplitLiquidDesc.
  ///
  /// In id, this message translates to:
  /// **'Saldo aktif di rekening bank, e-wallet, dan kas.'**
  String get healthBalanceSplitLiquidDesc;

  /// No description provided for @healthBalanceSplitPocketDesc.
  ///
  /// In id, this message translates to:
  /// **'Dana yang disisihkan di Kantong Tabungan & Darurat.'**
  String get healthBalanceSplitPocketDesc;

  /// No description provided for @exitConfirmTitle.
  ///
  /// In id, this message translates to:
  /// **'Tekan kembali sekali lagi untuk keluar'**
  String get exitConfirmTitle;

  /// No description provided for @exitConfirmTag.
  ///
  /// In id, this message translates to:
  /// **'KELUAR'**
  String get exitConfirmTag;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en', 'id'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
    case 'id':
      return AppLocalizationsId();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
