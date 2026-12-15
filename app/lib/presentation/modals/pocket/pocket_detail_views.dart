import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';

import '../../../core/l10n/locale_notifier.dart';
import '../../../data/database/app_database.dart';
import '../../../l10n/app_localizations.dart';
import '../../theme/app_colors.dart';
import '../../widgets/bento_folder_card.dart';
import '../../widgets/pocket_card_theme.dart';
import '../../widgets/pocket_cashflow_chart.dart';
export 'pocket_delete_dialog.dart';
export 'pocket_detail_actions.dart';

IconData getPocketIcon(String type) => switch (type) {
  'savings' => Icons.savings_outlined,
  'retirement' => Icons.elderly_outlined,
  'emergency' => Icons.shield_outlined,
  'goal' => Icons.flag_outlined,
  _ => throw ArgumentError.value(type, 'type', 'Tipe kantong tidak valid.'),
};

String getPocketTypeLabel(String type, AppLocalizations l10n) => switch (type) {
  'savings' => l10n.pocketTypeSavings,
  'retirement' => l10n.pocketTypeRetirement,
  'emergency' => l10n.pocketTypeEmergency,
  'goal' => l10n.pocketTypeGoal,
  _ => throw ArgumentError.value(type, 'type', 'Tipe kantong tidak valid.'),
};

class PocketDetailHeader extends StatelessWidget {
  final PocketEntry pocket;
  final PocketCardThemeConfig? themeConfig;
  final NumberFormat currencyFormatter;
  final List<TransactionEntry> transactions;

  const PocketDetailHeader({
    super.key,
    required this.pocket,
    this.themeConfig,
    required this.currencyFormatter,
    this.transactions = const [],
  });

  @override
  Widget build(BuildContext context) {
    final config = themeConfig ?? PocketCardThemeConfig.resolve(pocket, 0);
    final double? target = pocket.targetAmount;
    final latestCurrent = pocket.currentAmount.isFinite && pocket.currentAmount > 0 ? pocket.currentAmount : 0.0;
    final hasTarget = target != null && target.isFinite && target > 0;
    final latestProgress = hasTarget ? (latestCurrent / target).clamp(0.0, 1.0) : null;

    final isNeoPastel = config.backgroundColor == AppColors.neoCoral ||
        config.backgroundColor == AppColors.neoChartreuse ||
        config.backgroundColor == AppColors.neoMint ||
        config.backgroundColor == AppColors.neoCyan;
    final isDark = isNeoPastel
        ? false
        : ThemeData.estimateBrightnessForColor(config.backgroundColor) == Brightness.dark;
    final textScale = MediaQuery.textScalerOf(context).scale(1.0).clamp(1.0, 1.4);
    final cardHeight = (172.0 * textScale).clamp(172.0, 216.0);

    final percentageLabel = hasTarget
        ? Text(
            '${(latestProgress! * 100).toStringAsFixed(0)}%',
            style: GoogleFonts.plusJakartaSans(
              fontSize: 11.5,
              fontWeight: FontWeight.w800,
              color: config.secondaryTextColor,
            ),
          )
        : null;

    final subtitleWidget = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          pocket.name,
          style: GoogleFonts.plusJakartaSans(fontSize: 14, fontWeight: FontWeight.w700, color: config.secondaryTextColor, letterSpacing: -0.2),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
        const SizedBox(height: 2),
        Text(
          hasTarget ? 'Target: ${currencyFormatter.format(target)}' : AppL10n.of(context).pocketTotalSaved,
          style: GoogleFonts.plusJakartaSans(fontSize: 11, fontWeight: FontWeight.w600, color: config.tertiaryTextColor),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
        ),
      ],
    );

    Widget buildCard({required bool includeChart}) {
      return BentoFolderCard(
        backgroundColor: config.backgroundColor,
        gradient: null,
        textColor: config.primaryTextColor,
        subtitleColor: config.secondaryTextColor,
        iconColor: config.iconColor,
        iconBgColor: config.iconBgColor,
        height: cardHeight,
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 14),
        iconData: getPocketIcon(pocket.type),
        trailingIcon: percentageLabel,
        title: currencyFormatter.format(latestCurrent),
        subtitleWidget: subtitleWidget,
        progress: latestProgress,
        rightWidget: includeChart
            ? PocketCashflowChart(
                pocket: pocket,
                transactions: transactions,
                isDark: isDark,
                primaryColor: config.primaryTextColor,
                secondaryColor: config.secondaryTextColor,
                accentColor: config.iconBgColor,
                currencyFormatter: currencyFormatter,
              )
            : null,
      );
    }

    return Hero(
      tag: 'pocket_card_${pocket.id}',
      flightShuttleBuilder: (flightContext, animation, flightDirection, fromHeroContext, toHeroContext) {
        return Material(
          color: Colors.transparent,
          child: SingleChildScrollView(
            physics: const NeverScrollableScrollPhysics(),
            child: buildCard(includeChart: false),
          ),
        );
      },
      child: Material(
        color: Colors.transparent,
        child: buildCard(includeChart: true),
      ),
    );
  }
}
