import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/l10n/locale_notifier.dart';
import '../../../core/native_bridge/notification_bridge.dart';
import '../../../core/notifications/in_app_notification_storage.dart';
import '../../modals/pending_inbox_modal.dart';
import '../../modals/profile_modal.dart';
import '../../theme/app_colors.dart';
import '../../widgets/profile_avatar.dart';

/// Compact 3-dot header control that morphs into the 3 action buttons
/// (balance visibility, inbox, profile) on tap or new notification arrival,
/// auto-collapsing after 5 s while gliding any unread dot onto the last dot.
class DashboardActionMorphBar extends StatefulWidget {
  final String? profileId, avatarPath;
  final String username;
  final int walletCount, txCount;
  final bool isBalanceHidden;
  final VoidCallback onToggleBalanceVisibility;
  final Duration autoCollapseDuration;

  const DashboardActionMorphBar({
    super.key, this.profileId, required this.username, this.avatarPath,
    required this.walletCount, required this.txCount, this.isBalanceHidden = false,
    required this.onToggleBalanceVisibility, this.autoCollapseDuration = const Duration(seconds: 5),
  });

  @override
  State<DashboardActionMorphBar> createState() => _DashboardActionMorphBarState();
}

class _DashboardActionMorphBarState extends State<DashboardActionMorphBar> with SingleTickerProviderStateMixin {
  static const double _collapsedW = 44.0, _collapsedH = 36.0, _expandedW = 130.0, _btnSize = 38.0, _btnGap = 8.0;

  late final AnimationController _ctrl = AnimationController(vsync: this, duration: const Duration(milliseconds: 360), reverseDuration: const Duration(milliseconds: 320));
  late final Animation<double> _anim = CurvedAnimation(parent: _ctrl, curve: Curves.easeOutCubic, reverseCurve: Curves.easeInOutCubic);
  Timer? _collapseTimer;
  bool _expanded = false;
  int _lastUnreadTotal = 0;

  int get _currentUnreadTotal =>
      NotificationBridge.pendingCountNotifier.value + InAppNotificationStorage.unreadCountNotifier.value;

  @override
  void initState() {
    super.initState();
    _lastUnreadTotal = _currentUnreadTotal;
    NotificationBridge.pendingCountNotifier.addListener(_onUnreadChanged);
    InAppNotificationStorage.unreadCountNotifier.addListener(_onUnreadChanged);
  }

  @override
  void dispose() {
    _collapseTimer?.cancel();
    NotificationBridge.pendingCountNotifier.removeListener(_onUnreadChanged);
    InAppNotificationStorage.unreadCountNotifier.removeListener(_onUnreadChanged);
    _ctrl.dispose();
    super.dispose();
  }

  void _onUnreadChanged() {
    if (!mounted) return;
    final next = _currentUnreadTotal;
    final increased = next > _lastUnreadTotal;
    _lastUnreadTotal = next;
    setState(() {});
    if (increased) _expand();
  }

  void _expand() {
    if (!mounted) return;
    if (!_expanded) { setState(() => _expanded = true); _ctrl.forward(); }
    _restartCollapseTimer();
  }

  void _collapse() {
    _collapseTimer?.cancel();
    if (!mounted || !_expanded) return;
    setState(() => _expanded = false);
    _ctrl.reverse();
  }

  void _restartCollapseTimer() {
    _collapseTimer?.cancel();
    _collapseTimer = Timer(widget.autoCollapseDuration, _collapse);
  }

  Widget _circleIconBtn({Key? key, required IconData icon, required VoidCallback onTap, Color? iconColor, Color? borderColor}) =>
      GestureDetector(
        key: key, behavior: HitTestBehavior.opaque, onTap: onTap,
        child: Container(
          width: _btnSize, height: _btnSize,
          decoration: BoxDecoration(shape: BoxShape.circle, color: AppColors.canvasCardSurface, border: Border.all(color: borderColor ?? AppColors.canvasBorder, width: 1.3)),
          child: Center(child: Icon(icon, color: iconColor ?? AppColors.textWhite, size: 18)),
        ),
      );

  Widget _buildButtons(BuildContext context) {
    final l10n = AppL10n.of(context);
    final accent = AppColors.isDark ? AppColors.textAccent : AppColors.textIncome;
    final heroTag = (widget.profileId ?? '').isNotEmpty ? 'profile_avatar_hero_${widget.profileId}' : 'profile_avatar_hero';
    return Row(mainAxisSize: MainAxisSize.min, children: [
      Semantics(
        identifier: 'dashboard_toggle_balance_visibility', button: true, toggled: widget.isBalanceHidden,
        label: l10n.settingsHideBalance,
        child: _circleIconBtn(
          key: const Key('dashboard_toggle_balance_visibility'),
          icon: widget.isBalanceHidden ? Icons.visibility_off_outlined : Icons.visibility_outlined,
          iconColor: widget.isBalanceHidden ? accent : AppColors.textWhite,
          borderColor: widget.isBalanceHidden ? accent.withValues(alpha: 0.6) : AppColors.canvasBorder,
          onTap: () { _restartCollapseTimer(); widget.onToggleBalanceVisibility(); },
        ),
      ),
      const SizedBox(width: _btnGap),
      _circleIconBtn(
        key: const Key('dashboard_inbox_btn'), icon: Icons.inbox_outlined,
        onTap: () { _restartCollapseTimer(); PendingInboxModal.show(context); },
      ),
      const SizedBox(width: _btnGap),
      GestureDetector(
        key: const Key('dashboard_profile_btn'), behavior: HitTestBehavior.opaque,
        onTap: () { _restartCollapseTimer(); ProfileModal.show(context, walletCount: widget.walletCount, txCount: widget.txCount); },
        child: Hero(
          tag: heroTag, createRectTween: (b, e) => RectTween(begin: b, end: e),
          flightShuttleBuilder: profileAvatarFlightShuttle,
          child: Material(type: MaterialType.transparency, child: ProfileAvatar(avatarPath: widget.avatarPath, name: widget.username, size: _btnSize)),
        ),
      ),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final hasUnread = _currentUnreadTotal > 0;
    final badgeColor = AppColors.isDark ? AppColors.palette.neoChartreuse : AppColors.neoCoral;
    final dotColor = AppColors.textWhite.withValues(alpha: 0.72);

    return AnimatedBuilder(
      animation: _anim,
      builder: (context, _) {
        final t = _anim.value.clamp(0.0, 1.0);
        final w = lerpDouble(_collapsedW, _expandedW, t)!;
        final h = lerpDouble(_collapsedH, _btnSize, t)!;
        final dotsAlpha = (1.0 - t * 2.4).clamp(0.0, 1.0);
        final btnsAlpha = ((t - 0.16) / 0.84).clamp(0.0, 1.0);
        final dotSize = lerpDouble(6.0, 9.5, t)!;
        final dotBorder = lerpDouble(0.0, 1.5, t)!;
        final badgeLeft = lerpDouble(32.0, _btnSize + _btnGap + _btnSize - 9.5, t)!;
        final badgeTop = lerpDouble(15.0, 0.0, t)! - math.sin(t * math.pi) * 6.0;

        return GestureDetector(
          key: const Key('dashboard_action_morph_pill'), behavior: HitTestBehavior.opaque,
          onTap: _expanded ? _restartCollapseTimer : () { HapticFeedback.selectionClick(); _expand(); },
          child: SizedBox(width: w, height: h, child: Stack(clipBehavior: Clip.none, alignment: Alignment.center, children: [
            if (dotsAlpha > 0.01)
              for (var i = 0; i < 3; i++)
                if (!(hasUnread && i == 2))
                  Positioned(left: lerpDouble(6.0 + i * 13.0, 16.0 + i * 46.0, t)!, top: h / 2 - 3.0, child: Opacity(opacity: dotsAlpha, child: Container(width: 6, height: 6, decoration: BoxDecoration(color: dotColor, shape: BoxShape.circle)))),
            if (btnsAlpha > 0.01) IgnorePointer(ignoring: !_expanded, child: Opacity(opacity: btnsAlpha, child: OverflowBox(maxWidth: _expandedW, maxHeight: _btnSize, child: Transform.scale(scale: lerpDouble(0.32, 1.0, t)!, child: SizedBox(width: _expandedW, height: _btnSize, child: _buildButtons(context)))))),
            if (hasUnread)
              Positioned(left: badgeLeft, top: badgeTop, child: IgnorePointer(child: Container(key: const Key('dashboard_unread_morph_dot'), width: dotSize, height: dotSize, decoration: BoxDecoration(color: badgeColor, shape: BoxShape.circle, border: dotBorder > 0.05 ? Border.all(color: AppColors.canvasBg, width: dotBorder) : null)))),
          ])),
        );
      },
    );
  }
}
