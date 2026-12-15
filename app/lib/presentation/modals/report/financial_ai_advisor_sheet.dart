import 'dart:async';
import 'dart:developer' as dev;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../bloc/finance/finance_state.dart';
import '../../../core/formatters/app_currency.dart';
import '../../../core/l10n/locale_notifier.dart';
import '../../../core/smart_input/financial_ai_advisor_provider.dart';
import '../../../core/storage/voice_ai_settings_storage.dart';
import '../../../domain/services/financial_ai_advisor_service.dart';
import '../../../domain/services/financial_report_service.dart';
import '../../theme/app_colors.dart';
import '../../widgets/common/common_widgets.dart';
import 'financial_ai_composer_bar.dart';
import 'financial_ai_message_list.dart';

class FinancialAiAdvisorSheet extends StatefulWidget {
  final FinanceState state;
  final FinancialReportData report;
  final bool isExpandableSheet, isInlineSubPage;
  final VoidCallback? onClose;

  const FinancialAiAdvisorSheet({super.key, required this.state, required this.report, this.isExpandableSheet = false, this.isInlineSubPage = false, this.onClose});

  static Future<void> show(BuildContext context, {required FinanceState state, required FinancialReportData report}) =>
      showModalBottomSheet<void>(
        context: context, isScrollControlled: true, useSafeArea: true, enableDrag: false, backgroundColor: Colors.transparent,
        builder: (_) => FinancialAiAdvisorSheet(state: state, report: report, isExpandableSheet: true),
      );

  @override
  State<FinancialAiAdvisorSheet> createState() => _FinancialAiAdvisorSheetState();
}

class _FinancialAiAdvisorSheetState extends State<FinancialAiAdvisorSheet> {
  final _sheetKey = GlobalKey<ExpandableModalSheetState>();
  final _ctrl = TextEditingController();
  final _scrollCtrl = ScrollController();
  StreamSubscription<String>? _sub;
  List<AdvisorMessage> _messages = const [];
  bool _generating = false;
  int _requestId = 0;

  @override
  void initState() { super.initState(); _ctrl.addListener(_onTextChanged); }

  void _onTextChanged() { if (mounted) setState(() {}); }

  @override
  void dispose() {
    _sub?.cancel();
    _scrollCtrl.dispose();
    _ctrl.removeListener(_onTextChanged);
    _ctrl.dispose();
    super.dispose();
  }

  void _scrollToBottom({bool force = false}) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scrollCtrl.hasClients) return;
      final pos = _scrollCtrl.position;
      if (force || (pos.maxScrollExtent - pos.pixels) < 120) {
        _scrollCtrl.animateTo(pos.maxScrollExtent, duration: const Duration(milliseconds: 180), curve: Curves.easeOutCubic);
      }
    });
  }

  void _updateMessage(String id, AdvisorMessage Function(AdvisorMessage) transform) {
    final idx = _messages.indexWhere((m) => m.id == id);
    if (idx < 0) return;
    final next = [..._messages];
    next[idx] = transform(next[idx]);
    _messages = next;
  }

  void _stopGenerating() {
    if (!_generating) return;
    HapticFeedback.selectionClick();
    final activeId = 'msg_$_requestId';
    _requestId++;
    _sub?.cancel(); _sub = null;
    setState(() { _generating = false; _updateMessage(activeId, (m) => m.copyWith(isStreaming: false, isStopped: true)); });
  }

  void _resetChat() {
    HapticFeedback.selectionClick();
    _requestId++;
    _sub?.cancel(); _sub = null;
    setState(() { _generating = false; _messages = const []; });
  }

  void _ask(String question, {bool clearInputOnSuccess = false, String? replaceId}) {
    if (_generating) return;
    final String q, userPayload;
    try {
      q = FinancialAiAdvisorService.sanitizeQuestion(question);
      userPayload = FinancialAiAdvisorService.buildUserPayload(q);
    } on ArgumentError { return; }

    FocusManager.instance.primaryFocus?.unfocus();
    final localeCode = Localizations.localeOf(context).languageCode;
    final snapshot = FinancialAiAdvisorService.buildSnapshot(
      metrics: widget.state.metrics, subscriptions: widget.state.subscriptions, pockets: widget.state.pockets,
      report: widget.report, formatAmount: AppCurrency.of(context).format, localeCode: localeCode,
    );
    final systemInstruction = FinancialAiAdvisorService.buildSystemInstruction(snapshot: snapshot, localeCode: localeCode);

    final sentRaw = _ctrl.text;
    final reqId = ++_requestId;
    final msgId = 'msg_$reqId';
    _sub?.cancel();
    setState(() {
      _generating = true;
      final base = replaceId == null ? _messages : _messages.where((m) => m.id != replaceId).toList();
      _messages = [...base, AdvisorMessage(id: msgId, question: q, isStreaming: true)];
    });
    _scrollToBottom(force: true);

    _sub = FinancialAiAdvisorProvider.askStream(userPayload, systemInstruction: systemInstruction).listen(
      (chunk) { if (!mounted || reqId != _requestId) return; setState(() => _updateMessage(msgId, (m) => m.copyWith(answer: m.answer + chunk))); _scrollToBottom(); },
      onError: (Object e, StackTrace st) {
        dev.log('Advisor stream failed: ${e.runtimeType}', name: 'fibonanci.ui.advisor', error: e, stackTrace: st);
        final detail = e is AiProviderException ? [e.code, e.message].where((s) => s.trim().isNotEmpty).join(': ') : '';
        final suffix = detail.isEmpty ? '' : ' ($detail)';
        if (!mounted || reqId != _requestId) return;
        setState(() { _generating = false; _updateMessage(msgId, (m) => m.copyWith(isStreaming: false, error: '${AppL10n.of(context).reportAiErr}$suffix')); });
        _scrollToBottom(force: true);
      },
      onDone: () {
        if (!mounted || reqId != _requestId) return;
        final msg = _messages.where((m) => m.id == msgId).firstOrNull;
        final succeeded = msg != null && msg.answer.trim().isNotEmpty && msg.error == null;
        if (succeeded && clearInputOnSuccess && _ctrl.text == sentRaw) _ctrl.clear();
        setState(() { _generating = false; _updateMessage(msgId, (m) => m.copyWith(isStreaming: false, error: succeeded ? null : (m.error ?? AppL10n.of(context).reportAiErr))); });
        _scrollToBottom();
      },
    );
  }

  Widget _buildContent(BuildContext context, ScrollController scrollCtrl, {required bool handleBottomInset}) {
    final l10n = AppL10n.of(context);
    final isEn = l10n.localeName.startsWith('en');
    final isLocal = VoiceAiSettingsStorage.mode == 'local';
    final quickPrompts = [l10n.reportAiQuickEval, l10n.reportAiQuickLeak, l10n.reportAiQuickBills];
    final bottomInset = handleBottomInset ? MediaQuery.of(context).viewInsets.bottom : 0.0;

    final body = _messages.isEmpty
        ? FinancialAiEmptyView(subtitle: l10n.reportAiEmptyPrompt, quickPrompts: quickPrompts, onSelectPrompt: _ask, scrollController: scrollCtrl)
        : ListView.builder(controller: _scrollCtrl, physics: const BouncingScrollPhysics(), padding: const EdgeInsets.only(top: 8, bottom: 4), itemCount: _messages.length, itemBuilder: (_, i) => FinancialAiMessageBubble(message: _messages[i], isEn: isEn, onRetry: () => _ask(_messages[i].question, replaceId: _messages[i].id)));
    final isFull = widget.isExpandableSheet || widget.isInlineSubPage;
    return Padding(
      padding: EdgeInsets.fromLTRB(20, widget.isInlineSubPage ? 4 : 12, 20, 14 + bottomInset),
      child: Column(
        mainAxisSize: isFull ? MainAxisSize.max : MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (!widget.isInlineSubPage) ...[
            FinancialAiHeaderBar(
              title: l10n.reportAiTitle, subtitle: isLocal ? l10n.reportAiSubLocal : l10n.reportAiSubGemini,
              isEn: isEn, canReset: _messages.isNotEmpty, onReset: _resetChat, onClose: widget.onClose ?? () => Navigator.of(context).pop(),
              onDragStart: widget.isExpandableSheet ? (d) => _sheetKey.currentState?.handleHeaderDragStart(d) : null,
              onDragUpdate: widget.isExpandableSheet ? (d) => _sheetKey.currentState?.handleHeaderDragUpdate(d) : null,
              onDragEnd: widget.isExpandableSheet ? (d) => _sheetKey.currentState?.handleHeaderDragEnd(d) : null,
            ),
            Divider(height: 1, color: AppColors.dividerSubtle),
            const SizedBox(height: 8),
          ],
          if (isFull) Expanded(child: body) else Flexible(child: ConstrainedBox(constraints: const BoxConstraints(minHeight: 160, maxHeight: 340), child: body)),
          if (_messages.isNotEmpty) ...[
            const SizedBox(height: 8),
            Row(children: [
              Expanded(child: FinancialAiQuickChipBar(quickPrompts: quickPrompts, disabled: _generating, onSelectPrompt: _ask)),
              if (widget.isInlineSubPage) IconButton(key: const Key('report_ai_reset_btn'), tooltip: isEn ? 'New chat' : 'Obrolan baru', constraints: const BoxConstraints(minWidth: 38, minHeight: 38), onPressed: _resetChat, icon: Icon(Icons.refresh_rounded, size: 19, color: AppColors.textMuted)),
            ]),
          ],
          const SizedBox(height: 10),
          FinancialAiComposerBar(controller: _ctrl, hintText: l10n.reportAiInputHint, generating: _generating, onSend: () => _ask(_ctrl.text, clearInputOnSuccess: true), onStop: _stopGenerating),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (widget.isInlineSubPage) return _buildContent(context, _scrollCtrl, handleBottomInset: false);
    if (!widget.isExpandableSheet) return Material(color: AppColors.canvasBg, child: _buildContent(context, _scrollCtrl, handleBottomInset: true));
    return ExpandableModalSheet(key: _sheetKey, initialChildSize: 0.78, minChildSize: 0.35, maxChildSize: 1.0, snapSizes: const [0.78, 1.0], backgroundColor: AppColors.canvasBg, builder: (ctx, sc, _) => _buildContent(ctx, sc, handleBottomInset: false));
  }
}
