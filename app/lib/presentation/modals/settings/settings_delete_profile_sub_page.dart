import '../../../core/services/runtime_env.dart';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:lottie/lottie.dart';

import '../../../bloc/finance/finance_bloc.dart';
import '../../../bloc/finance/finance_event.dart';
import '../../../bloc/finance/finance_state.dart';
import '../../../core/l10n/locale_notifier.dart';
import '../../theme/app_colors.dart';
import '../../theme/isometric_lottie_theme.dart';
import '../../theme/theme_circle_reveal.dart';
import '../../widgets/common/common_widgets.dart';
import 'delete_profile_success_screen.dart';
import 'settings_style.dart';

class SettingsDeleteProfileSubPage extends StatefulWidget {
  final FinanceState state;
  final VoidCallback onDeleted;
  const SettingsDeleteProfileSubPage({super.key, required this.state, required this.onDeleted});

  @override
  State<SettingsDeleteProfileSubPage> createState() => _SettingsDeleteProfileSubPageState();
}

class _SettingsDeleteProfileSubPageState extends State<SettingsDeleteProfileSubPage> with SingleTickerProviderStateMixin {
  static const double _idleEnd = 0.40;
  final GlobalKey _deleteBtnKey = GlobalKey();
  late final AnimationController _lottieCtrl;
  bool _isDeleting = false;

  @override
  void initState() {
    super.initState();
    _lottieCtrl = AnimationController(vsync: this, duration: const Duration(milliseconds: 2000));
    if (!RuntimeEnv.isFlutterTest) {
      _lottieCtrl.repeat(min: 0.0, max: _idleEnd, reverse: true, period: const Duration(milliseconds: 1600));
    }
  }

  @override
  void dispose() {
    _lottieCtrl.dispose();
    super.dispose();
  }

  Offset _resolveRevealCenter(BuildContext context) {
    final screen = MediaQuery.sizeOf(context);
    final box = _deleteBtnKey.currentContext?.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize) return Offset(screen.width / 2, screen.height * 0.72);
    return box.localToGlobal(box.size.center(Offset.zero));
  }

  Future<void> _confirmDelete() async {
    if (_isDeleting) return;
    final isMulti = widget.state.profiles.length > 1;
    final username = widget.state.profile.username;
    final revealCenter = _resolveRevealCenter(context);
    final navigator = Navigator.of(context, rootNavigator: true);

    setState(() => _isDeleting = true);
    _lottieCtrl.stop();
    _lottieCtrl.value = _idleEnd;
    context.read<FinanceBloc>().add(DeleteProfileEvent(widget.state.profile.id));

    await _lottieCtrl.animateTo(1.0, duration: const Duration(milliseconds: 1150), curve: Curves.easeInOutCubic);
    if (!mounted) return;
    setState(() => _isDeleting = false);

    await navigator.push(
      PageRouteBuilder<void>(
        opaque: false,
        barrierColor: Colors.transparent,
        transitionDuration: const Duration(milliseconds: 620),
        reverseTransitionDuration: const Duration(milliseconds: 520),
        pageBuilder: (_, _, _) => DeleteProfileSuccessScreen(isMulti: isMulti, username: username),
        transitionsBuilder: (ctx, animation, _, child) {
          final size = MediaQuery.sizeOf(ctx);
          final maxRadius = math.sqrt(size.width * size.width + size.height * size.height);
          return AnimatedBuilder(
            animation: animation,
            builder: (_, content) {
              final radius = Curves.easeInOutCubic.transform(animation.value) * maxRadius;
              return ClipPath(
                clipper: CircularRevealClipper(center: revealCenter, radius: radius),
                child: content,
              );
            },
            child: child,
          );
        },
      ),
    );
    if (mounted) widget.onDeleted();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppL10n.of(context);
    final isMulti = widget.state.profiles.length > 1;
    final u = widget.state.profile.username;

    return ListView(
      padding: SettingsStyle.listPadding(context, top: 8),
      children: [
        Center(
          child: RepaintBoundary(
            child: SizedBox(
              width: 220,
              height: 165,
              child: Lottie.asset(
                'assets/lottie/iso_profile_delete.json',
                controller: _lottieCtrl,
                fit: BoxFit.contain,
                repeat: false,
                delegates: IsometricLottieTheme.profileDeleteDelegates(context),
              ),
            ),
          ),
        ),
        const SizedBox(height: 8),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: AppColors.neoCoral.withValues(alpha: 0.1),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppColors.neoCoral.withValues(alpha: 0.35)),
          ),
          child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Icon(Icons.warning_amber_rounded, color: AppColors.neoCoral, size: 20),
            const SizedBox(width: 10),
            Expanded(child: Text(isMulti ? l10n.settingsDeleteProfileMultiDesc(u) : l10n.settingsDeleteProfileSingleDesc(u), style: SettingsStyle.title)),
          ]),
        ),
        AnimatedSize(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
          child: _isDeleting
              ? Padding(
                  padding: const EdgeInsets.only(top: 16),
                  child: AnimatedBuilder(
                    animation: _lottieCtrl,
                    builder: (_, _) {
                      final progress = ((_lottieCtrl.value - _idleEnd) / (1.0 - _idleEnd)).clamp(0.0, 1.0);
                      return ClipRRect(
                        borderRadius: BorderRadius.circular(6),
                        child: LinearProgressIndicator(value: progress, minHeight: 5, color: AppColors.neoCoral, backgroundColor: Colors.white12),
                      );
                    },
                  ),
                )
              : const SizedBox.shrink(),
        ),
        const SizedBox(height: 20),
        Container(
          key: _deleteBtnKey,
          child: PrimaryActionButton(
            key: const Key('settings_confirm_delete_profile_button'),
            text: isMulti ? l10n.settingsDeleteProfileConfirm(u) : l10n.settingsResetProfileConfirm(u),
            icon: Icons.delete_forever_rounded,
            backgroundColor: AppColors.neoCoral,
            foregroundColor: AppColors.pureWhite,
            isLoading: _isDeleting,
            onPressed: _isDeleting ? null : _confirmDelete,
          ),
        ),
      ],
    );
  }
}
