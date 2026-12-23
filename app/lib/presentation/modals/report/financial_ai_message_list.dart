import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../theme/app_colors.dart';
import '../../widgets/common/status_bar_blur_scroll_host.dart';

export 'financial_ai_message_bubble.dart';

class AdvisorMessage {
  final String id;
  final String question;
  final String? llmPrompt;
  final String answer;
  final String? error;
  final bool isStreaming;
  final bool isStopped;

  const AdvisorMessage({
    required this.id,
    required this.question,
    this.llmPrompt,
    this.answer = '',
    this.error,
    this.isStreaming = false,
    this.isStopped = false,
  });

  AdvisorMessage copyWith({
    String? answer,
    String? error,
    bool clearError = false,
    bool? isStreaming,
    bool? isStopped,
  }) =>
      AdvisorMessage(
        id: id,
        question: question,
        llmPrompt: llmPrompt,
        answer: answer ?? this.answer,
        error: clearError ? null : (error ?? this.error),
        isStreaming: isStreaming ?? this.isStreaming,
        isStopped: isStopped ?? this.isStopped,
      );
}

class FinancialAiEmptyView extends StatelessWidget {
  final String subtitle;
  final List<String> quickPrompts;
  final ValueChanged<int> onSelectPromptIndex;
  final ScrollController? scrollController;

  const FinancialAiEmptyView({
    super.key,
    required this.subtitle,
    required this.quickPrompts,
    required this.onSelectPromptIndex,
    this.scrollController,
  });

  static const _icons = [
    Icons.analytics_outlined,
    Icons.water_drop_outlined,
    Icons.receipt_long_outlined,
  ];

  @override
  Widget build(BuildContext context) {
    return ListView(
      controller: scrollController,
      padding: EdgeInsets.fromLTRB(0, 8 + FloatingTopBarInset.topOf(context), 0, 8),
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 4, 4, 16),
          child: Text(
            subtitle,
            style: GoogleFonts.plusJakartaSans(fontSize: 13.5, color: AppColors.textMuted, height: 1.5),
          ),
        ),
        for (var i = 0; i < quickPrompts.length; i++) ...[
          if (i > 0) const SizedBox(height: 8),
          Material(
            color: AppColors.canvasCardSurface,
            borderRadius: BorderRadius.circular(14),
            child: InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: () { HapticFeedback.selectionClick(); onSelectPromptIndex(i); },
              child: Container(
                constraints: const BoxConstraints(minHeight: 50),
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: AppColors.canvasBorder),
                ),
                child: Row(
                  children: [
                    Icon(_icons[i % _icons.length], size: 18, color: AppColors.textAccent),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        quickPrompts[i],
                        style: GoogleFonts.plusJakartaSans(fontSize: 13.5, fontWeight: FontWeight.w600, color: AppColors.textWhite),
                      ),
                    ),
                    Icon(Icons.arrow_forward_rounded, size: 16, color: AppColors.textMuted),
                  ],
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }
}

class FinancialAiQuickChipBar extends StatelessWidget {
  final List<String> quickPrompts;
  final bool disabled;
  final ValueChanged<int> onSelectPromptIndex;

  const FinancialAiQuickChipBar({
    super.key,
    required this.quickPrompts,
    required this.disabled,
    required this.onSelectPromptIndex,
  });

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: 36,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: quickPrompts.length,
        separatorBuilder: (_, _) => const SizedBox(width: 8),
        itemBuilder: (_, i) => InkWell(
          borderRadius: BorderRadius.circular(999),
          onTap: disabled ? null : () { HapticFeedback.selectionClick(); onSelectPromptIndex(i); },
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: AppColors.canvasInputSearch,
              borderRadius: BorderRadius.circular(999),
              border: Border.all(color: AppColors.canvasBorder),
            ),
            child: Text(
              quickPrompts[i],
              style: GoogleFonts.plusJakartaSans(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: disabled ? AppColors.textMuted : AppColors.textWhite,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
