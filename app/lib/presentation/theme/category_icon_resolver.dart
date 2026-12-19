import 'package:flutter/material.dart';
import '../../l10n/app_localizations.dart';

class CategoryIconItem {
  final String id;
  final IconData icon;

  const CategoryIconItem({required this.id, required this.icon});
}

class CategoryIconResolver {
  static const List<CategoryIconItem> availableIcons = [
    CategoryIconItem(id: 'utensils', icon: Icons.restaurant_rounded),
    CategoryIconItem(id: 'coffee', icon: Icons.coffee_rounded),
    CategoryIconItem(id: 'shopping_bag', icon: Icons.shopping_bag_rounded),
    CategoryIconItem(id: 'storefront', icon: Icons.storefront_rounded),
    CategoryIconItem(id: 'car', icon: Icons.directions_car_rounded),
    CategoryIconItem(id: 'local_gas_station', icon: Icons.local_gas_station_rounded),
    CategoryIconItem(id: 'receipt', icon: Icons.receipt_long_rounded),
    CategoryIconItem(id: 'electric_bolt', icon: Icons.electric_bolt_rounded),
    CategoryIconItem(id: 'wifi', icon: Icons.wifi_rounded),
    CategoryIconItem(id: 'film', icon: Icons.play_circle_fill_rounded),
    CategoryIconItem(id: 'music', icon: Icons.music_note_rounded),
    CategoryIconItem(id: 'heart_pulse', icon: Icons.favorite_rounded),
    CategoryIconItem(id: 'fitness_center', icon: Icons.fitness_center_rounded),
    CategoryIconItem(id: 'spa', icon: Icons.spa_rounded),
    CategoryIconItem(id: 'graduation_cap', icon: Icons.school_rounded),
    CategoryIconItem(id: 'child_care', icon: Icons.child_care_rounded),
    CategoryIconItem(id: 'home', icon: Icons.home_rounded),
    CategoryIconItem(id: 'credit_card', icon: Icons.credit_card_rounded),
    CategoryIconItem(id: 'flight', icon: Icons.flight_rounded),
    CategoryIconItem(id: 'pets', icon: Icons.pets_rounded),
    CategoryIconItem(id: 'volunteer_activism', icon: Icons.volunteer_activism_rounded),
    CategoryIconItem(id: 'work', icon: Icons.work_rounded),
    CategoryIconItem(id: 'banknote', icon: Icons.account_balance_wallet_rounded),
    CategoryIconItem(id: 'account_balance', icon: Icons.account_balance_rounded),
    CategoryIconItem(id: 'card_giftcard', icon: Icons.card_giftcard_rounded),
    CategoryIconItem(id: 'sparkles', icon: Icons.auto_awesome_rounded),
    CategoryIconItem(id: 'trending_up', icon: Icons.trending_up_rounded),
    CategoryIconItem(id: 'category', icon: Icons.category_rounded),
  ];

  static String localizedLabel(AppLocalizations l10n, String id) => switch (id.toLowerCase()) {
        'utensils' => l10n.catIconUtensils,
        'coffee' => l10n.catIconCoffee,
        'shopping_bag' => l10n.catIconShoppingBag,
        'storefront' => l10n.catIconStorefront,
        'car' => l10n.catIconCar,
        'local_gas_station' => l10n.catIconGas,
        'receipt' => l10n.catIconReceipt,
        'electric_bolt' => l10n.catIconBolt,
        'wifi' => l10n.catIconWifi,
        'film' => l10n.catIconFilm,
        'music' => l10n.catIconMusic,
        'heart_pulse' => l10n.catIconHealth,
        'fitness_center' => l10n.catIconFitness,
        'spa' => l10n.catIconSpa,
        'graduation_cap' => l10n.catIconEducation,
        'child_care' => l10n.catIconFamily,
        'home' => l10n.catIconHome,
        'credit_card' => l10n.catIconCreditCard,
        'flight' => l10n.catIconFlight,
        'pets' => l10n.catIconPets,
        'volunteer_activism' => l10n.catIconDonation,
        'work' => l10n.catIconWork,
        'banknote' => l10n.catIconBanknote,
        'account_balance' => l10n.catIconBank,
        'card_giftcard' => l10n.catIconGift,
        'sparkles' => l10n.catIconBonus,
        'trending_up' => l10n.catIconInvestment,
        _ => l10n.catIconOther,
      };

  static IconData mapCategoryIcon(String? name, {IconData fallback = Icons.receipt_long_rounded}) {
    switch (name?.toLowerCase()) {
      case 'utensils': case 'restaurant': case 'fastfood': return Icons.restaurant_rounded;
      case 'coffee': case 'cafe': case 'local_cafe': return Icons.coffee_rounded;
      case 'shopping_bag': case 'shopping_cart': return Icons.shopping_bag_rounded;
      case 'storefront': case 'store': return Icons.storefront_rounded;
      case 'car': case 'directions_car': return Icons.directions_car_rounded;
      case 'local_gas_station': case 'gas': case 'gas_station': return Icons.local_gas_station_rounded;
      case 'receipt': case 'receipt_long': return Icons.receipt_long_rounded;
      case 'electric_bolt': case 'bolt': case 'flash_on': return Icons.electric_bolt_rounded;
      case 'wifi': case 'internet': return Icons.wifi_rounded;
      case 'film': case 'movie': case 'play': return Icons.play_circle_fill_rounded;
      case 'music': case 'music_note': return Icons.music_note_rounded;
      case 'heart_pulse': case 'favorite': return Icons.favorite_rounded;
      case 'fitness_center': case 'gym': case 'sports': return Icons.fitness_center_rounded;
      case 'spa': case 'beauty': case 'self_care': return Icons.spa_rounded;
      case 'graduation_cap': case 'school': return Icons.school_rounded;
      case 'child_care': case 'family': case 'kids': return Icons.child_care_rounded;
      case 'home': case 'house': return Icons.home_rounded;
      case 'credit_card': case 'card': return Icons.credit_card_rounded;
      case 'flight': case 'travel': return Icons.flight_rounded;
      case 'pets': case 'pet': return Icons.pets_rounded;
      case 'volunteer_activism': case 'donation': case 'handshake': return Icons.volunteer_activism_rounded;
      case 'work': case 'business': return Icons.work_rounded;
      case 'banknote': case 'account_balance_wallet': case 'wallet': return Icons.account_balance_wallet_rounded;
      case 'account_balance': case 'other_income': return Icons.account_balance_rounded;
      case 'card_giftcard': case 'gift': return Icons.card_giftcard_rounded;
      case 'sparkles': case 'auto_awesome': return Icons.auto_awesome_rounded;
      case 'trending_up': return Icons.trending_up_rounded;
      case 'repeat': case 'swap_horiz': return Icons.swap_horiz_rounded;
      case 'savings': return Icons.savings_rounded;
      case 'flag': return Icons.flag_rounded;
      case 'category': return Icons.category_rounded;
      default: return fallback;
    }
  }
}
