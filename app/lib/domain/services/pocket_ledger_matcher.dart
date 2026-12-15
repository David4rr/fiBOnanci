import '../../data/database/app_database.dart';

/// Canonical `externalRef` convention, type allowlist, and direction classifier
/// shared across database mutations, analytics/trend services, and pocket UI.
class PocketLedgerMatcher {
  static const String depositPrefix = 'pocket_in_';
  static const String withdrawPrefix = 'pocket_out_';
  static const String closePrefix = 'pocket_close_';
  static const String legacyDepositPrefix = 'pocket_deposit_';
  static const String legacyPrefix = 'pocket_';

  static const Set<String> validTypes = {'savings', 'retirement', 'emergency', 'goal'};

  static void validateType(String type) {
    if (!validTypes.contains(type)) {
      throw ArgumentError.value(type, 'type', 'Tipe kantong tidak valid.');
    }
  }

  static String depositRef(String pocketId) => '$depositPrefix$pocketId';
  static String withdrawRef(String pocketId) => '$withdrawPrefix$pocketId';
  static String closeRef(String pocketId) => '$closePrefix$pocketId';

  static bool isPocketRef(String? ref) =>
      ref != null && ref.startsWith(legacyPrefix) && ref.length > legacyPrefix.length;

  static bool isCloseRefund(String? ref) =>
      ref != null && ref.startsWith(closePrefix) && ref.length > closePrefix.length;

  static bool isMutablePocketRef(String? ref) => isPocketRef(ref) && !isCloseRefund(ref);

  static bool isPocketTransaction(TransactionEntry tx) => !tx.isDeleted && isPocketRef(tx.externalRef);

  static String? extractPocketId(String? ref) {
    if (!isPocketRef(ref)) return null;
    for (final prefix in const [closePrefix, legacyDepositPrefix, depositPrefix, withdrawPrefix, legacyPrefix]) {
      if (ref!.startsWith(prefix)) {
        final id = ref.substring(prefix.length);
        return id.isNotEmpty ? id : null;
      }
    }
    return null;
  }

  static bool matchesPocket(TransactionEntry tx, String pocketId) =>
      !tx.isDeleted && pocketId.isNotEmpty && extractPocketId(tx.externalRef) == pocketId;

  /// Returns `true` for deposits into a pocket (wallet debit) and `false` for
  /// withdrawals or closure refunds back to a wallet (wallet credit).
  /// Supports pre-Wave-3 `pocket_<id>` rows where withdrawals stored `type == 'income'`.
  static bool isDeposit(TransactionEntry tx) {
    final ref = tx.externalRef;
    if (ref != null) {
      if (ref.startsWith(depositPrefix) || ref.startsWith(legacyDepositPrefix)) return true;
      if (ref.startsWith(withdrawPrefix) || ref.startsWith(closePrefix)) return false;
    }
    return tx.type == 'transfer';
  }

  static bool isWithdrawal(TransactionEntry tx) => !isDeposit(tx);
}
