import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:intl/intl.dart';

import '../../../data/database/app_database.dart';
import '../../../core/l10n/locale_notifier.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_typography.dart';
import '../../widgets/common/common_widgets.dart';
class WalletDetailAppBar extends StatelessWidget {
  final WalletEntry wallet;
  final double headerBalanceOpacity;
  final ValueListenable<double>? headerOpacityListenable;
  final NumberFormat currencyFormatter;
  final VoidCallback? onDismiss;
  final bool isEditing;
  final VoidCallback? onReturnToDetails;
  final String? customTitle;
  final String? customSubtitle;

  const WalletDetailAppBar({
    super.key,
    required this.wallet,
    this.headerBalanceOpacity = 0.0,
    this.headerOpacityListenable,
    required this.currencyFormatter,
    this.onDismiss,
    this.isEditing = false,
    this.onReturnToDetails,
    this.customTitle,
    this.customSubtitle,
  });
  @override
  Widget build(BuildContext context) {
    final l10n = AppL10n.of(context);
    final title = customTitle ?? (isEditing
        ? l10n.walletBalanceAdjustTitle(wallet.name)
        : l10n.walletDetailTitle);
    final subtitle = customSubtitle ?? (isEditing
        ? l10n.walletBalanceAdjustSubtitle
        : l10n.walletDetailSubtitle);
    final closeIcon = isEditing
        ? Icons.keyboard_arrow_left_rounded
        : Icons.keyboard_arrow_down_rounded;
    final onClose = isEditing
        ? (onReturnToDetails ?? onDismiss ?? () => Navigator.of(context).pop())
        : (onDismiss ?? () => Navigator.of(context).pop());

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          height: 28,
          child: AnimatedOpacity(
            opacity: !isEditing ? 1.0 : 0.0,
            duration: SmoothPageView.defaultDuration,
            curve: SmoothPageView.defaultCurve,
            child: const Center(child: ModalGrabHandle(padding: EdgeInsets.zero)),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 10),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Builder(builder: (_) {
                  final activeKey = ValueKey('$title|$subtitle');
                  return AnimatedSwitcher(
                    duration: const Duration(milliseconds: 360),
                    transitionBuilder: (child, anim) => SmoothPageView.headerTitleMorph(child, anim, activeKey),
                    layoutBuilder: (currentChild, previousChildren) => Stack(
                      alignment: Alignment.topLeft,
                      children: [...previousChildren, ?currentChild],
                    ),
                    child: Column(
                      key: activeKey,
                      crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title, style: AppTypography.modalTitle, maxLines: 1, overflow: TextOverflow.ellipsis),
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            subtitle,
                            style: AppTypography.modalSubtitle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        if (!isEditing)
                          ValueListenableBuilder<double>(
                            valueListenable: headerOpacityListenable ?? AlwaysStoppedAnimation<double>(headerBalanceOpacity),
                            builder: (context, opacity, _) {
                              if (opacity <= 0.1) return const SizedBox.shrink();
                              return Padding(
                                padding: const EdgeInsets.only(left: 8),
                                child: Opacity(
                                  opacity: opacity,
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                                    decoration: BoxDecoration(
                                      color: AppColors.canvasCardSurface.withValues(alpha: 0.92),
                                      borderRadius: BorderRadius.circular(6),
                                      border: Border.all(
                                        color: AppColors.canvasBorder,
                                        width: 0.8,
                                      ),
                                    ),
                                    child: Text(
                                      currencyFormatter.format(wallet.balance),
                                      style: GoogleFonts.plusJakartaSans(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w800,
                                        color: AppColors.isDark ? AppColors.neoChartreuse : AppColors.textPrimary,
                                        fontFeatures: const [FontFeature.tabularFigures()],
                                      ),
                                    ),
                                  ),
                                ),
                              );
                            },
                          ),
                      ],
                    ),
                    ],
                  ),
                  );
                }),
              ),
              IconButton(
                key: const ValueKey('wallet_detail_dismiss_button'),
                onPressed: onClose,
                icon: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 320),
                  switchInCurve: Curves.easeInOutCubic,
                  switchOutCurve: Curves.easeInOutCubic,
                  transitionBuilder: (child, anim) {
                    final key = child.key is ValueKey<IconData>
                        ? (child.key as ValueKey<IconData>).value
                        : null;
                    final turnsTween = key == Icons.keyboard_arrow_left_rounded
                        ? Tween<double>(begin: -0.25, end: 0.0)
                        : (key == Icons.keyboard_arrow_down_rounded
                            ? Tween<double>(begin: 0.25, end: 0.0)
                            : Tween<double>(begin: 0.0, end: 0.0));
                    return RotationTransition(
                      turns: anim.drive(turnsTween),
                      child: FadeTransition(
                        opacity: anim,
                        child: child,
                      ),
                    );
                  },
                  child: Icon(
                    closeIcon,
                    key: ValueKey<IconData>(closeIcon),
                    size: 28,
                    color: AppColors.textWhite,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}
