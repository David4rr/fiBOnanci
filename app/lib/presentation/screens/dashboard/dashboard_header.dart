import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../bloc/finance/finance_bloc.dart';
import '../../../bloc/finance/finance_event.dart';
import '../../../core/l10n/locale_notifier.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_typography.dart';
import '../../widgets/common/fibonanci_logo_mark.dart';
import '../../widgets/common/fibonanci_splash_gate.dart';
import 'dashboard_action_morph_bar.dart';

class DashboardHeader extends StatelessWidget {
  final String? profileId;
  final String username;
  final String? avatarPath;
  final int walletCount;
  final int txCount;
  final bool isBalanceHidden;
  final VoidCallback? onToggleBalanceVisibility;

  const DashboardHeader({
    super.key,
    this.profileId,
    required this.username,
    this.avatarPath,
    required this.walletCount,
    required this.txCount,
    this.isBalanceHidden = false,
    this.onToggleBalanceVisibility,
  });

  void _handleToggleHidden(BuildContext context) {
    HapticFeedback.selectionClick();
    if (onToggleBalanceVisibility != null) {
      onToggleBalanceVisibility!();
      return;
    }
    try {
      context.read<FinanceBloc>().add(const ToggleBalanceVisibilityEvent());
    } catch (_) {
      // Standalone widget tests may omit FinanceBloc.
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppL10n.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 10, 20, 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ValueListenableBuilder<bool>(
                  valueListenable: FibonanciSplashGate.isSplashActive,
                  builder: (context, isActive, child) => Opacity(opacity: isActive ? 0.0 : 1.0, child: child),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      FibonanciLogoMark(key: FibonanciSplashGate.dashboardLogoKey, size: 22),
                      const SizedBox(width: 7),
                      Flexible(
                        child: Text.rich(
                          TextSpan(
                            style: AppTypography.heroGreeting.copyWith(fontSize: 24),
                            children: [
                              const TextSpan(text: 'fi'),
                              if (AppColors.isDark)
                                TextSpan(text: 'BO', style: TextStyle(color: AppColors.textAccent))
                              else
                                WidgetSpan(
                                  alignment: PlaceholderAlignment.middle,
                                  child: Container(
                                    margin: const EdgeInsets.symmetric(horizontal: 1),
                                    padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                                    decoration: BoxDecoration(color: AppColors.palette.neoChartreuse, borderRadius: BorderRadius.circular(6)),
                                    child: Text('BO', style: AppTypography.heroGreeting.copyWith(fontSize: 20, color: AppColors.textDarkPrimary, height: 1.0)),
                                  ),
                                ),
                              const TextSpan(text: 'nanci'),
                            ],
                          ),
                          key: FibonanciSplashGate.dashboardTextKey,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 1),
                Text(l10n.dashboardWelcome(username), style: AppTypography.listSubtitle.copyWith(fontSize: 11.5), maxLines: 1, overflow: TextOverflow.ellipsis),
              ],
            ),
          ),
          const SizedBox(width: 8),
          DashboardActionMorphBar(
            profileId: profileId,
            username: username,
            avatarPath: avatarPath,
            walletCount: walletCount,
            txCount: txCount,
            isBalanceHidden: isBalanceHidden,
            onToggleBalanceVisibility: () => _handleToggleHidden(context),
          ),
        ],
      ),
    );
  }
}
