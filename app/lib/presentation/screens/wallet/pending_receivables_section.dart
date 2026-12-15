import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';

import '../../../core/formatters/app_currency.dart';
import '../../../core/l10n/locale_notifier.dart';
import '../../../data/database/app_database.dart';
import '../../../domain/services/split_bill_service.dart';
import '../../modals/settle_receivable_sheet.dart';
import '../../theme/app_colors.dart';
import '../../widgets/common/common_widgets.dart';

class PendingReceivablesSection extends StatelessWidget {
  final List<ReceivableEntry> receivables;
  final List<WalletEntry> wallets;
  final EdgeInsetsGeometry padding;

  const PendingReceivablesSection({
    super.key,
    required this.receivables,
    required this.wallets,
    this.padding = const EdgeInsets.fromLTRB(24, 22, 24, 4),
  });

  Future<void> _copyWa(BuildContext context, ReceivableEntry r) async {
    final isEn = AppL10n.of(context).localeName.startsWith('en');
    final msg = SplitBillService.buildWhatsAppReminder(
      debtorName: r.debtorName,
      formattedAmount: AppCurrency.of(context).format(r.amount),
      description: r.note,
      localeCode: AppL10n.of(context).localeName,
    );
    await Clipboard.setData(ClipboardData(text: msg));
    if (!context.mounted) return;
    AppSnackBar.showSuccess(
      context,
      isEn ? 'WhatsApp reminder copied' : 'Teks WhatsApp disalin',
      message: msg,
    );
  }

  @override
  Widget build(BuildContext context) {
    final pending = receivables.where((r) => !r.isDeleted && !r.isSettled).toList();
    if (pending.isEmpty) return const SizedBox.shrink();

    final isEn = AppL10n.of(context).localeName.startsWith('en');
    final fmt = AppCurrency.of(context);
    final total = SplitBillService.totalPendingReceivables(pending);

    return Padding(
      padding: padding,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  isEn ? 'PENDING SPLIT BILLS' : 'PIUTANG BELUM LUNAS',
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textSubtle,
                    letterSpacing: 1.0,
                  ),
                ),
              ),
              Text(
                fmt.format(total),
                style: GoogleFonts.plusJakartaSans(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textAccent,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          for (final r in pending)
            GestureDetector(
              key: Key('receivable_row_${r.id}'),
              behavior: HitTestBehavior.opaque,
              onTap: () => SettleReceivableSheet.show(context, receivable: r, wallets: wallets),
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 10),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            r.debtorName,
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w600,
                              color: AppColors.textWhite,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 2),
                          Text(
                            _subtitle(r, isEn),
                            style: GoogleFonts.plusJakartaSans(fontSize: 11.5, color: AppColors.textMuted),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 10),
                    Text(
                      fmt.format(r.amount),
                      style: GoogleFonts.plusJakartaSans(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textWhite,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                    const SizedBox(width: 4),
                    Material(
                      color: Colors.transparent,
                      child: InkWell(
                        key: Key('receivable_wa_${r.id}'),
                        borderRadius: BorderRadius.circular(999),
                        onTap: () => _copyWa(context, r),
                        child: SizedBox(width: 38, height: 38, child: Icon(Icons.copy_rounded, size: 17, color: AppColors.textMuted)),
                      ),
                    ),
                    Material(
                      color: Colors.transparent,
                      child: InkWell(
                        key: Key('receivable_settle_${r.id}'),
                        borderRadius: BorderRadius.circular(999),
                        onTap: () => SettleReceivableSheet.show(context, receivable: r, wallets: wallets),
                        child: SizedBox(width: 38, height: 38, child: Icon(Icons.check_circle_outline_rounded, size: 19, color: AppColors.textAccent)),
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  String _subtitle(ReceivableEntry r, bool isEn) {
    final date = DateFormat('d MMM', isEn ? 'en_US' : 'id_ID').format(r.createdAt.toLocal());
    final note = (r.note ?? '').trim();
    return note.isNotEmpty ? '$note • $date' : date;
  }
}
