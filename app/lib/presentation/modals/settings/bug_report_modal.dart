import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/l10n/locale_notifier.dart';
import '../../../core/native_bridge/notification_bridge.dart';
import '../../../core/update/app_update_service.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_typography.dart';
import '../../widgets/common/common_widgets.dart';

class BugReportModal extends StatefulWidget {
  const BugReportModal({super.key});

  static Future<void> show(BuildContext context) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const BugReportModal(),
    );
  }

  @override
  State<BugReportModal> createState() => _BugReportModalState();
}

class _BugReportModalState extends State<BugReportModal> {
  static const _devEmail = 'davidarrozaqi@proton.me';
  final _subjectCtrl = TextEditingController();
  final _descCtrl = TextEditingController();
  String? _descError;
  bool _isSending = false;

  @override
  void dispose() {
    _subjectCtrl.dispose();
    _descCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final l10n = AppL10n.of(context);
    final desc = _descCtrl.text.trim();
    if (desc.isEmpty) {
      setState(() => _descError = l10n.bugReportDescRequired);
      return;
    }

    setState(() {
      _descError = null;
      _isSending = true;
    });

    final rawSubject = _subjectCtrl.text.trim();
    final subject = rawSubject.isEmpty
        ? '[fiBOnanci Bug] v${AppUpdateService.currentVersion}'
        : '[fiBOnanci Bug] $rawSubject';
    final osInfo = kIsWeb ? 'web' : '${Platform.operatingSystem} ${Platform.operatingSystemVersion}';
    final body = '$desc\n\n---\n'
        'App: fiBOnanci v${AppUpdateService.currentVersion}\n'
        'OS: $osInfo';

    final sent = await NotificationBridge.sendEmail(
      toEmail: _devEmail,
      subject: subject,
      body: body,
    );

    if (!mounted) return;
    if (!sent) {
      await Clipboard.setData(const ClipboardData(text: _devEmail));
      if (!mounted) return;
      AppSnackBar.showInfo(context, l10n.aboutReportBugCopied(_devEmail));
    }
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppL10n.of(context);
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    return IPhoneViewportContainer(
      child: Container(
        decoration: BoxDecoration(
          color: AppColors.canvasCardSurface,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        ),
        padding: EdgeInsets.fromLTRB(20, 12, 20, 20 + bottomInset),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Center(child: ModalGrabHandle()),
              const SizedBox(height: 12),
              ModalHeader(
                title: l10n.bugReportModalTitle,
                subtitle: _devEmail,
                onClose: () => Navigator.of(context).pop(),
              ),
              Text(l10n.bugReportSubjectLabel, style: AppTypography.listSubtitle),
              const SizedBox(height: 6),
              AppTextField(
                controller: _subjectCtrl,
                hintText: l10n.bugReportSubjectHint,
                textCapitalization: TextCapitalization.sentences,
              ),
              const SizedBox(height: 14),
              Text(l10n.bugReportDescLabel, style: AppTypography.listSubtitle),
              const SizedBox(height: 6),
              AppTextField(
                controller: _descCtrl,
                hintText: l10n.bugReportDescHint,
                textCapitalization: TextCapitalization.sentences,
                maxLines: 5,
                autofocus: true,
                errorText: _descError,
                onChanged: (_) {
                  if (_descError != null) setState(() => _descError = null);
                },
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Icon(
                    Icons.info_outline_rounded,
                    size: 16,
                    color: AppColors.textMuted,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      l10n.bugReportDeviceInfoNote,
                      style: AppTypography.listSubtitle.copyWith(
                        fontSize: 12,
                        color: AppColors.textMuted,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 18),
              PrimaryActionButton(
                key: const Key('bug_report_send_btn'),
                text: l10n.bugReportSendBtn,
                icon: Icons.send_rounded,
                isLoading: _isSending,
                onPressed: _isSending ? null : _submit,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
