import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../../bloc/finance/finance_bloc.dart';
import '../../../../core/l10n/locale_notifier.dart';
import '../../../../core/services/share_image_service.dart';
import '../../../../data/database/app_database.dart';
import '../../../../core/storage/daily_budget_snapshot_store.dart';
import '../../../../domain/services/cashflow_calendar_service.dart';
import '../../../../domain/services/daily_pace_calculator.dart';
import '../../../theme/app_colors.dart';
import '../../../widgets/common/common_widgets.dart';
import 'profile_share_poster.dart';
import 'profile_share_theme.dart';

/// Interactive preview sheet for generating and sharing a privacy-safe
/// financial identity poster card.
class ProfileShareSheet extends StatefulWidget {
  final ProfileEntry profile;

  const ProfileShareSheet({super.key, required this.profile});

  static Future<void> show(BuildContext context, {required ProfileEntry profile}) {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.canvasBg,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
      builder: (_) => ProfileShareSheet(profile: profile),
    );
  }
  @override
  State<ProfileShareSheet> createState() => _ProfileShareSheetState();
}

class _ProfileShareSheetState extends State<ProfileShareSheet> {
  final _posterKey = GlobalKey();
  ProfileShareTheme _theme = ProfileShareTheme.obsidianVault;
  bool _hideBalances = true;
  bool _isSharing = false;

  Future<void> _sharePoster() async {
    if (_isSharing) return;
    final l10n = AppL10n.of(context);
    setState(() => _isSharing = true);
    try {
      final ok = await ShareImageService.shareBoundaryAsPng(
        boundaryKey: _posterKey,
        fileNamePrefix: 'fibonanci_${widget.profile.username}',
        shareText: '${widget.profile.fullName} (@${widget.profile.username}) • fiBOnanci',
        subject: l10n.profileShareTitle,
      );
      if (!ok && mounted) AppSnackBar.showError(context, l10n.profileShareImgErrorTitle, message: l10n.profileShareImgErrorMsg);
    } catch (_) {
      if (mounted) AppSnackBar.showError(context, l10n.profileShareExportErrorTitle, message: l10n.profileShareExportErrorMsg);
    } finally {
      if (mounted) setState(() => _isSharing = false);
    }
  }

  void _copyTextFallback() {
    final l10n = AppL10n.of(context);
    final score = context.read<FinanceBloc>().state.healthReport.overallScore;
    Clipboard.setData(ClipboardData(
      text: '${widget.profile.fullName} (@${widget.profile.username}) • ${l10n.profileShareHealthLabel} $score/100 • fiBOnanci',
    ));
    AppSnackBar.showInfo(context, l10n.profileCopiedTitle, message: l10n.profileCopiedMsg, tag: 'SALIN');
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppL10n.of(context);
    final state = context.watch<FinanceBloc>().state;
    final streak = state.resolvedCurrentStreak ?? CashflowCalendarService.calculateCurrentStreak(
      transactions: state.transactions, receivables: state.receivables,
      dailySafePace: DailyPaceCalculator.resolveTodayDailyLimit(transactions: state.transactions, receivables: state.receivables, metrics: state.metrics),
      operationalWalletIds: state.metrics.isAllWallets ? null : state.metrics.selectedWalletIds,
      dailyPaceSnapshots: DailyBudgetSnapshotStore.getSnapshots(widget.profile.id), trackingStartDate: widget.profile.createdAt,
    );

    return SafeArea(
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const ModalGrabHandle(),
            const SizedBox(height: 8),
            ModalHeader(
              title: l10n.profileShareTitle,
              subtitle: l10n.profileShareSubtitle,
              padding: EdgeInsets.zero,
              onClose: () => Navigator.of(context).pop(),
            ),
            const SizedBox(height: 14),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 320),
              child: ProfileSharePoster(
                boundaryKey: _posterKey,
                profile: widget.profile,
                state: state,
                theme: _theme,
                hideBalances: _hideBalances,
                streakDays: streak,
              ),
            ),
            const SizedBox(height: 14),
            _buildControls(),
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: PrimaryActionButton(text: l10n.profileShareCardBtn, icon: Icons.ios_share_rounded, isLoading: _isSharing, onPressed: _sharePoster),
                ),
                const SizedBox(width: 10),
                InkWell(
                  onTap: _copyTextFallback,
                  borderRadius: BorderRadius.circular(16),
                  child: Container(
                    height: 52,
                    width: 52,
                    decoration: BoxDecoration(color: AppColors.canvasInputSearch, borderRadius: BorderRadius.circular(16)),
                    child: Icon(Icons.copy_rounded, color: AppColors.textWhite, size: 20),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildControls() {
    final l10n = AppL10n.of(context);
    return Row(
      children: [
        Expanded(
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                for (final t in ProfileShareTheme.values)
                  Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: GestureDetector(
                      onTap: () => setState(() => _theme = t),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 160),
                        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
                        decoration: BoxDecoration(
                          color: _theme == t ? AppColors.neoChartreuse : AppColors.canvasInputSearch,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Text(
                          ProfileSharePalette.of(t).label,
                          style: GoogleFonts.plusJakartaSans(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w700,
                            color: _theme == t ? AppColors.textDarkPrimary : AppColors.textMuted,
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(width: 8),
        GestureDetector(
          onTap: () => setState(() => _hideBalances = !_hideBalances),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
            decoration: BoxDecoration(color: AppColors.canvasInputSearch, borderRadius: BorderRadius.circular(10)),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  _hideBalances ? Icons.visibility_off_outlined : Icons.visibility_outlined,
                  size: 14,
                  color: _hideBalances ? AppColors.neoMint : AppColors.textMuted,
                ),
                const SizedBox(width: 5),
                Text(
                  _hideBalances ? l10n.profileSharePrivateToggle : l10n.profileShareNominalToggle,
                  style: GoogleFonts.plusJakartaSans(fontSize: 11, fontWeight: FontWeight.w600, color: AppColors.textWhite),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
