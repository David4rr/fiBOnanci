import 'dart:async';
import 'dart:developer' as dev;

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../bloc/finance/finance_state.dart';
import '../../../core/formatters/app_currency.dart';
import '../../../core/l10n/locale_notifier.dart';
import '../../../core/smart_input/financial_ai_advisor_provider.dart';
import '../../../core/storage/voice_ai_settings_storage.dart';
import '../../../domain/services/financial_ai_advisor_service.dart';
import '../../../domain/services/financial_report_service.dart';
import '../../../l10n/app_localizations.dart';
import '../../theme/app_colors.dart';
import '../../widgets/common/common_widgets.dart';

class FinancialAiAdvisorSheet extends StatefulWidget {
  final FinanceState state;
  final FinancialReportData report;

  const FinancialAiAdvisorSheet({super.key, required this.state, required this.report});

  static Future<void> show(BuildContext context, {required FinanceState state, required FinancialReportData report}) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.canvasBg,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(28))),
      builder: (_) => FinancialAiAdvisorSheet(state: state, report: report),
    );
  }

  @override
  State<FinancialAiAdvisorSheet> createState() => _FinancialAiAdvisorSheetState();
}

class _FinancialAiAdvisorSheetState extends State<FinancialAiAdvisorSheet> {
  final TextEditingController _ctrl = TextEditingController();
  StreamSubscription<String>? _sub;
  String _answer = '';
  String _activeQuestion = '';
  bool _generating = false;
  String? _error;
  int _requestId = 0;

  @override
  void dispose() { _sub?.cancel(); _ctrl.dispose(); super.dispose(); }

  void _ask(String question, {bool clearInputOnSuccess = false}) {
    if (_generating) return;
    final String q;
    final String userPayload;
    try {
      q = FinancialAiAdvisorService.sanitizeQuestion(question);
      userPayload = FinancialAiAdvisorService.buildUserPayload(q);
    } on ArgumentError {
      return;
    }
    FocusManager.instance.primaryFocus?.unfocus();
    final localeCode = Localizations.localeOf(context).languageCode;
    final fmt = AppCurrency.of(context);
    final snapshot = FinancialAiAdvisorService.buildSnapshot(
      metrics: widget.state.metrics,
      subscriptions: widget.state.subscriptions,
      pockets: widget.state.pockets,
      report: widget.report,
      formatAmount: fmt.format,
      localeCode: localeCode,
    );
    final systemInstruction = FinancialAiAdvisorService.buildSystemInstruction(
      snapshot: snapshot,
      localeCode: localeCode,
    );

    final sentRaw = _ctrl.text;
    final reqId = ++_requestId;
    _sub?.cancel();
    setState(() { _activeQuestion = q; _answer = ''; _error = null; _generating = true; });

    _sub = FinancialAiAdvisorProvider.askStream(userPayload, systemInstruction: systemInstruction).listen(
      (chunk) { if (mounted && reqId == _requestId) setState(() => _answer += chunk); },
      onError: (Object e, StackTrace st) {
        dev.log('Advisor stream failed: ${e.runtimeType}', name: 'fibonanci.ui.advisor', error: e, stackTrace: st);
        if (mounted && reqId == _requestId) setState(() { _generating = false; _error = AppL10n.of(context).reportAiErr; });
      },
      onDone: () {
        if (!mounted || reqId != _requestId) return;
        final succeeded = _answer.trim().isNotEmpty && _error == null;
        if (succeeded && clearInputOnSuccess && _ctrl.text == sentRaw) _ctrl.clear();
        setState(() {
          _generating = false;
          if (!succeeded && _error == null) _error = AppL10n.of(context).reportAiErr;
        });
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppL10n.of(context);
    final isLocal = VoiceAiSettingsStorage.mode == 'local';
    final quickPrompts = [l10n.reportAiQuickEval, l10n.reportAiQuickLeak, l10n.reportAiQuickBills];
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return SafeArea(
      top: false,
      child: Padding(
        padding: EdgeInsets.fromLTRB(20, 12, 20, 16 + bottomInset),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Center(child: ModalGrabHandle()),
            const SizedBox(height: 12),
            ModalHeader(
              title: l10n.reportAiTitle,
              subtitle: isLocal ? l10n.reportAiSubLocal : l10n.reportAiSubGemini,
              onClose: () => Navigator.of(context).pop(),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: quickPrompts.map((q) => ActionChip(
                label: Text(q, style: GoogleFonts.plusJakartaSans(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.textWhite)),
                backgroundColor: AppColors.canvasInputSearch,
                side: BorderSide(color: AppColors.canvasBorder),
                shape: const StadiumBorder(),
                onPressed: _generating ? null : () => _ask(q),
              )).toList(),
            ),
            const SizedBox(height: 14),
            ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 110, maxHeight: 240),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppColors.canvasCardSurface,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: AppColors.canvasBorder),
                ),
                child: SingleChildScrollView(physics: const BouncingScrollPhysics(), child: _buildBody(l10n)),
              ),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: AppTextField(
                    key: const Key('report_ai_question_field'),
                    controller: _ctrl,
                    hintText: l10n.reportAiInputHint,
                  ),
                ),
                const SizedBox(width: 8),
                IconButton.filled(
                  key: const Key('report_ai_send_btn'),
                  style: IconButton.styleFrom(
                    backgroundColor: AppColors.textAccent,
                    foregroundColor: AppColors.textDarkPrimary,
                    minimumSize: const Size(48, 48),
                  ),
                  icon: _generating
                      ? SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.textDarkPrimary))
                      : const Icon(Icons.arrow_upward_rounded, size: 20),
                  onPressed: _generating ? null : () => _ask(_ctrl.text, clearInputOnSuccess: true),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBody(AppLocalizations l10n) {
    if (_error != null) return Text(_error!, style: GoogleFonts.plusJakartaSans(fontSize: 13, color: AppColors.neoCoral));
    if (_activeQuestion.isEmpty && _answer.isEmpty) {
      return Text(l10n.reportAiEmptyPrompt, style: GoogleFonts.plusJakartaSans(fontSize: 13, color: AppColors.textMuted, height: 1.45));
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(_activeQuestion, style: GoogleFonts.plusJakartaSans(fontSize: 12, fontWeight: FontWeight.w700, color: AppColors.textAccent)),
        const SizedBox(height: 6),
        SelectableText(_answer.isEmpty ? '...' : _answer, style: GoogleFonts.plusJakartaSans(fontSize: 13.5, color: AppColors.textWhite, height: 1.5)),
      ],
    );
  }
}
