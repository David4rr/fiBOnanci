import 'package:flutter/material.dart';

import '../../../core/notification_parser/bank_presets.dart';
import '../../../core/notification_parser/gmail_bank_detector.dart';
import '../../../core/notification_parser/notification_parser.dart';
import '../../theme/app_colors.dart';
import 'inbox_notification_card.dart';
import 'spring_swipeable_card.dart';

/// Displays pending auto-logged or draft notification cards as an unstacked vertical
/// list so every card can be scrolled, edited, reassigned, or swiped in any order.
class InboxStackedDeck extends StatelessWidget {
  final List<Map<String, dynamic>> items;
  final ValueChanged<Map<String, dynamic>> onConfirm;
  final ValueChanged<Map<String, dynamic>> onReject;
  final ValueChanged<Map<String, dynamic>>? onReassign;
  final ValueChanged<Map<String, dynamic>>? onEdit;

  const InboxStackedDeck({
    super.key,
    required this.items,
    required this.onConfirm,
    required this.onReject,
    this.onReassign,
    this.onEdit,
  });

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) return const SizedBox.shrink();
    return ListView.separated(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      padding: const EdgeInsets.only(bottom: 12),
      itemCount: items.length,
      separatorBuilder: (_, _) => const SizedBox(height: 12),
      itemBuilder: (context, index) => _buildSwipeableItem(items[index], index),
    );
  }

  Widget _buildSwipeableItem(Map<String, dynamic> item, int index) {
    final pkg = (item['package'] ?? '').toString();
    final title = (item['title'] ?? '').toString();
    final text = (item['text'] ?? '').toString();
    final cardAccent = _resolveAccentColor(item, pkg, title);
    final stableKey = item['transactionId'] ?? item['queueId'] ?? '${pkg}_${item['timestamp']}_${identityHashCode(item)}';

    return SpringSwipeableCard(
      key: ValueKey(stableKey),
      accentColor: cardAccent,
      onConfirmed: () => onConfirm(item),
      onRejected: () => onReject(item),
      child: _buildCardContent(item, index, pkg, title, text),
    );
  }

  Widget _buildCardContent(
    Map<String, dynamic> item,
    int index,
    String pkg,
    String title,
    String text,
  ) {
    final hasStoredMeta = item['amount'] is num && item['type'] is String;
    final parsed = hasStoredMeta ? null : NotificationParser.parse(packageName: pkg, title: title, body: text);
    final amount = (item['amount'] as num?)?.toDouble() ?? parsed?.amount ?? 0.0;
    final type = (item['type'] as String?) ?? parsed?.type ?? 'expense';
    final counterparty = (item['counterparty'] as String?) ?? parsed?.counterparty ?? '';
    final preset = _resolvePreset(pkg, title, text);

    return InboxNotificationCard(
      bankLabel: preset?.shortName ?? title.trim(),
      type: type,
      amount: amount,
      counterparty: counterparty,
      walletName: item['walletName'] as String?,
      profileName: item['profileName'] as String?,
      onSwitchWallet: onReassign != null ? () => onReassign!(item) : null,
      onEdit: onEdit != null ? () => onEdit!(item) : null,
      text: text,
      cardAccent: _resolveAccentColor(item, pkg, title, type, preset),
      currentIndex: index,
      totalCount: items.length,
      isTopCard: true,
      isDraft: item['isDraft'] == true,
    );
  }

  BankAppPreset? _resolvePreset(String pkg, String title, String text) {
    final direct = findBankPresetByPackage(pkg);
    if (direct != null) return direct;
    if (GmailBankDetector.isGmailPackage(pkg)) {
      final key = GmailBankDetector.detectProviderKey(title, text);
      if (key != null) return findBankPresetByQuery(key);
    }
    return null;
  }

  Color _resolveAccentColor(
    Map<String, dynamic> item,
    String pkg,
    String title, [
    String? typeHint,
    BankAppPreset? presetHint,
  ]) {
    final type = (item['type'] as String?) ?? typeHint ?? 'expense';
    if (type == 'income') return AppColors.neoMint;
    if (type == 'transfer') return AppColors.textAccent;
    final preset = presetHint ?? _resolvePreset(pkg, title, (item['text'] ?? '').toString());
    if (preset != null) {
      final hex = preset.colorHex.replaceFirst('#', '');
      final parsed = int.tryParse(hex.length == 6 ? 'FF$hex' : hex, radix: 16);
      if (parsed != null) return Color(parsed);
    }
    return AppColors.neoCoral;
  }
}
