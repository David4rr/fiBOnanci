import 'dart:io';

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';

import '../../../data/database/app_database.dart';
import '../../../core/l10n/locale_notifier.dart';
import '../../modals/pocket_detail_modal.dart';
import '../../widgets/bento_folder_card.dart';
import '../../widgets/pocket_stock_chart_card.dart';
import '../../widgets/pocket_card_theme.dart';
import '../../widgets/common/common_widgets.dart';

class WalletPocketsView extends StatelessWidget {
  final List<PocketEntry> pockets;
  final double totalPocketsAmount;
  final List<TransactionEntry> transactions;
  final NumberFormat currencyFormatter;

  const WalletPocketsView({
    super.key,
    required this.pockets,
    required this.totalPocketsAmount,
    required this.transactions,
    required this.currencyFormatter,
  });

  @override
  Widget build(BuildContext context) {
    final l10n = AppL10n.of(context);
    if (pockets.isEmpty) {
      return SliverFillRemaining(
        hasScrollBody: false,
        child: Center(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 0, 24, 80),
            child: CardlessEmptyView(
              icon: Icons.savings_outlined,
              title: l10n.pocketsEmptyTitle,
              description: l10n.pocketsEmptyDesc,
              hint: l10n.pocketsEmptyHint,
            ),
          ),
        ),
      );
    }

    return SliverMainAxisGroup(
      slivers: [
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
            child: PocketStockChartCard(
              currentTotal: totalPocketsAmount,
              pocketsCount: pockets.length,
              transactions: transactions,
            ),
          ),
        ),
        SliverPadding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 32),
          sliver: SliverGrid(
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              crossAxisSpacing: 14,
              mainAxisSpacing: 14,
              mainAxisExtent: 148,
            ),
            delegate: SliverChildBuilderDelegate(
              (context, index) {
                final pocket = pockets[index];
                final config = PocketCardThemeConfig.resolve(pocket, index, allPockets: pockets);
                final target = pocket.targetAmount;
                final current = pocket.currentAmount;

                return Hero(
                  tag: 'pocket_card_${pocket.id}',
                  flightShuttleBuilder: (flightContext, animation, flightDirection, fromHeroContext, toHeroContext) {
                    final Hero toHero = toHeroContext.widget as Hero;
                    return Material(
                      color: Colors.transparent,
                      child: SingleChildScrollView(physics: const NeverScrollableScrollPhysics(), child: toHero.child),
                    );
                  },
                  child: Material(
                    color: Colors.transparent,
                    child: BentoFolderCard(
                      backgroundColor: config.backgroundColor,
                      gradient: null,
                      textColor: config.primaryTextColor,
                      subtitleColor: config.secondaryTextColor,
                      iconColor: config.iconColor,
                      iconBgColor: config.iconBgColor,
                      height: 148,
                      iconData: getPocketIcon(pocket.type),
                      icon: _buildPocketAvatar(pocket, config),
                      trailingIcon: _buildAutoSweepBadge(context, pocket, config),
                      title: currencyFormatter.format(current),
                      subtitleWidget: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            pocket.name,
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                              color: config.secondaryTextColor,
                              letterSpacing: -0.2,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          const SizedBox(height: 3),
                          Text(
                            target != null && target > 0 ? 'Target ${currencyFormatter.format(target)}' : 'Tanpa target',
                            style: GoogleFonts.plusJakartaSans(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w600,
                              color: config.tertiaryTextColor,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                      onTap: () => PocketDetailModal.show(context, pocket: pocket),
                    ),
                  ),
                );
              },
              childCount: pockets.length,
            ),
          ),
        ),
      ],
    );
  }

  Widget? _buildPocketAvatar(PocketEntry pocket, PocketCardThemeConfig config) {
    final path = pocket.imagePath;
    if (pocket.type != 'goal' || path == null || path.isEmpty) return null;
    return ClipOval(
      child: Image.file(
        File(path),
        width: 34,
        height: 34,
        fit: BoxFit.cover,
        errorBuilder: (_, _, _) => Icon(getPocketIcon(pocket.type), color: config.iconColor, size: 18),
      ),
    );
  }

  Widget? _buildAutoSweepBadge(
    BuildContext context,
    PocketEntry pocket,
    PocketCardThemeConfig config,
  ) {
    if (!pocket.autoSweepSurplus) return null;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: config.iconBgColor,
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.auto_awesome_rounded, size: 10, color: config.primaryTextColor),
          const SizedBox(width: 3),
          Text(
            AppL10n.of(context).pocketAutoSweepBadge,
            style: GoogleFonts.plusJakartaSans(
              fontSize: 9.5,
              fontWeight: FontWeight.w700,
              color: config.primaryTextColor,
            ),
          ),
        ],
      ),
    );
  }
}
