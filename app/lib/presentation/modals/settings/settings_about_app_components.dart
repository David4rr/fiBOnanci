import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../core/l10n/locale_notifier.dart';
import '../../../core/update/app_update_service.dart';
import '../../theme/app_colors.dart';
import '../../widgets/common/common_widgets.dart';
import '../kofi_webview_modal.dart';
import 'bug_report_modal.dart';
import 'settings_style.dart';

class AboutHeroCard extends StatelessWidget {
  const AboutHeroCard({super.key});

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
        child: Column(
          children: [
            Container(
              width: 64,
              height: 64,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: AppColors.surfaceSubtle,
                borderRadius: BorderRadius.circular(18),
              ),
              child: const Center(
                child: FibonanciLogoMark(
                  size: 44,
                  morphProgress: 1.0,
                  showGlow: false,
                ),
              ),
            ),
            const SizedBox(height: 12),
            Text(
              'fiBOnanci',
              style: GoogleFonts.plusJakartaSans(fontSize: 20, fontWeight: FontWeight.w800, color: AppColors.textWhite, letterSpacing: -0.5),
            ),
            const SizedBox(height: 4),
            Text(
              'Smart Offline-First Finance Intelligence',
              textAlign: TextAlign.center,
              style: GoogleFonts.plusJakartaSans(fontSize: 11.5, color: AppColors.textMuted),
            ),
            const SizedBox(height: 8),
            Text(
              'v${AppUpdateService.currentVersion} • Build 8',
              style: GoogleFonts.plusJakartaSans(
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                color: AppColors.textAccent,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ],
        ),
      );
}

class AboutSpecsSection extends StatelessWidget {
  final String? releaseNotes;
  final String? releaseVersion;

  const AboutSpecsSection({super.key, this.releaseNotes, this.releaseVersion});

  @override
  Widget build(BuildContext context) {
    final l10n = AppL10n.of(context);
    final isEn = l10n.localeName.startsWith('en');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          l10n.aboutPrivacyDesc,
          style: SettingsStyle.sub.copyWith(height: 1.5),
        ),
        const SizedBox(height: 12),
        SettingsStyle.menuRow(
          key: const Key('about_github_repo_row'),
          title: l10n.aboutGithubTitle,
          onTap: () => KofiWebViewModal.showUrl(context, url: 'https://github.com/David4rr/fiBOnanci'),
        ),
        SettingsStyle.menuRow(
          key: const Key('about_releases_row'),
          title: isEn ? 'Changelog' : 'Informasi Changelog',
          onTap: () => _showChangelogSheet(
            context,
            version: releaseVersion ?? AppUpdateService.currentVersion,
            releaseNotes: releaseNotes,
          ),
        ),
        SettingsStyle.menuRow(
          key: const Key('about_bug_report_email_row'),
          title: l10n.aboutReportBugTitle,
          onTap: () => BugReportModal.show(context),
        ),
        const SizedBox(height: 10),
        Text(
          isEn
              ? 'MIT License • Encrypted offline storage'
              : 'Lisensi MIT • Penyimpanan lokal terenkripsi',
          style: SettingsStyle.sub.copyWith(fontSize: 11, color: AppColors.textSubtle),
        ),
        const SizedBox(height: 16),
        KofiSupportButton(
          key: const Key('about_kofi_row'),
          label: l10n.kofiPromptSupportBtn,
          onTap: () => KofiWebViewModal.show(context),
        ),
      ],
    );
  }

  void _showChangelogSheet(BuildContext context, {required String version, String? releaseNotes}) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.canvasBg,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) => IPhoneViewportContainer(
        child: SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(24, 10, 24, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Center(child: ModalGrabHandle()),
                const SizedBox(height: 8),
                ModalHeader(title: 'Informasi Changelog', subtitle: 'Versi $version'),
                const SizedBox(height: 12),
                ConstrainedBox(
                  constraints: BoxConstraints(maxHeight: MediaQuery.sizeOf(ctx).height * 0.55),
                  child: SingleChildScrollView(
                    physics: const BouncingScrollPhysics(),
                    child: UserFriendlyChangelogView(releaseNotes: releaseNotes),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
