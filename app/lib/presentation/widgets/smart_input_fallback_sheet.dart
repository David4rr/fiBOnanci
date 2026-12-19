import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../../core/l10n/locale_notifier.dart';
import '../../core/smart_input/smart_input_bridge.dart';
import '../../core/smart_input/smart_transaction_parser.dart';
import '../../core/storage/voice_input_preferences_storage.dart';
import '../../data/database/app_database.dart';
import '../theme/app_colors.dart';
import '../theme/app_typography.dart';
import 'common/common_widgets.dart';
import 'smart_nominal_highlight_controller.dart';
import 'smart_voice_chip_strip.dart';
import 'smart_voice_confirm_view.dart';

export 'smart_voice_confirm_view.dart' show VoiceQuickResult;

/// Minimalist Obsidian Voice sheet with optional in-place 1-tap confirmation (Option A).
class SmartInputFallbackSheet extends StatefulWidget {
  final SmartInputSource source;
  final bool confirmInPlace;
  final String? profileId;
  final List<WalletEntry> wallets;
  final List<CategoryEntry> categories;
  final List<TransactionEntry> recentTransactions;

  const SmartInputFallbackSheet({
    super.key, required this.source, this.confirmInPlace = false,
    this.profileId, this.wallets = const [], this.categories = const [], this.recentTransactions = const [],
  });

  static Future<String?> show(BuildContext context, SmartInputSource source) => showModalBottomSheet<String>(
      context: context, isScrollControlled: true, backgroundColor: Colors.transparent, elevation: 0,
      builder: (_) => SmartInputFallbackSheet(source: source));

  static Future<VoiceQuickResult?> showConfirm(BuildContext context, {required String profileId, required List<WalletEntry> wallets, required List<CategoryEntry> categories, List<TransactionEntry> recentTransactions = const []}) =>
      showModalBottomSheet<VoiceQuickResult>(
        context: context, isScrollControlled: true, backgroundColor: Colors.transparent, elevation: 0,
        builder: (_) => SmartInputFallbackSheet(source: SmartInputSource.voice, confirmInPlace: true, profileId: profileId, wallets: wallets, categories: categories, recentTransactions: recentTransactions));

  @override
  State<SmartInputFallbackSheet> createState() => _SmartInputFallbackSheetState();
}

class _SmartInputFallbackSheetState extends State<SmartInputFallbackSheet> {
  final _controller = NominalHighlightController();
  bool _isListening = false, _showKeyboard = false, _showDefaultPicker = false, _isParsing = false;
  double _rms = 0.0;
  String _transcript = '';
  String? _defaultWalletId, _parseError;
  SmartTransactionDraft? _confirmDraft;
  Timer? _autoDoneTimer;

  @override
  void initState() {
    super.initState();
    if (widget.confirmInPlace) _loadDefaultWallet();
    if (widget.source == SmartInputSource.voice) { _startVoice(); } else { _showKeyboard = true; }
  }

  Future<void> _loadDefaultWallet() async {
    await VoiceInputPreferencesStorage.load();
    final pid = widget.profileId;
    if (!mounted || pid == null) return;
    final saved = VoiceInputPreferencesStorage.getDefaultWalletId(pid);
    final valid = saved != null && widget.wallets.any((w) => !w.isDeleted && w.id == saved) ? saved : null;
    if (mounted) setState(() => _defaultWalletId = valid);
  }

  Future<void> _startVoice() async {
    setState(() { _isListening = true; _rms = 0.2; });
    final status = await SmartInputBridge.startHeadlessListening(onEvent: (event) {
      if (!mounted) return;
      final type = event['type'] as String? ?? '', text = (event['text'] as String? ?? '').trim();
      if (type == 'partial') {
        setState(() { _transcript = text; _controller.text = text; });
      } else if (type == 'final') {
        setState(() { _isListening = false; _rms = 0.0; if (text.isNotEmpty) { _transcript = text; _controller.text = text; } });
        if (_transcript.isNotEmpty) { _autoDoneTimer?.cancel(); _autoDoneTimer = Timer(const Duration(milliseconds: 280), _submit); }
      } else if (type == 'rms') {
        setState(() => _rms = ((((event['rms'] as num?)?.toDouble() ?? 0.0) + 2.0) / 12.0).clamp(0.05, 1.0));
      } else if (type == 'unavailable' || type == 'error') {
        setState(() { _isListening = false; _rms = 0.0; });
      }
    });
    if (mounted && status != 'STARTED' && status != 'PERMISSION_REQUESTED') setState(() => _isListening = false);
  }

  @override
  void dispose() {
    _autoDoneTimer?.cancel();
    SmartInputBridge.cancelHeadlessListening();
    _controller.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final text = (_showKeyboard ? _controller.text : _transcript).trim();
    if (text.isEmpty || _isParsing) return;
    HapticFeedback.mediumImpact();
    if (!widget.confirmInPlace) { Navigator.pop(context, text); return; }
    setState(() { _isParsing = true; _parseError = null; });
    final draft = SmartTransactionParser.parse(
      rawText: text, source: SmartInputSource.voice, wallets: widget.wallets,
      categories: widget.categories, preferredWalletId: _defaultWalletId, recentTransactions: widget.recentTransactions,
    );
    if (mounted) setState(() { _isParsing = false; _confirmDraft = draft; _showDefaultPicker = false; });
  }

  Future<void> _setDefaultWallet(String? walletId) async {
    setState(() { _defaultWalletId = walletId; _showDefaultPicker = false; });
    final pid = widget.profileId;
    if (pid != null) await VoiceInputPreferencesStorage.setDefaultWalletId(pid, walletId);
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;
    return IPhoneViewportContainer(
      child: Padding(
        padding: EdgeInsets.fromLTRB(16, 0, 16, 20 + bottomInset),
        child: Container(
          padding: const EdgeInsets.fromLTRB(22, 20, 22, 22),
          decoration: BoxDecoration(color: AppColors.canvasCardSurface, borderRadius: BorderRadius.circular(28), border: Border.all(color: AppColors.canvasBorder)),
          child: AnimatedSize(
            duration: const Duration(milliseconds: 220), curve: Curves.easeOutCubic,
            child: _confirmDraft != null
                ? SmartVoiceConfirmView(
                    initialDraft: _confirmDraft!, wallets: widget.wallets, categories: widget.categories,
                    onConfirm: (d) => Navigator.pop(context, VoiceQuickResult(draft: d)),
                    onEditFull: (d) => Navigator.pop(context, VoiceQuickResult(draft: d, openFullEditor: true)),
                    onClose: () => Navigator.pop(context),
                  )
                : _buildCaptureBody(context),
          ),
        ),
      ),
    );
  }

  Widget _buildCaptureBody(BuildContext context) {
    final l10n = AppL10n.of(context);
    final hasText = (_showKeyboard ? _controller.text : _transcript).trim().isNotEmpty;
    final ringSize = 76.0 + (_isListening ? (_rms * 26.0) : 0.0);
    final activeWallets = widget.wallets.where((w) => !w.isDeleted).toList();
    final defName = activeWallets.where((w) => w.id == _defaultWalletId).map((w) => w.name).firstOrNull;
    return Column(mainAxisSize: MainAxisSize.min, children: [
      Row(children: [
        Container(width: 8, height: 8, decoration: BoxDecoration(shape: BoxShape.circle, color: _isListening ? AppColors.neoChartreuse : AppColors.textMuted)),
        const SizedBox(width: 8),
        Text(_isListening ? l10n.voiceListening : l10n.voiceInputTitle, style: AppTypography.listSubtitle.copyWith(fontSize: 12.5, fontWeight: FontWeight.w600, color: AppColors.textMuted)),
        const Spacer(),
        GestureDetector(onTap: () => setState(() => _showKeyboard = !_showKeyboard), child: Icon(_showKeyboard ? Icons.mic_none_rounded : Icons.keyboard_alt_outlined, size: 19, color: AppColors.textMuted)),
        const SizedBox(width: 14),
        GestureDetector(onTap: () => Navigator.pop(context), child: Icon(Icons.close_rounded, size: 19, color: AppColors.textMuted)),
      ]),
      const SizedBox(height: 24),
      if (!_showKeyboard) ...[
        GestureDetector(
          onTap: () => _isListening ? SmartInputBridge.stopHeadlessListening() : _startVoice(),
          child: SizedBox(width: 104, height: 104, child: Center(child: AnimatedContainer(
            duration: const Duration(milliseconds: 120), width: ringSize, height: ringSize,
            decoration: BoxDecoration(shape: BoxShape.circle, color: AppColors.neoChartreuse.withValues(alpha: _isListening ? 0.12 : 0.04)),
            child: Center(child: Container(
              width: 60, height: 60,
              decoration: BoxDecoration(shape: BoxShape.circle, color: _isListening ? AppColors.neoChartreuse : AppColors.canvasInputSearch, border: Border.all(color: AppColors.neoChartreuse, width: 1.4)),
              child: Icon(_isListening ? Icons.graphic_eq_rounded : Icons.mic_rounded, color: _isListening ? AppColors.textDarkPrimary : AppColors.neoChartreuse, size: 26),
            )),
          ))),
        ),
        const SizedBox(height: 16),
        _transcript.isEmpty
            ? Text(AppL10n.of(context).smartInputSpeakHint, textAlign: TextAlign.center, style: AppTypography.listSubtitle.copyWith(fontSize: 14, color: AppColors.textMuted))
            : Text.rich(NominalHighlightController.buildHighlightedSpan(_transcript, AppTypography.listTitle.copyWith(fontSize: 16, fontWeight: FontWeight.w600)), textAlign: TextAlign.center),
      ] else
        AppTextField(controller: _controller, maxLines: 2, hintText: AppL10n.of(context).smartInputTypeHint, onChanged: (v) => setState(() => _transcript = v)),
      if (widget.confirmInPlace && activeWallets.isNotEmpty) ...[
        const SizedBox(height: 14),
        GestureDetector(
          key: const Key('voice_default_wallet_trigger'), behavior: HitTestBehavior.opaque,
          onTap: () { HapticFeedback.selectionClick(); setState(() => _showDefaultPicker = !_showDefaultPicker); },
          child: Text(defName != null ? '$defName ▾' : '${l10n.voiceNoDefault} ▾', style: AppTypography.listSubtitle.copyWith(fontSize: 12, color: AppColors.textMuted)),
        ),
        if (_showDefaultPicker) ...[
          const SizedBox(height: 10),
          SmartVoiceChipStrip(options: [
            SmartVoiceChipOption(label: l10n.voiceNoDefault, selected: _defaultWalletId == null, onTap: () => _setDefaultWallet(null)),
            for (final w in activeWallets) SmartVoiceChipOption(label: w.name, selected: _defaultWalletId == w.id, onTap: () => _setDefaultWallet(w.id)),
          ]),
        ],
      ],
      if (_parseError != null) ...[const SizedBox(height: 12), Text(_parseError!, textAlign: TextAlign.center, maxLines: 2, overflow: TextOverflow.ellipsis, style: AppTypography.listSubtitle.copyWith(fontSize: 12, color: AppColors.neoCoral))],
      if (hasText) ...[const SizedBox(height: 16), PrimaryActionButton(key: const Key('smart_input_continue_btn'), text: AppL10n.of(context).smartInputContinue, isLoading: _isParsing, onPressed: _submit)],
    ]);
  }
}
