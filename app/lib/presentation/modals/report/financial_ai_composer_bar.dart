import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../domain/services/financial_ai_advisor_service.dart';
import '../../theme/app_colors.dart';
import '../../widgets/common/common_widgets.dart';

class FinancialAiHeaderBar extends StatelessWidget {
  final String title;
  final String subtitle;
  final bool isEn;
  final bool canReset;
  final VoidCallback onReset;
  final VoidCallback onClose;
  final GestureDragStartCallback? onDragStart;
  final GestureDragUpdateCallback? onDragUpdate;
  final GestureDragEndCallback? onDragEnd;

  const FinancialAiHeaderBar({
    super.key,
    required this.title,
    required this.subtitle,
    required this.isEn,
    required this.canReset,
    required this.onReset,
    required this.onClose,
    this.onDragStart,
    this.onDragUpdate,
    this.onDragEnd,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onVerticalDragStart: onDragStart,
      onVerticalDragUpdate: onDragUpdate,
      onVerticalDragEnd: onDragEnd,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Center(child: ModalGrabHandle()),
          const SizedBox(height: 10),
          ModalHeader(
            title: title,
            subtitle: subtitle,
            padding: const EdgeInsets.only(bottom: 10),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (canReset)
                  IconButton(
                    key: const Key('report_ai_reset_btn'),
                    tooltip: isEn ? 'New chat' : 'Obrolan baru',
                    constraints: const BoxConstraints(minWidth: 40, minHeight: 40),
                    onPressed: onReset,
                    icon: Icon(Icons.refresh_rounded, size: 22, color: AppColors.textMuted),
                  ),
                IconButton(
                  tooltip: isEn ? 'Close' : 'Tutup',
                  constraints: const BoxConstraints(minWidth: 40, minHeight: 40),
                  onPressed: onClose,
                  icon: Icon(Icons.keyboard_arrow_down_rounded, size: 28, color: AppColors.textPrimary),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class FinancialAiComposerBar extends StatelessWidget {
  final TextEditingController controller;
  final String hintText;
  final bool generating;
  final VoidCallback onSend;
  final VoidCallback onStop;

  const FinancialAiComposerBar({
    super.key,
    required this.controller,
    required this.hintText,
    required this.generating,
    required this.onSend,
    required this.onStop,
  });

  @override
  Widget build(BuildContext context) {
    final hasText = controller.text.trim().isNotEmpty;
    final len = controller.text.length;
    final overLimit = len > FinancialAiAdvisorService.maxQuestionChars;

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (len > 350)
          Padding(
            padding: const EdgeInsets.only(bottom: 6, right: 6),
            child: Text(
              '$len/${FinancialAiAdvisorService.maxQuestionChars}',
              textAlign: TextAlign.right,
              style: GoogleFonts.plusJakartaSans(
                fontSize: 11,
                color: overLimit ? AppColors.neoCoral : AppColors.textMuted,
              ),
            ),
          ),
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Expanded(
              child: AppTextField(
                key: const Key('report_ai_question_field'),
                controller: controller,
                hintText: hintText,
                textInputAction: TextInputAction.send,
                textCapitalization: TextCapitalization.sentences,
                onSubmitted: (_) { if (!generating && hasText) onSend(); },
              ),
            ),
            const SizedBox(width: 8),
            IconButton.filled(
              key: const Key('report_ai_send_btn'),
              style: IconButton.styleFrom(
                backgroundColor: generating
                    ? AppColors.canvasInputSearch
                    : (hasText ? AppColors.palette.neoChartreuse : AppColors.palette.neoChartreuse.withValues(alpha: 0.35)),
                foregroundColor: generating ? AppColors.textWhite : AppColors.textDarkPrimary,
                side: generating ? BorderSide(color: AppColors.canvasBorder) : BorderSide.none,
                minimumSize: const Size(48, 48),
              ),
              icon: Icon(generating ? Icons.stop_rounded : Icons.arrow_upward_rounded, size: 22),
              onPressed: generating ? onStop : (hasText ? onSend : null),
            ),
          ],
        ),
      ],
    );
  }
}
