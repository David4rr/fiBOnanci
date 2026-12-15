import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../bloc/finance/finance_bloc.dart';
import '../../../core/l10n/locale_notifier.dart';
import '../../../core/notification_parser/bank_presets.dart';
import '../../../core/storage/notification_preferences_storage.dart';
import '../../theme/app_colors.dart';
import '../../widgets/transaction_modal.dart';

/// Collapsible minimalist list of financial-looking notifications that could not
/// be auto-logged (unlinked wallet or unrecognized format), with 1-tap manual entry.
class InboxUnmatchedSection extends StatefulWidget {
  final List<Map<String, dynamic>> items;

  const InboxUnmatchedSection({super.key, required this.items});

  @override
  State<InboxUnmatchedSection> createState() => _InboxUnmatchedSectionState();
}

class _InboxUnmatchedSectionState extends State<InboxUnmatchedSection> {
  bool _expanded = true;

  Future<void> _recordManually(BuildContext context, Map<String, dynamic> item) async {
    final FinanceBloc bloc;
    try {
      bloc = context.read<FinanceBloc>();
    } on ProviderNotFoundException {
      return;
    }
    final beforeCount = bloc.state.transactions.length;
    final title = (item['title'] ?? '').toString();
    final text = (item['text'] ?? '').toString();
    final draft = SmartTransactionParser.parse(
      rawText: '$title $text'.trim(),
      source: SmartInputSource.gallery,
      wallets: bloc.state.wallets,
      categories: bloc.state.categories,
    );
    await TransactionModal.show(context, initialDraft: draft);
    if (!context.mounted) return;
    final id = item['id'] as String?;
    if (id != null && bloc.state.transactions.length > beforeCount) {
      await NotificationPreferencesStorage.removeUnmatched(id);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (widget.items.isEmpty) return const SizedBox.shrink();
    final isEn = AppL10n.of(context).localeName.startsWith('en');

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        const SizedBox(height: 16),
        Row(
          children: [
            Expanded(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => setState(() => _expanded = !_expanded),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Flexible(
                      child: Text(
                        isEn ? 'NEEDS REVIEW (${widget.items.length})' : 'PERLU DITINJAU (${widget.items.length})',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: GoogleFonts.plusJakartaSans(
                          fontSize: 10.5, fontWeight: FontWeight.w700, letterSpacing: 0.9, color: AppColors.textSubtle,
                        ),
                      ),
                    ),
                    const SizedBox(width: 4),
                    Icon(
                      _expanded ? Icons.expand_less_rounded : Icons.expand_more_rounded,
                      size: 16,
                      color: AppColors.textSubtle,
                    ),
                  ],
                ),
              ),
            ),
            if (_expanded) ...[
              const SizedBox(width: 8),
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: NotificationPreferencesStorage.clearUnmatched,
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 2),
                  child: Text(
                    isEn ? 'Clear' : 'Bersihkan',
                    style: GoogleFonts.plusJakartaSans(fontSize: 11.5, fontWeight: FontWeight.w600, color: AppColors.textMuted),
                  ),
                ),
              ),
            ],
          ],
        ),
        if (_expanded) ...[
          const SizedBox(height: 6),
          for (var i = 0; i < widget.items.length; i++) ...[
            if (i > 0) Container(height: 0.5, color: AppColors.dividerSubtle),
            _buildRow(context, widget.items[i], isEn),
          ],
        ],
      ],
    );
  }

  Widget _buildRow(BuildContext context, Map<String, dynamic> item, bool isEn) {
    final pkg = (item['package'] ?? '').toString();
    final title = (item['title'] ?? '').toString();
    final text = (item['text'] ?? '').toString();
    final reason = (item['reason'] ?? '').toString();
    final id = (item['id'] ?? '').toString();
    final provider = findBankPresetByPackage(pkg)?.shortName ?? title.trim();
    final reasonLabel = reason == 'unmatched_wallet'
        ? (isEn ? 'Wallet not linked' : 'Rekening belum terhubung')
        : (isEn ? 'Format unrecognized' : 'Format belum dikenali');
    final heading = provider.isNotEmpty ? '$provider • $reasonLabel' : reasonLabel;

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 11),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  heading,
                  style: GoogleFonts.plusJakartaSans(fontSize: 11.5, fontWeight: FontWeight.w600, color: AppColors.textPrimary),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => NotificationPreferencesStorage.removeUnmatched(id),
                child: Padding(
                  padding: const EdgeInsets.only(left: 8),
                  child: Icon(Icons.close_rounded, size: 15, color: AppColors.textSubtle),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text(
            text.isNotEmpty ? text : title,
            style: GoogleFonts.plusJakartaSans(fontSize: 11.5, color: AppColors.textMuted, height: 1.35),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 6),
          GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => _recordManually(context, item),
            child: Text(
              isEn ? 'Record manually' : 'Catat manual',
              style: GoogleFonts.plusJakartaSans(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.textAccent),
            ),
          ),
        ],
      ),
    );
  }
}
