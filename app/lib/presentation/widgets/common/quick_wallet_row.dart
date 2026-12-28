import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../data/database/app_database.dart';
import '../../theme/app_colors.dart';

/// Orders wallets by recency/frequency in [recentTransactions], optionally pinning
/// [selectedWalletId] first so Edit views never hide the active account.
List<WalletEntry> sortWalletsByRecency(
  List<WalletEntry> wallets,
  List<TransactionEntry> recentTransactions, {
  String? selectedWalletId,
  bool pinSelectedFirst = false,
}) {
  final lastUsed = <String, DateTime>{};
  for (final tx in recentTransactions) {
    if (tx.isDeleted) continue;
    final prev = lastUsed[tx.walletId];
    if (prev == null || tx.transactionDate.isAfter(prev)) {
      lastUsed[tx.walletId] = tx.transactionDate;
    }
  }
  final copy = [...wallets];
  copy.sort((a, b) {
    if (pinSelectedFirst && selectedWalletId != null) {
      if (a.id == selectedWalletId && b.id != selectedWalletId) return -1;
      if (b.id == selectedWalletId && a.id != selectedWalletId) return 1;
    }
    final ta = lastUsed[a.id];
    final tb = lastUsed[b.id];
    if (ta != null && tb != null) return tb.compareTo(ta);
    if (ta != null) return -1;
    if (tb != null) return 1;
    return 0;
  });
  return copy;
}

String _formatCompactBalance(double balance, {bool useComma = true}) {
  final safe = balance.isFinite ? balance : 0.0;
  final abs = safe.abs();
  final sign = safe < 0 ? '-' : '';
  String fmt(double n, String unit) {
    final s = n >= 10 || (n - n.round()).abs() < 0.05 ? n.round().toString() : n.toStringAsFixed(1);
    return '$sign${useComma ? s.replaceAll('.', ',') : s}$unit';
  }
  if (abs >= 1e9) return fmt(abs / 1e9, 'M');
  if (abs >= 1e6) return fmt(abs / 1e6, 'jt');
  if (abs >= 1e3) return fmt(abs / 1e3, 'rb');
  return '$sign${abs.round()}';
}

/// Minimalist horizontal 1-tap wallet selector: only the active account gets a
/// solid pill with its compact balance; siblings stay clean dot+text on canvas.
class QuickWalletRow extends StatelessWidget {
  final List<WalletEntry> wallets;
  final String? selectedWalletId;
  final ValueChanged<String> onSelected;
  final String? label;
  final String? trailingHint;
  final String? trailingBadgeText;
  final Color? activeBackgroundColor;

  const QuickWalletRow({
    super.key,
    required this.wallets,
    required this.selectedWalletId,
    required this.onSelected,
    this.label,
    this.trailingHint,
    this.trailingBadgeText,
    this.activeBackgroundColor,
  });

  Color _parseColor(String hex) {
    final v = int.tryParse('FF${hex.replaceAll('#', '').trim()}', radix: 16);
    return v != null ? Color(v) : AppColors.neoCyan;
  }

  @override
  Widget build(BuildContext context) {
    final useComma = Localizations.localeOf(context).languageCode == 'id';
    final isDark = AppColors.isDark;
    final defaultBg = isDark ? AppColors.neoChartreuse : AppColors.textPrimary;
    final pillBg = activeBackgroundColor ?? defaultBg;
    final brightBg = pillBg.computeLuminance() > 0.45;
    final pillInk = brightBg ? const Color(0xFF0B0D10) : Colors.white;
    final pillSub = brightBg ? const Color(0xFF283010) : const Color(0xFFC7D2C1);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        if (label != null || trailingHint != null) ...[
          Row(
            children: [
              if (label != null)
                Expanded(
                  child: Text(label!, maxLines: 1, overflow: TextOverflow.ellipsis, style: GoogleFonts.plusJakartaSans(fontSize: 10.5, fontWeight: FontWeight.w600, color: AppColors.textMuted)),
                ),
              if (trailingHint != null)
                Text(trailingHint!, style: GoogleFonts.plusJakartaSans(fontSize: 9.8, fontWeight: FontWeight.w500, color: AppColors.textSubtle)),
            ],
          ),
          const SizedBox(height: 8),
        ],
        SizedBox(
          height: 36,
          child: wallets.isEmpty
              ? Align(
                  alignment: Alignment.centerLeft,
                  child: Text('—', style: GoogleFonts.plusJakartaSans(fontSize: 12, color: AppColors.textSubtle)),
                )
              : ListView.separated(
                  scrollDirection: Axis.horizontal,
                  physics: const BouncingScrollPhysics(),
                  itemCount: wallets.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 14),
                  itemBuilder: (_, i) {
                    final w = wallets[i];
                    final isSelected = w.id == selectedWalletId;
                    final dotColor = _parseColor(w.colorHex);
                    return GestureDetector(
                      key: Key('tx_wallet_option_${w.id}'),
                      behavior: HitTestBehavior.opaque,
                      onTap: () {
                        HapticFeedback.selectionClick();
                        onSelected(w.id);
                      },
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 180),
                        curve: Curves.easeOutCubic,
                        padding: EdgeInsets.symmetric(horizontal: isSelected ? 12 : 2, vertical: 6),
                        decoration: BoxDecoration(
                          color: isSelected ? pillBg : Colors.transparent,
                          borderRadius: BorderRadius.circular(18),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Container(
                              width: 8,
                              height: 8,
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: (isSelected && activeBackgroundColor == null && isDark) ? pillInk : dotColor,
                              ),
                            ),
                            const SizedBox(width: 6),
                            Text(
                              w.name,
                              style: GoogleFonts.plusJakartaSans(
                                fontSize: 12,
                                fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                                color: isSelected ? pillInk : AppColors.textMuted,
                              ),
                            ),
                            if (isSelected) ...[
                              const SizedBox(width: 5),
                              Text(
                                _formatCompactBalance(w.balance, useComma: useComma),
                                style: GoogleFonts.plusJakartaSans(
                                  fontSize: 10.2,
                                  fontWeight: FontWeight.w500,
                                  color: pillSub,
                                  fontFeatures: const [FontFeature.tabularFigures()],
                                ),
                              ),
                            ],
                            if (trailingBadgeText != null && isSelected) ...[
                              const SizedBox(width: 5),
                              Text(trailingBadgeText!, style: GoogleFonts.plusJakartaSans(fontSize: 10, fontWeight: FontWeight.w600, color: pillSub)),
                            ],
                          ],
                        ),
                      ),
                    );
                  },
                ),
        ),
      ],
    );
  }
}
