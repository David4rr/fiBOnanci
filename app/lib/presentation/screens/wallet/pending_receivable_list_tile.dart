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

Future<void> copyReceivableWhatsAppReminder(BuildContext context, ReceivableEntry r) async {
  final l10n = AppL10n.of(context);
  final isEn = l10n.localeName.startsWith('en');
  final msg = SplitBillService.buildWhatsAppReminder(
    debtorName: r.debtorName,
    formattedAmount: AppCurrency.of(context).format(r.amount),
    description: r.note,
    localeCode: l10n.localeName,
  );
  await Clipboard.setData(ClipboardData(text: msg));
  if (!context.mounted) return;
  AppSnackBar.showSuccess(
    context,
    isEn ? 'WhatsApp reminder copied' : 'Teks WhatsApp disalin',
    message: msg,
  );
}

/// Flat cardless receivable row reused by [PendingReceivablesSection]
/// and the Dashboard Split Bill modal sheet.
class PendingReceivableListTile extends StatelessWidget {
  final ReceivableEntry receivable;
  final List<WalletEntry> wallets;
  final VoidCallback? onTap;

  const PendingReceivableListTile({
    super.key,
    required this.receivable,
    required this.wallets,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isEn = AppL10n.of(context).localeName.startsWith('en');
    final format = AppCurrency.of(context).format;
    final date = DateFormat('d MMM', isEn ? 'en_US' : 'id_ID').format(receivable.createdAt.toLocal());
    final note = (receivable.note ?? '').trim();
    final sub = note.isNotEmpty ? '$note • $date' : date;

    void handleTap() => onTap != null
        ? onTap!()
        : SettleReceivableSheet.show(context, receivable: receivable, wallets: wallets);

    return GestureDetector(
      key: Key('receivable_row_${receivable.id}'),
      behavior: HitTestBehavior.opaque,
      onTap: handleTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(receivable.debtorName, maxLines: 1, overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.plusJakartaSans(fontSize: 13.5, fontWeight: FontWeight.w600, color: AppColors.textWhite)),
                  const SizedBox(height: 2),
                  Text(sub, maxLines: 1, overflow: TextOverflow.ellipsis,
                      style: GoogleFonts.plusJakartaSans(fontSize: 11.5, color: AppColors.textMuted)),
                ],
              ),
            ),
            const SizedBox(width: 10),
            Text(format(receivable.amount),
                style: GoogleFonts.plusJakartaSans(fontSize: 13, fontWeight: FontWeight.w700, color: AppColors.textWhite, fontFeatures: const [FontFeature.tabularFigures()])),
            const SizedBox(width: 4),
            Material(
              color: Colors.transparent,
              child: InkWell(
                key: Key('receivable_wa_${receivable.id}'),
                borderRadius: BorderRadius.circular(999),
                onTap: () => copyReceivableWhatsAppReminder(context, receivable),
                child: SizedBox(width: 38, height: 38, child: Icon(Icons.copy_rounded, size: 17, color: AppColors.textMuted)),
              ),
            ),
            Material(
              color: Colors.transparent,
              child: InkWell(
                key: Key('receivable_settle_${receivable.id}'),
                borderRadius: BorderRadius.circular(999),
                onTap: handleTap,
                child: SizedBox(width: 38, height: 38, child: Icon(Icons.check_circle_outline_rounded, size: 19, color: AppColors.textAccent)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
