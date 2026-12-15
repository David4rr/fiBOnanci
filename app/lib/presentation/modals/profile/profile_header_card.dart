import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';

import '../../../bloc/finance/finance_bloc.dart';
import '../../../bloc/finance/finance_event.dart';
import '../../../core/formatters/app_currency.dart';
import '../../../data/database/app_database.dart';
import '../../theme/app_colors.dart';
import '../../widgets/folder_tab_card.dart';
import '../../widgets/profile_avatar.dart';
import '../edit_profile_modal.dart';
import 'profile_active_card_body.dart';
import 'profile_inactive_card_body.dart';
import 'profile_morphing_menu.dart';

export 'profile_active_card_body.dart';
export 'profile_card_carousel.dart';
export 'profile_delete_dialog.dart';
export 'profile_inactive_card_body.dart';
export 'profile_morphing_menu.dart';

class ProfileHeaderCard extends StatelessWidget {
  final ProfileEntry profile;
  final int totalProfiles;
  final int? walletCount, txCount;
  final VoidCallback? onEditProfile, onNewProfile, onHealthDetails, onFinancialReport, onSettings;

  const ProfileHeaderCard({
    super.key,
    required this.profile,
    required this.totalProfiles,
    this.walletCount,
    this.txCount,
    this.onEditProfile,
    this.onNewProfile,
    this.onHealthDetails,
    this.onFinancialReport,
    this.onSettings,
  });

  @override
  Widget build(BuildContext context) {
    final state = context.watch<FinanceBloc>().state;
    final isActive = profile.id == state.profile.id;
    final metrics = state.metrics;
    final healthScore = state.healthReport.overallScore;
    final wallets = walletCount ?? state.wallets.length;
    final txs = txCount ?? state.totalTransactionCount;
    final subs = state.subscriptions.length;
    final sym = state.profile.currency == 'IDR' ? '' : AppCurrency.symbolFor(state.profile.currency);
    final convertedBurn = AppCurrency.fromBaseIdr(metrics.safeToSpendDaily, state.profile.currency);
    final burnFormatted = '$sym${NumberFormat('#,###', 'id_ID').format(convertedBurn.round())}';
    final textScale = MediaQuery.textScalerOf(context).scale(1.0).clamp(1.0, 1.25);

    const clipper = FolderTabClipper(tabWidthFactor: 0.58, cornerRadius: 24.0, stepDepth: 18.0);
    return LayoutBuilder(
      builder: (context, constraints) {
        final w = constraints.maxWidth;
        final tabW = w * 0.58;
        final dotCenterX = (tabW + 24.0) + ((w - 24.0) - (tabW + 24.0)) * 0.44;
        final rightOffset = (w - dotCenterX - 22.0).clamp(16.0, w);
        return Stack(
          children: [
            Padding(
              padding: const EdgeInsets.only(top: 14),
              child: CustomPaint(
                foregroundPainter: FolderTabBorderPainter(
                  clipper: clipper,
                  borderColor: AppColors.canvasBorder,
                  borderWidth: 1.2,
                ),
                child: ClipPath(
                  clipper: clipper,
                  child: Container(
                    decoration: BoxDecoration(
                      color: AppColors.canvasCardSurface,
                    ),
                    padding: const EdgeInsets.fromLTRB(16, 24, 16, 12),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            GestureDetector(
                              onTap: onEditProfile ?? () => EditProfileModal.show(context, profile: profile),
                              child: Hero(
                                tag: 'profile_avatar_hero_${profile.id}',
                                createRectTween: (begin, end) => RectTween(begin: begin, end: end),
                                flightShuttleBuilder: profileAvatarFlightShuttle,
                                child: Material(
                                  type: MaterialType.transparency,
                                  child: ProfileAvatar(
                                    avatarPath: profile.avatarPath,
                                    name: profile.username,
                                    size: 58,
                                    iconSize: 28,
                                    border: Border.all(color: AppColors.borderSubtle, width: 1.5),
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Text(
                                    profile.fullName,
                                    style: GoogleFonts.plusJakartaSans(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.textWhite,
                                      letterSpacing: -0.4,
                                    ),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                  if (profile.email?.isNotEmpty == true) ...[
                                    const SizedBox(height: 1),
                                    Text(profile.email!, style: GoogleFonts.plusJakartaSans(fontSize: 12, color: AppColors.textMuted, fontWeight: FontWeight.w500), overflow: TextOverflow.ellipsis),
                                  ],
                                  const SizedBox(height: 1),
                                  Text('@${profile.username}', style: GoogleFonts.plusJakartaSans(fontSize: 12, color: AppColors.textMuted, fontWeight: FontWeight.w500), overflow: TextOverflow.ellipsis),
                                ],
                              ),
                            ),
                          ],
                        ),
                        SizedBox(
                          height: 168.0 * textScale,
                          child: AnimatedSwitcher(
                            duration: const Duration(milliseconds: 250),
                            switchInCurve: Curves.easeOutCubic,
                            switchOutCurve: Curves.easeInCubic,
                            child: isActive
                                ? ProfileActiveCardBody(
                                    key: const ValueKey('profile_active_body'),
                                    metrics: metrics,
                                    healthReport: state.healthReport,
                                    wallets: wallets,
                                    txs: txs,
                                    subs: subs,
                                    burnFormatted: burnFormatted,
                                    healthScore: healthScore,
                                    onHealthDetails: onHealthDetails,
                                  )
                                : ProfileInactiveCardBody(
                                    key: const ValueKey('profile_inactive_body'),
                                    profile: profile,
                                    onActivate: () => context.read<FinanceBloc>().add(SetActiveProfileEvent(profile.id)),
                                  ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            Positioned(
              top: 5,
              right: rightOffset,
              child: ProfileMorphingMenu(
                profile: profile,
                totalProfiles: totalProfiles,
                onEditProfile: onEditProfile,
                onNewProfile: onNewProfile,
                onHealthDetails: onHealthDetails,
                onFinancialReport: onFinancialReport,
                onSettings: onSettings,
              ),
            ),
          ],
        );
      },
    );
  }
}
