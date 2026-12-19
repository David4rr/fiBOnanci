import '../../domain/services/split_bill_service.dart';
import '../database/app_database.dart';

abstract class FinanceRepository {
  static const int defaultTransactionLimit = 5000;

  Stream<List<WalletEntry>> watchWallets({String? profileId});
  Stream<List<CategoryEntry>> watchCategories();
  Stream<List<TransactionEntry>> watchRecentTransactions({String? profileId, int? limit = 50});
  Stream<List<TransactionEntry>> watchTransactionsSince({String? profileId, required DateTime startInclusive});
  Stream<List<SubscriptionEntry>> watchActiveSubscriptions({String? profileId});

  Future<List<WalletEntry>> getWallets({String? profileId});
  Future<List<CategoryEntry>> getCategories();
  Future<List<SubscriptionEntry>> getSubscriptions({String? profileId});
  Future<List<TransactionEntry>> getTransactions({String? profileId, int? limit = 50});
  Future<List<TransactionEntry>> getTransactionsSince({String? profileId, required DateTime startInclusive});
  Future<List<TransactionEntry>> getTransactionsInRange({String? profileId, required DateTime startInclusive, required DateTime endExclusive, String? walletId});
  Future<List<TransactionEntry>> getTransactionsForPocket({String? profileId, required String pocketId});
  Future<List<TransactionEntry>> getTransactionsForWallet({String? profileId, required String walletId, int? limit});
  Future<List<TransactionEntry>> getTransactionsPage({String? profileId, DateTime? beforeDate, String? walletId, int limit = 100});
  Future<int> countActiveTransactions({String? profileId});

  Future<void> addTransaction({
    required String walletId,
    required String categoryId,
    required double amount,
    required String type,
    String? destinationWalletId,
    String? notes,
    DateTime? transactionDate,
    String source = 'manual',
    String? externalRef,
    String? profileId,
  });
  Future<void> transferCrossProfileFunds({
    required String sourceWalletId,
    required String destinationWalletId,
    required double amount,
    String? notes,
    DateTime? transactionDate,
    String source = 'manual',
  });

  Future<void> updateTransaction({
    required String transactionId,
    required String newWalletId,
    required double newAmount,
    required String newType,
    required String newCategoryId,
    String? newDestinationWalletId,
    String? newNotes,
  });

  Future<void> deleteTransaction(String transactionId);

  Future<void> addSubscription({
    required String title,
    required double cost,
    required int dueDay,
    required DateTime nextDueDate,
    required String walletId,
    required String categoryId,
    bool autoDeduct = false,
    String billingCycle = 'monthly',
    bool isInstallment = false,
    int? totalCycles,
    DateTime? deadlineDate,
    String? profileId,
  });

  Future<void> updateSubscription({
    required String subscriptionId,
    required String title,
    required double cost,
    required int dueDay,
    required DateTime nextDueDate,
    required String walletId,
    required String categoryId,
    bool autoDeduct = false,
    String billingCycle = 'monthly',
    String status = 'active',
    bool isInstallment = false,
    int? totalCycles,
    int paidCycles = 0,
    DateTime? deadlineDate,
  });

  Future<void> deleteSubscription(String subscriptionId);

  Future<void> markSubscriptionAsPaid(String subscriptionId, {double? actualAmount, DateTime? paymentDate, String? existingTransactionId});

  Future<void> updateWalletBalance(String walletId, double newBalance, {String? accountNumber});

  Future<void> addWallet({
    required String name,
    required String type,
    String? accountNumber,
    required double initialBalance,
    required String colorHex,
    required String iconName,
    String? boundPackageName,
    String? profileId,
    bool createInitialTransaction = false,
  });
  Future<void> deleteWallet(String walletId);

  Stream<List<NotificationRuleEntry>> watchNotificationRules({String? profileId});
  Future<List<NotificationRuleEntry>> getNotificationRules({String? profileId});
  Future<List<NotificationRuleEntry>> getNotificationRulesForWallet(String walletId);
  Future<void> bindWalletToPackage({
    required String walletId,
    required String packageName,
    bool isEnabled = true,
    String? profileId,
  });
  Future<void> unbindPackage(String packageName);

  Stream<List<PocketEntry>> watchPockets({String? profileId});
  Future<List<PocketEntry>> getPockets({String? profileId});

  Future<void> addPocket({
    required String name, required String type, double? targetAmount, double initialAmount = 0.0,
    required String colorHex, required String iconName, DateTime? targetDate, String? linkedWalletId,
    String? notes, String? profileId, String? imagePath, bool autoSweepSurplus = false, bool reminderEnabled = true,
  });

  Future<void> updatePocket({
    required String pocketId, required String name, required String type, double? targetAmount,
    required String colorHex, required String iconName, DateTime? targetDate, String? linkedWalletId,
    String? notes, String? imagePath, bool? autoSweepSurplus, bool? reminderEnabled,
  });

  Future<void> deletePocket(String pocketId);

  Future<void> transferPocketFunds({
    required String pocketId, required String walletId, required double amount, required bool isDepositToPocket, String? notes,
  });

  Future<PocketSweepExecutionResult> executeDailySurplusSweep({
    required String profileId, required DateTime referenceDate, required int cycleDay, Set<String>? allowedWalletIds,
  });

  Stream<List<ProfileEntry>> watchProfiles();
  Future<List<ProfileEntry>> getProfiles();
  Future<ProfileEntry?> getActiveProfile();

  Future<String> addProfile({
    required String username,
    required String fullName,
    String? email,
    String? phone,
    String? avatarPath,
    String? occupation,
    String? bio,
    String currency = 'IDR',
    double? monthlyIncomeTarget,
    bool setActive = false,
  });

  Future<void> updateProfile({
    required String profileId,
    required String username,
    required String fullName,
    String? email,
    String? phone,
    String? avatarPath,
    String? occupation,
    String? bio,
    String currency = 'IDR',
    double? monthlyIncomeTarget,
  });

  Future<void> deleteProfile(String profileId);
  Future<void> setActiveProfile(String profileId);
  Future<void> addCategory({required String name, required String type, String iconName = 'category', String colorHex = '#D4F442'});
  Future<void> updateCategory({required String categoryId, required String name, required String iconName, required String colorHex});
  Future<void> deleteCategory(String categoryId);
  Future<void> clearProfileTransactions(String profileId);
  Future<Map<String, dynamic>> exportFullJsonBackup({ProfileEntry? activeProfile});
  Future<void> restoreJsonBackup(Map<String, dynamic> data);
  Stream<List<ReceivableEntry>> watchReceivables({String? profileId});
  Future<List<ReceivableEntry>> getReceivables({String? profileId});
  Future<List<TransactionEntry>> getTransactionsByIds(Iterable<String> ids, {String? profileId});
  Future<String> addSplitTransaction({
    required String walletId, required String categoryId, required double amount,
    required List<SplitShareDraft> shares, String? notes, DateTime? transactionDate, String? profileId,
  });
  Future<void> settleReceivable({required String receivableId, required String targetWalletId});
  Future<void> settleReceivableBarter({required String receivableId, String? categoryId, String? note});
  Future<void> deleteReceivable(String receivableId);
  Future<void> syncTransactionReceivables({required String transactionId, required double totalAmount, required List<SplitShareDraft> shares, String? note});
}
