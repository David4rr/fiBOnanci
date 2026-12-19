import 'package:drift/drift.dart';
import '../app_database.dart';

CategoriesCompanion _cat(String id, String name, String type, String icon, String hex, DateTime now) =>
    CategoriesCompanion(
      id: Value(id),
      name: Value(name),
      type: Value(type),
      iconName: Value(icon),
      colorHex: Value(hex),
      createdAt: Value(now),
      updatedAt: Value(now),
      isSynced: const Value(false),
      isDeleted: const Value(false),
    );

List<CategoriesCompanion> getDefaultCategoriesSeed(DateTime now) {
  return [
    // Expense categories (16)
    _cat('11111111-1111-4111-8111-111111111101', 'Makanan & Minuman', 'expense', 'utensils', '#EF4444', now),
    _cat('11111111-1111-4111-8111-111111111112', 'Kopi & Kafe', 'expense', 'coffee', '#B45309', now),
    _cat('11111111-1111-4111-8111-111111111102', 'Transportasi', 'expense', 'car', '#F97316', now),
    _cat('11111111-1111-4111-8111-111111111103', 'Belanja & Kebutuhan', 'expense', 'shopping_bag', '#F59E0B', now),
    _cat('11111111-1111-4111-8111-111111111104', 'Tagihan & Utilitas', 'expense', 'receipt', '#3B82F6', now),
    _cat('11111111-1111-4111-8111-111111111113', 'Rumah & Kos', 'expense', 'home', '#6366F1', now),
    _cat('11111111-1111-4111-8111-111111111114', 'Cicilan & Utang', 'expense', 'credit_card', '#DC2626', now),
    _cat('11111111-1111-4111-8111-111111111105', 'Hiburan & Langganan', 'expense', 'film', '#8B5CF6', now),
    _cat('11111111-1111-4111-8111-111111111115', 'Travel & Liburan', 'expense', 'flight', '#0EA5E9', now),
    _cat('11111111-1111-4111-8111-111111111106', 'Kesehatan', 'expense', 'heart_pulse', '#EC4899', now),
    _cat('11111111-1111-4111-8111-111111111116', 'Olahraga & Kebugaran', 'expense', 'fitness_center', '#84CC16', now),
    _cat('11111111-1111-4111-8111-111111111117', 'Perawatan & Kecantikan', 'expense', 'spa', '#D946EF', now),
    _cat('11111111-1111-4111-8111-111111111107', 'Pendidikan & Kursus', 'expense', 'graduation_cap', '#06B6D4', now),
    _cat('11111111-1111-4111-8111-111111111123', 'Keluarga & Anak', 'expense', 'child_care', '#FB7185', now),
    _cat('11111111-1111-4111-8111-111111111118', 'Donasi & Sosial', 'expense', 'volunteer_activism', '#14B8A6', now),
    _cat('11111111-1111-4111-8111-111111111119', 'Hewan Peliharaan', 'expense', 'pets', '#F59E0B', now),
    // Income categories (6)
    _cat('11111111-1111-4111-8111-111111111108', 'Gaji & Pendapatan Pokok', 'income', 'banknote', '#10B981', now),
    _cat('11111111-1111-4111-8111-111111111109', 'Bonus & Freelance', 'income', 'sparkles', '#14B8A6', now),
    _cat('11111111-1111-4111-8111-111111111120', 'Usaha & Penjualan', 'income', 'storefront', '#059669', now),
    _cat('11111111-1111-4111-8111-111111111110', 'Investasi & Bunga', 'income', 'trending_up', '#22C55E', now),
    _cat('11111111-1111-4111-8111-111111111121', 'Hadiah & Cashback', 'income', 'card_giftcard', '#34D399', now),
    _cat('11111111-1111-4111-8111-111111111122', 'Pendapatan Lainnya', 'income', 'account_balance', '#6EE7B7', now),
    // Transfer sentinel (1) — preserve ID & type for ledger integrity
    _cat('11111111-1111-4111-8111-111111111111', 'Transfer Antar Rekening', 'expense', 'repeat', '#64748B', now),
  ];
}
