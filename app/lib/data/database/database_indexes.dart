part of 'app_database.dart';

/// Idempotent composite and partial indexes for windowed queries and ledger lookups.
extension DatabaseIndexes on AppDatabase {
  Future<void> ensurePerformanceIndexes() async {
    await customStatement(
      'CREATE INDEX IF NOT EXISTS idx_transactions_profile_deleted_date '
      'ON transactions (profile_id, is_deleted, transaction_date DESC)',
    );
    await customStatement(
      'CREATE INDEX IF NOT EXISTS idx_transactions_wallet_deleted_date '
      'ON transactions (wallet_id, is_deleted, transaction_date DESC)',
    );
    await customStatement(
      'CREATE INDEX IF NOT EXISTS idx_transactions_dest_wallet_deleted_date '
      'ON transactions (destination_wallet_id, is_deleted, transaction_date DESC) '
      'WHERE destination_wallet_id IS NOT NULL',
    );
    await customStatement(
      'CREATE INDEX IF NOT EXISTS idx_transactions_external_ref '
      'ON transactions (external_ref) WHERE external_ref IS NOT NULL',
    );
    await customStatement(
      'CREATE INDEX IF NOT EXISTS idx_receivables_tx_deleted '
      'ON receivables (transaction_id, is_deleted)',
    );
    await customStatement(
      'CREATE INDEX IF NOT EXISTS idx_receivables_profile_deleted '
      'ON receivables (profile_id, is_deleted)',
    );
  }
}
