import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../core/formatters/app_currency.dart';
import '../../../core/l10n/locale_notifier.dart';
import '../../../data/database/app_database.dart';
import '../../../domain/services/split_bill_service.dart';
import '../../theme/app_colors.dart';
import 'pending_receivable_list_tile.dart';

export 'pending_receivable_list_tile.dart';

class PendingReceivablesSection extends StatefulWidget {
  final List<ReceivableEntry> receivables;
  final List<WalletEntry> wallets;
  final EdgeInsetsGeometry padding;
  final bool initiallyExpanded;

  const PendingReceivablesSection({
    super.key,
    required this.receivables,
    required this.wallets,
    this.padding = const EdgeInsets.fromLTRB(24, 22, 24, 4),
    this.initiallyExpanded = false,
  });

  @override
  State<PendingReceivablesSection> createState() => _PendingReceivablesSectionState();
}

class _PendingReceivablesSectionState extends State<PendingReceivablesSection> {
  late bool _expanded = widget.initiallyExpanded;

  @override
  Widget build(BuildContext context) {
    final pending = widget.receivables.where((r) => !r.isDeleted && !r.isSettled).toList();
    if (pending.isEmpty) return const SizedBox.shrink();

    final isEn = AppL10n.of(context).localeName.startsWith('en');
    final fmt = AppCurrency.of(context);
    final total = SplitBillService.totalPendingReceivables(pending);
    final countText = isEn ? '${pending.length} pending' : '${pending.length} orang';

    return Padding(
      padding: widget.padding,
      child: Container(
        decoration: BoxDecoration(
          color: AppColors.canvasCardSurface,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: AppColors.canvasBorder),
        ),
        clipBehavior: Clip.antiAlias,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Material(
              color: Colors.transparent,
              child: InkWell(
                key: const Key('pending_receivables_toggle'),
                onTap: () { HapticFeedback.selectionClick(); setState(() => _expanded = !_expanded); },
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              isEn ? 'PENDING SPLIT BILLS' : 'PIUTANG BELUM LUNAS',
                              style: GoogleFonts.plusJakartaSans(fontSize: 10.5, fontWeight: FontWeight.w700, color: AppColors.textSubtle, letterSpacing: 1.0),
                            ),
                            const SizedBox(height: 2),
                            Text(countText, style: GoogleFonts.plusJakartaSans(fontSize: 11.5, color: AppColors.textMuted)),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        fmt.format(total),
                        style: GoogleFonts.plusJakartaSans(fontSize: 13.5, fontWeight: FontWeight.w700, color: AppColors.textAccent, fontFeatures: const [FontFeature.tabularFigures()]),
                      ),
                      const SizedBox(width: 6),
                      AnimatedRotation(
                        turns: _expanded ? 0.5 : 0.0,
                        duration: const Duration(milliseconds: 220),
                        curve: Curves.easeOutCubic,
                        child: Icon(Icons.keyboard_arrow_down_rounded, size: 20, color: AppColors.textMuted),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            AnimatedSize(
              duration: const Duration(milliseconds: 220),
              curve: Curves.easeOutCubic,
              alignment: Alignment.topCenter,
              child: !_expanded
                  ? const SizedBox.shrink()
                  : Column(
                      children: [
                        Divider(height: 1, color: AppColors.dividerSubtle),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                          child: Column(
                            children: [
                              for (final r in pending)
                                PendingReceivableListTile(receivable: r, wallets: widget.wallets),
                            ],
                          ),
                        ),
                      ],
                    ),
            ),
          ],
        ),
      ),
    );
  }
}
