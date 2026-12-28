import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/l10n/locale_notifier.dart';
import '../widgets/common/common_widgets.dart';

/// Requires two back/swipe-back presses within [window] before exiting the app.
class MainShellExitGuard extends StatefulWidget {
  final Widget child;
  final bool Function()? shouldSuppress;
  final Duration window;

  const MainShellExitGuard({
    super.key,
    required this.child,
    this.shouldSuppress,
    this.window = const Duration(seconds: 2),
  });

  @override
  State<MainShellExitGuard> createState() => _MainShellExitGuardState();
}

class _MainShellExitGuardState extends State<MainShellExitGuard> {
  DateTime? _lastBackAt;

  void _handlePop(bool didPop, Object? result) {
    if (didPop || (widget.shouldSuppress?.call() ?? false)) return;
    final now = DateTime.now();
    if (_lastBackAt != null && now.difference(_lastBackAt!) < widget.window) {
      SystemNavigator.pop();
      return;
    }
    _lastBackAt = now;
    final l10n = AppL10n.of(context);
    AppSnackBar.showInfo(
      context,
      l10n.exitConfirmTitle,
      tag: l10n.exitConfirmTag,
      duration: widget.window,
    );
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: _handlePop,
      child: widget.child,
    );
  }
}
