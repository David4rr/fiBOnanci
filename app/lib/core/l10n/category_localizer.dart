import 'package:flutter/widgets.dart';
import '../../data/database/app_database.dart';
import '../../l10n/app_localizations.dart';
import 'locale_notifier.dart';

/// Translates unedited seeded default category names to the active UI locale while
/// preserving user-created and user-renamed category names verbatim.
class CategoryLocalizer {
  static String name(BuildContext context, {String? id, required String rawName}) {
    return byL10n(AppL10n.of(context), id: id, rawName: rawName);
  }

  static String entry(BuildContext context, CategoryEntry category) {
    return name(context, id: category.id, rawName: category.name);
  }

  static String byL10n(AppLocalizations l10n, {String? id, required String rawName}) {
    final legacy = switch (id) {
      'cat_food' => l10n.catDefaultFood,
      'cat_transport' => l10n.catDefaultTransport,
      'cat_shopping' => l10n.catDefaultShopping,
      'cat_bills' => l10n.catDefaultBills,
      'cat_entertainment' => l10n.catDefaultEntertainment,
      'cat_health' => l10n.catDefaultHealth,
      'cat_education' => l10n.catDefaultEducation,
      _ => null,
    };
    if (legacy != null) return legacy;

    return switch (rawName.trim()) {
      'Makanan & Minuman' => l10n.catDefaultFood,
      'Kopi & Kafe' => l10n.catDefaultCoffee,
      'Transportasi' => l10n.catDefaultTransport,
      'Belanja & Kebutuhan' => l10n.catDefaultShopping,
      'Tagihan & Utilitas' => l10n.catDefaultBills,
      'Rumah & Kos' => l10n.catDefaultHousing,
      'Cicilan & Utang' => l10n.catDefaultDebt,
      'Hiburan & Langganan' => l10n.catDefaultEntertainment,
      'Travel & Liburan' => l10n.catDefaultTravel,
      'Kesehatan' => l10n.catDefaultHealth,
      'Olahraga & Kebugaran' => l10n.catDefaultFitness,
      'Perawatan & Kecantikan' => l10n.catDefaultPersonalCare,
      'Pendidikan & Kursus' => l10n.catDefaultEducation,
      'Keluarga & Anak' => l10n.catDefaultFamily,
      'Donasi & Sosial' => l10n.catDefaultCharity,
      'Hewan Peliharaan' => l10n.catDefaultPets,
      'Gaji & Pendapatan Pokok' => l10n.catDefaultSalary,
      'Bonus & Freelance' => l10n.catDefaultBonus,
      'Usaha & Penjualan' => l10n.catDefaultBusiness,
      'Investasi & Bunga' => l10n.catDefaultInvestment,
      'Hadiah & Cashback' => l10n.catDefaultGifts,
      'Pendapatan Lainnya' => l10n.catDefaultOtherIncome,
      'Transfer Antar Rekening' => l10n.catDefaultTransfer,
      _ => rawName,
    };
  }
}
