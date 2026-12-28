import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../bloc/finance/finance_bloc.dart';
import '../../bloc/finance/finance_state.dart';
import '../../core/l10n/locale_notifier.dart';
import '../modals/settings/profile_settings_tab.dart';
import '../theme/app_colors.dart';
import '../theme/app_typography.dart';
import '../widgets/common/common_widgets.dart';

class SettingsScreen extends StatefulWidget {
  final ValueChanged<bool>? onSubRouteChanged;

  const SettingsScreen({super.key, this.onSubRouteChanged});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  SettingsSubRoute? _route;

  void _setRoute(SettingsSubRoute? next) {
    if (_route == next) return;
    setState(() => _route = next);
    widget.onSubRouteChanged?.call(next != null);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppL10n.of(context);
    final title = _route?.localizedTitle(l10n) ?? l10n.settingsTitle;
    final subtitle = _route?.localizedSubtitle(l10n) ?? l10n.settingsSubtitle;

    return PopScope(
      canPop: _route == null,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && _route != null) _setRoute(null);
      },
      child: Scaffold(
        backgroundColor: AppColors.canvasBg,
        body: SafeArea(
          top: false,
          bottom: false,
          child: StatusBarBlurScrollHost(
            resetKey: _route,
            estimatedHeaderHeight: 74.0,
            floatingHeader: Padding(
              padding: const EdgeInsets.fromLTRB(24, 16, 24, 10),
              child: ModalHeader(
                title: title,
                subtitle: subtitle,
                titleStyle: AppTypography.heroGreeting.copyWith(fontSize: 26),
                padding: EdgeInsets.zero,
                showCloseButton: _route != null,
                closeIcon: Icons.keyboard_arrow_left_rounded,
                onClose: () => _setRoute(null),
              ),
            ),
            child: BlocBuilder<FinanceBloc, FinanceState>(
              builder: (context, state) => ProfileSettingsTab(
                state: state,
                activeRoute: _route,
                onNavigate: _setRoute,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
