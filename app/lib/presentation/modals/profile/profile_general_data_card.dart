import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../core/formatters/app_currency.dart';
import '../../../core/l10n/locale_notifier.dart';
import '../../../data/database/app_database.dart';
import '../../theme/app_colors.dart';

class ProfileGeneralDataCard extends StatelessWidget {
  final ProfileEntry profile;
  final int walletCount;
  final int txCount;

  const ProfileGeneralDataCard({
    super.key,
    required this.profile,
    required this.walletCount,
    required this.txCount,
  });

  Widget _buildMetaItem(String label, String value) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: GoogleFonts.plusJakartaSans(
              fontSize: 10.5,
              color: AppColors.textMuted,
              fontWeight: FontWeight.w500,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
          const SizedBox(height: 3),
          Text(
            value,
            style: GoogleFonts.plusJakartaSans(
              fontSize: 13.5,
              fontWeight: FontWeight.w600,
              color: AppColors.textWhite,
              fontFeatures: const [FontFeature.tabularFigures()],
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ],
      );

  @override
  Widget build(BuildContext context) {
    final l10n = AppL10n.of(context);
    final hasIncome = profile.monthlyIncomeTarget != null && profile.monthlyIncomeTarget! > 0;
    final hasPhone = profile.phone?.isNotEmpty == true;
    final hasOcc = profile.occupation?.isNotEmpty == true;
    final hasBio = profile.bio?.isNotEmpty == true;

    final items = <(String, String)>[
      (l10n.profilePrimaryCurrency, profile.currency == 'IDR' ? 'IDR • Rupiah' : profile.currency),
      if (hasIncome)
        (l10n.profileIncomeTarget, AppCurrency.forCode(profile.currency).format(profile.monthlyIncomeTarget)),
      if (hasOcc) (l10n.profileOccupation, profile.occupation!),
      if (hasPhone) (l10n.profilePhone, profile.phone!),
    ];

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            l10n.profileDataHeader,
            style: GoogleFonts.plusJakartaSans(
              fontSize: 10.5,
              fontWeight: FontWeight.w700,
              color: AppColors.textSubtle,
              letterSpacing: 1.0,
            ),
          ),
          if (hasBio) ...[
            const SizedBox(height: 10),
            Text(
              profile.bio!,
              style: GoogleFonts.plusJakartaSans(
                fontSize: 12.5,
                color: AppColors.textPrimary,
                height: 1.45,
                fontWeight: FontWeight.w400,
              ),
            ),
          ],
          const SizedBox(height: 14),
          for (int i = 0; i < items.length; i += 2) ...[
            if (i > 0) const SizedBox(height: 16),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: _buildMetaItem(items[i].$1, items[i].$2)),
                const SizedBox(width: 20),
                Expanded(
                  child: i + 1 < items.length
                      ? _buildMetaItem(items[i + 1].$1, items[i + 1].$2)
                      : const SizedBox.shrink(),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
