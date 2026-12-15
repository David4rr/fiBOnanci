import 'dart:async';
import 'dart:developer' as dev;
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../core/native_bridge/security_bridge.dart';
import '../../theme/app_colors.dart';
import '../folder_tab_card.dart';
import 'fibonanci_logo_mark.dart';
import 'fibonanci_splash_gate.dart';
import 'primary_action_button.dart';

class AppLockGate extends StatefulWidget {
  final Widget child;

  const AppLockGate({super.key, required this.child});

  @override
  State<AppLockGate> createState() => _AppLockGateState();
}

class _AppLockGateState extends State<AppLockGate> with WidgetsBindingObserver {
  static const _logName = 'fibonanci.app_lock';
  static const _relockThreshold = Duration(seconds: 15);

  late bool _isCheckingLock = SecurityBridge.isAndroidPlatform;
  bool _isLocked = false;
  bool _isAuthenticating = false;
  String? _statusError;
  final Stopwatch _pauseWatch = Stopwatch();

  @override
  void initState() { super.initState(); WidgetsBinding.instance.addObserver(this); unawaited(_checkLock(waitForSplash: true)); }

  @override
  void dispose() {
    FibonanciSplashGate.isSplashActive.removeListener(_onSplashFinished);
    WidgetsBinding.instance.removeObserver(this);
    _pauseWatch.stop();
    super.dispose();
  }

  void _onSplashFinished() {
    if (!FibonanciSplashGate.isSplashActive.value && mounted && _isLocked) {
      FibonanciSplashGate.isSplashActive.removeListener(_onSplashFinished);
      unawaited(_unlock());
    }
  }

  Future<void> _checkLock({required bool waitForSplash}) async {
    try {
      final settings = await SecurityBridge.getSecuritySettings();
      if (!mounted) return;
      if (settings.biometricLockEnabled) {
        setState(() { _isCheckingLock = false; _isLocked = true; _statusError = null; });
        if (waitForSplash && FibonanciSplashGate.isSplashActive.value) {
          FibonanciSplashGate.isSplashActive.addListener(_onSplashFinished);
        } else {
          await _unlock();
        }
      } else {
        setState(() { _isCheckingLock = false; _isLocked = false; _statusError = null; });
      }
    } on Object catch (e, st) {
      dev.log('Lock check failed closed', name: _logName, error: e, stackTrace: st);
      if (!mounted) return;
      setState(() {
        _isCheckingLock = false;
        _isLocked = true;
        _statusError = 'Gagal memeriksa status keamanan perangkat. Coba buka kunci kembali.';
      });
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused) {
      if (!_pauseWatch.isRunning) _pauseWatch.start();
    } else if (state == AppLifecycleState.resumed && !_isAuthenticating) {
      final elapsed = _pauseWatch.elapsed;
      _pauseWatch..stop()..reset();
      if (elapsed >= _relockThreshold && !_isLocked) {
        setState(() => _isCheckingLock = true);
        unawaited(_checkLock(waitForSplash: false));
      }
    }
  }

  Future<void> _unlock() async {
    if (_isAuthenticating) return;
    setState(() => _isAuthenticating = true);
    var unlocked = false;
    try {
      unlocked = await SecurityBridge.authenticateBiometric(
        reason: 'Verifikasi sidik jari atau PIN untuk membuka brankas fiBOnanci',
      );
    } on Object catch (e, st) {
      dev.log('Biometric unlock failed closed', name: _logName, error: e, stackTrace: st);
    } finally {
      if (mounted) {
        setState(() {
          _isAuthenticating = false;
          if (unlocked) {
            _isLocked = false;
            _statusError = null;
          }
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final hideContent = _isLocked || _isCheckingLock;
    return PopScope(
      canPop: !hideContent,
      child: Stack(
        children: [
          Offstage(
            offstage: hideContent,
            child: TickerMode(
              enabled: !hideContent,
              child: ExcludeSemantics(
                excluding: hideContent,
                child: AbsorbPointer(
                  absorbing: hideContent,
                  child: FocusScope(canRequestFocus: !hideContent, child: widget.child),
                ),
              ),
            ),
          ),
          if (_isCheckingLock && !_isLocked)
            Positioned.fill(child: ColoredBox(key: const Key('app_lock_shield'), color: AppColors.canvasBg)),
          if (_isLocked) _buildLockOverlay(),
        ],
      ),
    );
  }

  Widget _buildLockOverlay() => Positioned.fill(
        child: Material(
          key: const Key('app_lock_overlay'),
          color: AppColors.canvasBg,
          child: SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 28),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  CustomPaint(
                    foregroundPainter: FolderTabBorderPainter(borderColor: AppColors.canvasBorder, borderWidth: 1.1),
                    child: ClipPath(
                      clipper: const FolderTabClipper(),
                      child: Container(
                        color: AppColors.canvasCardSurface,
                        padding: const EdgeInsets.fromLTRB(22, 18, 22, 24),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(children: [
                              Container(width: 6, height: 6, decoration: BoxDecoration(shape: BoxShape.circle, color: AppColors.textAccent)),
                              const SizedBox(width: 7),
                              Text('TERKUNCI', style: GoogleFonts.plusJakartaSans(fontSize: 10, fontWeight: FontWeight.w800, color: AppColors.textAccent, letterSpacing: 0.9)),
                            ]),
                            const SizedBox(height: 20),
                            Row(children: [
                              const FibonanciLogoMark(size: 34),
                              const SizedBox(width: 12),
                              Flexible(child: Text('Brankas Terkunci', style: GoogleFonts.plusJakartaSans(fontSize: 22, fontWeight: FontWeight.w800, color: AppColors.textWhite, letterSpacing: -0.6))),
                            ]),
                            const SizedBox(height: 8),
                            Text(
                              _statusError ?? 'Data keuangan dienkripsi di perangkat. Gunakan sidik jari, wajah, atau PIN untuk membuka.',
                              style: GoogleFonts.plusJakartaSans(fontSize: 13, color: AppColors.textMuted, height: 1.45),
                            ),
                            const SizedBox(height: 24),
                            PrimaryActionButton(
                              key: const Key('app_lock_unlock_btn'),
                              text: 'Buka Kunci Aplikasi',
                              icon: Icons.fingerprint_rounded,
                              isLoading: _isAuthenticating,
                              onPressed: _unlock,
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
}
