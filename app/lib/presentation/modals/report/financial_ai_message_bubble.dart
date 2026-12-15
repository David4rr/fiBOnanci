import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../theme/app_colors.dart';
import 'financial_ai_markdown_text.dart';
import 'financial_ai_message_list.dart';

class FinancialAiMessageBubble extends StatefulWidget {
  final AdvisorMessage message;
  final bool isEn;
  final VoidCallback onRetry;

  const FinancialAiMessageBubble({
    super.key,
    required this.message,
    required this.isEn,
    required this.onRetry,
  });

  @override
  State<FinancialAiMessageBubble> createState() => _FinancialAiMessageBubbleState();
}

class _FinancialAiMessageBubbleState extends State<FinancialAiMessageBubble> {
  bool _copied = false;

  Future<void> _copy(String text) async {
    HapticFeedback.selectionClick();
    await Clipboard.setData(ClipboardData(text: text));
    if (!mounted) return;
    setState(() => _copied = true);
    Future.delayed(const Duration(seconds: 2), () {
      if (mounted) setState(() => _copied = false);
    });
  }

  @override
  Widget build(BuildContext context) {
    final msg = widget.message;
    final baseStyle = GoogleFonts.plusJakartaSans(fontSize: 13.5, color: AppColors.textWhite, height: 1.55);
    return Padding(
      padding: const EdgeInsets.only(bottom: 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Align(
            alignment: Alignment.centerRight,
            child: ConstrainedBox(
              constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.78),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                decoration: BoxDecoration(
                  color: AppColors.surfaceSubtle,
                  borderRadius: const BorderRadius.only(
                    topLeft: Radius.circular(16),
                    topRight: Radius.circular(16),
                    bottomLeft: Radius.circular(16),
                    bottomRight: Radius.circular(4),
                  ),
                ),
                child: Text(
                  msg.question,
                  style: GoogleFonts.plusJakartaSans(fontSize: 13.5, fontWeight: FontWeight.w600, color: AppColors.textWhite, height: 1.4),
                ),
              ),
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Icon(Icons.auto_awesome_rounded, size: 13, color: AppColors.textAccent),
              const SizedBox(width: 6),
              Text('fiBOnanci', style: GoogleFonts.plusJakartaSans(fontSize: 11.5, fontWeight: FontWeight.w700, color: AppColors.textAccent)),
              if (msg.isStreaming && msg.answer.isNotEmpty) ...[
                const SizedBox(width: 8),
                SizedBox(width: 10, height: 10, child: CircularProgressIndicator(strokeWidth: 1.6, color: AppColors.textAccent)),
              ],
            ],
          ),
          const SizedBox(height: 6),
          if (msg.answer.isNotEmpty)
            buildAiFormattedText(msg.answer, baseStyle: baseStyle, boldColor: AppColors.textWhite, bulletColor: AppColors.textAccent)
          else if (msg.isStreaming)
            Row(
              children: [
                SizedBox(width: 13, height: 13, child: CircularProgressIndicator(strokeWidth: 1.8, color: AppColors.textMuted)),
                const SizedBox(width: 8),
                Text(widget.isEn ? 'Thinking...' : 'Menyusun jawaban...', style: GoogleFonts.plusJakartaSans(fontSize: 13, color: AppColors.textMuted)),
              ],
            )
          else if (msg.isStopped && msg.error == null)
            Text(
              widget.isEn ? 'Generation stopped.' : 'Jawaban dihentikan.',
              style: GoogleFonts.plusJakartaSans(fontSize: 12.5, color: AppColors.textMuted, fontStyle: FontStyle.italic),
            ),
          if (msg.isStopped && msg.answer.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                widget.isEn ? 'Stopped' : 'Dihentikan',
                style: GoogleFonts.plusJakartaSans(fontSize: 11, color: AppColors.textMuted, fontStyle: FontStyle.italic),
              ),
            ),
          if (msg.error != null) ...[
            const SizedBox(height: 6),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: AppColors.neoCoral.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.neoCoral.withValues(alpha: 0.35)),
              ),
              child: Row(
                children: [
                  Expanded(child: Text(msg.error!, style: GoogleFonts.plusJakartaSans(fontSize: 12.5, color: AppColors.neoCoral, height: 1.35))),
                  const SizedBox(width: 8),
                  TextButton.icon(
                    key: const Key('report_ai_retry_btn'),
                    style: TextButton.styleFrom(
                      foregroundColor: AppColors.textWhite,
                      minimumSize: const Size(44, 38),
                      padding: const EdgeInsets.symmetric(horizontal: 10),
                    ),
                    onPressed: widget.onRetry,
                    icon: const Icon(Icons.refresh_rounded, size: 16),
                    label: Text(widget.isEn ? 'Retry' : 'Coba lagi', style: GoogleFonts.plusJakartaSans(fontSize: 12, fontWeight: FontWeight.w700)),
                  ),
                ],
              ),
            ),
          ] else if (!msg.isStreaming && msg.answer.trim().isNotEmpty)
            Align(
              alignment: Alignment.centerLeft,
              child: InkWell(
                key: Key('report_ai_copy_${msg.id}'),
                borderRadius: BorderRadius.circular(8),
                onTap: () => _copy(msg.answer),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(_copied ? Icons.check_rounded : Icons.copy_rounded, size: 14, color: _copied ? AppColors.textAccent : AppColors.textMuted),
                      const SizedBox(width: 5),
                      Text(
                        _copied ? (widget.isEn ? 'Copied' : 'Tersalin') : (widget.isEn ? 'Copy' : 'Salin'),
                        style: GoogleFonts.plusJakartaSans(fontSize: 11.5, fontWeight: FontWeight.w600, color: _copied ? AppColors.textAccent : AppColors.textMuted),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
