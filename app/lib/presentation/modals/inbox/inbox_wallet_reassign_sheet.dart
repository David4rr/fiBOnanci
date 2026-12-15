import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../core/l10n/locale_notifier.dart';
import '../../../core/native_bridge/notification_bridge.dart';
import '../../../data/database/app_database.dart';
import '../../theme/app_colors.dart';
import '../../widgets/common/common_widgets.dart';

class InboxWalletReassignSheet extends StatefulWidget {
  final AppDatabase db;
  final String? currentWalletId;

  const InboxWalletReassignSheet({
    super.key,
    required this.db,
    this.currentWalletId,
  });

  static Future<WalletEntry?> show(BuildContext context, {required AppDatabase db, String? currentWalletId}) {
    return showModalBottomSheet<WalletEntry>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => InboxWalletReassignSheet(db: db, currentWalletId: currentWalletId),
    );
  }

  static Future<String?> reassignItem(BuildContext context, {required AppDatabase db, required Map<String, dynamic> item}) async {
    final currentWalletId = item['walletId'] as String?;
    final newWallet = await show(context, db: db, currentWalletId: currentWalletId);
    if (newWallet == null || newWallet.id == currentWalletId) return null;

    final txId = item['transactionId'] as String?;
    if (txId != null) {
      final tx = await (db.select(db.transactions)..where((t) => t.id.equals(txId))).getSingleOrNull();
      if (tx != null && !tx.isDeleted) {
        await db.updateTransactionWithWalletReassignment(
          txId: txId,
          newWalletId: newWallet.id,
          newAmount: tx.amount,
          newType: tx.type,
          newCategoryId: tx.categoryId,
          newDestinationWalletId: tx.destinationWalletId,
          newNotes: tx.notes, allowCrossProfileReassignment: true,
        );
      }
    }

    ProfileEntry? prof;
    if (newWallet.profileId != null) {
      prof = await (db.select(db.profiles)..where((t) => t.id.equals(newWallet.profileId!))).getSingleOrNull();
    }
    item['walletId'] = newWallet.id;
    item['walletName'] = newWallet.name;
    item['profileId'] = newWallet.profileId;
    item['profileName'] = prof?.fullName ?? prof?.username;
    NotificationInbox.updatePending(item);
    final l10n = context.mounted ? AppL10n.of(context) : null;
    final pName = prof?.fullName ?? prof?.username ?? (l10n?.inboxReassignMainAccount ?? 'Main Account');
    return l10n?.inboxReassignSuccess(pName, newWallet.name) ?? '$pName • ${newWallet.name}';
  }
  @override
  State<InboxWalletReassignSheet> createState() => _InboxWalletReassignSheetState();
}

class _InboxWalletReassignSheetState extends State<InboxWalletReassignSheet> {
  List<WalletEntry> _wallets = [];
  List<ProfileEntry> _profiles = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    final wallets = await (widget.db.select(widget.db.wallets)..where((t) => t.isDeleted.equals(false))).get();
    final profiles = await (widget.db.select(widget.db.profiles)..where((t) => t.isDeleted.equals(false))).get();
    if (mounted) {
      setState(() {
        _wallets = wallets;
        _profiles = profiles;
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.canvasBg,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        border: Border(top: BorderSide(color: AppColors.borderSubtle, width: 1)),
      ),
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 28),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const ModalGrabHandle(padding: EdgeInsets.only(bottom: 14)),
          Text(
            AppL10n.of(context).inboxReassignTitle,
            style: GoogleFonts.plusJakartaSans(
              fontSize: 17,
              fontWeight: FontWeight.w700,
              color: AppColors.textPrimary,
              letterSpacing: -0.3,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            AppL10n.of(context).inboxReassignSub,
            style: GoogleFonts.plusJakartaSans(fontSize: 12, color: AppColors.textMuted),
          ),
          const SizedBox(height: 16),
          if (_isLoading)
            const Center(child: Padding(padding: EdgeInsets.all(24), child: CircularProgressIndicator()))
          else
            ConstrainedBox(
              constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(context).height * 0.48),
              child: ListView.separated(
                shrinkWrap: true,
                itemCount: _wallets.length,
                separatorBuilder: (_, _) => const SizedBox(height: 8),
                itemBuilder: (context, index) {
                  final w = _wallets[index];
                  final isSelected = w.id == widget.currentWalletId;
                  final prof = _profiles.where((p) => p.id == w.profileId).firstOrNull;

                  return GestureDetector(
                    key: ValueKey('reassign_wallet_${w.id}'),
                    behavior: HitTestBehavior.opaque,
                    onTap: () => Navigator.of(context).pop(w),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                      decoration: BoxDecoration(
                        color: isSelected ? AppColors.neoChartreuse.withValues(alpha: 0.08) : AppColors.canvasCardSurface,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: isSelected ? AppColors.neoChartreuse.withValues(alpha: 0.4) : AppColors.borderSubtle,
                          width: 1.2,
                        ),
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 38,
                            height: 38,
                            decoration: BoxDecoration(
                              color: isSelected ? AppColors.neoChartreuse : AppColors.surfaceSubtle,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Icon(
                              Icons.account_balance_wallet_rounded,
                              size: 18,
                              color: isSelected ? Colors.black : AppColors.textMuted,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  w.name,
                                  style: GoogleFonts.plusJakartaSans(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.textPrimary,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  '${prof?.fullName ?? prof?.username ?? AppL10n.of(context).inboxReassignMainAccount} • ${w.accountNumber?.isNotEmpty == true ? w.accountNumber : w.type.toUpperCase()}',
                                  style: GoogleFonts.plusJakartaSans(
                                    fontSize: 11,
                                    color: isSelected ? AppColors.textAccent : AppColors.textMuted,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (isSelected)
                            const Icon(Icons.check_circle_rounded, color: AppColors.neoChartreuse, size: 20),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
        ],
      ),
    );
  }
}
