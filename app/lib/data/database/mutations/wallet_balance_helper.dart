part of '../app_database.dart';

/// Shared validation and atomic wallet balance delta application across ledger mutations.
extension WalletBalanceHelper on AppDatabase {
  static const String canonicalTransferCategoryId = '11111111-1111-4111-8111-111111111111';
  static const Set<String> validTxTypes = {'expense', 'income', 'transfer'};

  void _requireValidAmount(double amount, [String label = 'Nominal transaksi']) {
    if (!amount.isFinite || amount <= 0) {
      throw ArgumentError('$label harus berupa angka valid lebih dari 0.');
    }
  }

  void _requireValidTxType(String type) {
    if (!validTxTypes.contains(type)) {
      throw ArgumentError.value(type, 'type', 'Tipe transaksi tidak valid.');
    }
  }

  Future<CategoryEntry> _requireActiveCategory(String categoryId) async {
    final cat = await (select(categories)
          ..where((c) => c.id.equals(categoryId) & c.isDeleted.equals(false)))
        .getSingleOrNull();
    if (cat == null) throw StateError('Kategori tidak ditemukan atau sudah dihapus.');
    return cat;
  }

  Future<WalletEntry> _requireActiveWallet(String walletId, String missingMessage) async {
    final wallet = await (select(wallets)
          ..where((w) => w.id.equals(walletId) & w.isDeleted.equals(false)))
        .getSingleOrNull();
    if (wallet == null) throw StateError(missingMessage);
    return wallet;
  }

  /// Applies (`sign = 1`) or reverses (`sign = -1`) a transaction's wallet balance effect.
  /// Validates destination wallet before debiting source on forward transfers, and
  /// handles destination updates independently of source presence during reversals.
  Future<void> _applyWalletBalanceEffect({
    required String walletId,
    String? destinationWalletId,
    required String type,
    required double amount,
    required int sign,
    required DateTime now,
    bool requireActiveWallets = true,
    bool allowUnlinkedTransfer = false,
    bool isPocketWithdrawal = false,
  }) async {
    _requireValidAmount(amount);
    _requireValidTxType(type);
    if (sign != 1 && sign != -1) {
      throw ArgumentError.value(sign, 'sign', 'Must be 1 or -1.');
    }

    final source = await (select(wallets)
          ..where((w) => requireActiveWallets
              ? (w.id.equals(walletId) & w.isDeleted.equals(false))
              : w.id.equals(walletId)))
        .getSingleOrNull();
    if (requireActiveWallets && source == null) {
      throw StateError('Rekening tidak ditemukan atau sudah dihapus.');
    }

    WalletEntry? dest;
    final needsDest = type == 'transfer' && !allowUnlinkedTransfer;
    if (needsDest && sign == 1) {
      if (destinationWalletId == null || destinationWalletId.isEmpty || destinationWalletId == walletId) {
        throw ArgumentError('Transfer harus memiliki rekening tujuan yang berbeda.');
      }
      dest = await _requireActiveWallet(destinationWalletId, 'Rekening tujuan transfer tidak ditemukan.');
      if (source != null && dest.profileId != source.profileId) {
        throw StateError('Transfer internal hanya berlaku dalam profil yang sama.');
      }
    } else if (type == 'transfer' && destinationWalletId != null && destinationWalletId.isNotEmpty && destinationWalletId != walletId) {
      dest = await (select(wallets)
            ..where((w) => requireActiveWallets
                ? (w.id.equals(destinationWalletId) & w.isDeleted.equals(false))
                : w.id.equals(destinationWalletId)))
          .getSingleOrNull();
      if (requireActiveWallets && dest == null) {
        throw StateError('Rekening tujuan transfer tidak ditemukan atau sudah dihapus.');
      }
    }

    if (source != null) {
      final isWalletCredit = type == 'income' || (type == 'transfer' && destinationWalletId == null && isPocketWithdrawal);
      final delta = (isWalletCredit ? amount : -amount) * sign;
      await (update(wallets)..where((w) => w.id.equals(source.id))).write(
        WalletsCompanion(balance: Value(source.balance + delta), updatedAt: Value(now), isSynced: const Value(false)),
      );
    }
    if (dest != null) {
      final destDelta = amount * sign;
      await (update(wallets)..where((w) => w.id.equals(dest!.id))).write(
        WalletsCompanion(balance: Value(dest.balance + destDelta), updatedAt: Value(now), isSynced: const Value(false)),
      );
    }
  }

  Future<PocketEntry?> _findLinkedPocket(TransactionEntry tx) {
    final ref = tx.externalRef;
    if (!PocketLedgerMatcher.isMutablePocketRef(ref)) return Future.value(null);
    final id = PocketLedgerMatcher.extractPocketId(ref)!;
    return (select(pockets)
          ..where((p) => p.id.equals(id) & p.isDeleted.equals(false) & profileFilter(p.profileId, tx.profileId)))
        .getSingleOrNull();
  }

  Future<void> _adjustLinkedPocket(
    TransactionEntry tx,
    DateTime now, {
    required bool isRevert,
    double? overrideAmount,
  }) async {
    final pocket = await _findLinkedPocket(tx);
    if (pocket == null) return;
    final amt = overrideAmount ?? tx.amount;
    final isDeposit = PocketLedgerMatcher.isDeposit(tx);
    final delta = isDeposit ? (isRevert ? -amt : amt) : (isRevert ? amt : -amt);
    final next = pocket.currentAmount + delta;
    if (!next.isFinite || next < 0) {
      throw StateError('Saldo kantong tidak mencukupi untuk menyesuaikan transaksi ini.');
    }
    await (update(pockets)..where((p) => p.id.equals(pocket.id))).write(
      PocketsCompanion(currentAmount: Value(next), updatedAt: Value(now), isSynced: const Value(false)),
    );
  }
}
