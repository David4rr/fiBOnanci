import 'dart:async';
import 'package:flutter/material.dart';

import '../../core/native_bridge/notification_bridge.dart';
import '../../core/update/app_update_downloader.dart';
import '../../core/update/app_update_service.dart';
import '../theme/app_colors.dart';
import '../theme/app_typography.dart';
import '../widgets/common/common_widgets.dart';
import 'settings/in_app_update_progress_card.dart';

class AppUpdateModal extends StatefulWidget {
  final AppUpdateInfo updateInfo;

  const AppUpdateModal({super.key, required this.updateInfo});

  static Future<void> show(BuildContext context, AppUpdateInfo info) {
    return showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => AppUpdateModal(updateInfo: info),
    );
  }

  @override
  State<AppUpdateModal> createState() => _AppUpdateModalState();
}

class _AppUpdateModalState extends State<AppUpdateModal> {
  int? _downloadId;
  bool _isStartingDownload = false;
  DownloadProgressInfo? _progressInfo;
  StreamSubscription<DownloadProgressInfo>? _downloadSub;

  @override
  void dispose() {
    _downloadSub?.cancel();
    super.dispose();
  }

  Future<void> _startDownload() async {
    if (_isStartingDownload) return;
    _isStartingDownload = true;
    try {
      final apkUrl = widget.updateInfo.apkUrl;
      final targetUrl = apkUrl ?? widget.updateInfo.htmlUrl;
      if (!AppUpdateService.isTrustedReleaseUrl(targetUrl)) return;
      if (apkUrl == null) {
        await NotificationBridge.openUrl(targetUrl);
        if (mounted) Navigator.pop(context);
        return;
      }

      final id = await AppUpdateDownloader.startDownload(
        targetUrl,
        fileName: 'fiBOnanci-v${widget.updateInfo.latestVersion}.apk',
      );
      if (id <= 0) {
        if (mounted) await NotificationBridge.openUrl(targetUrl);
        return;
      }

      if (!mounted) return;
      setState(() {
        _downloadId = id;
        _progressInfo = const DownloadProgressInfo(status: 'pending', bytesDownloaded: 0, totalBytes: -1, progress: 0.0);
      });

      _downloadSub?.cancel();
      _downloadSub = AppUpdateDownloader.trackProgress(id).listen((p) {
        if (!mounted) return;
        setState(() => _progressInfo = p);
        if (p.isCompleted) {
          AppUpdateDownloader.install(id, expectedSha256: widget.updateInfo.apkSha256);
        }
      });
    } finally {
      _isStartingDownload = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    final info = widget.updateInfo;
    return ModalSheetScaffold(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Center(child: ModalGrabHandle()),
          const SizedBox(height: 16),
          Row(
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: AppColors.canvasBg,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: AppColors.canvasBorder),
                ),
                child: const Center(child: FibonanciLogoMark(size: 28, showGlow: true)),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Pembaruan Tersedia', style: AppTypography.sectionTitle),
                    const SizedBox(height: 2),
                    Text('Versi v${info.latestVersion} siap diunduh', style: AppTypography.listSubtitle.copyWith(color: AppColors.textIncome)),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
            decoration: BoxDecoration(
              color: AppColors.canvasBg,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.canvasBorder),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text('v${info.currentVersion}', style: TextStyle(color: AppColors.textWhite, fontSize: 13, fontWeight: FontWeight.w600)),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: Icon(Icons.arrow_forward_rounded, size: 14, color: AppColors.textMuted),
                ),
                Text('v${info.latestVersion}', style: TextStyle(color: AppColors.textAccent, fontSize: 13, fontWeight: FontWeight.bold)),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Text('Catatan Rilis (Changelog):', style: TextStyle(color: AppColors.textWhite, fontSize: 13, fontWeight: FontWeight.w700)),
          const SizedBox(height: 8),
          Container(
            width: double.infinity,
            constraints: const BoxConstraints(maxHeight: 180),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: AppColors.canvasBg,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppColors.canvasBorder),
            ),
            child: SingleChildScrollView(
              physics: const BouncingScrollPhysics(),
              child: UserFriendlyChangelogView(releaseNotes: info.releaseNotes, isCompact: true),
            ),
          ),
          const SizedBox(height: 20),
          if (_downloadId != null)
            InAppUpdateProgressCard(
              version: info.latestVersion,
              progressInfo: _progressInfo,
              onInstall: () => AppUpdateDownloader.install(_downloadId!, expectedSha256: info.apkSha256),
              onRetry: _startDownload,
            )
          else
            PrimaryActionButton(
              text: 'Unduh & Pasang Pembaruan',
              icon: Icons.download_rounded,
              onPressed: _startDownload,
            ),
          const SizedBox(height: 10),
          Center(
            child: TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text('Nanti Saja', style: TextStyle(color: AppColors.textMuted, fontSize: 13)),
            ),
          ),
        ],
      ),
    );
  }
}
