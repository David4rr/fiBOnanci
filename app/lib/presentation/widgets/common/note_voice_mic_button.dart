import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../../core/l10n/locale_notifier.dart';
import '../../../core/smart_input/smart_input_bridge.dart';
import '../../theme/app_colors.dart';
import 'app_snack_bar.dart';

/// Compact inline microphone button for dictating directly into a note field.
class NoteVoiceMicButton extends StatefulWidget {
  final TextEditingController controller;
  final String? locale;
  final ValueChanged<String>? onTextChanged;

  const NoteVoiceMicButton({
    super.key,
    required this.controller,
    this.locale,
    this.onTextChanged,
  });

  /// Appends [dictated] to [base] with a single separating space when needed.
  static String composeNoteText(String base, String dictated) {
    final clean = dictated.trim();
    if (clean.isEmpty) return base;
    final trimmedBase = base.trimRight();
    if (trimmedBase.isEmpty) return clean;
    return '$trimmedBase $clean';
  }

  @override
  State<NoteVoiceMicButton> createState() => _NoteVoiceMicButtonState();
}

class _NoteVoiceMicButtonState extends State<NoteVoiceMicButton> {
  static _NoteVoiceMicButtonState? _activeOwner;

  bool _isListening = false;
  int _sessionId = 0;
  String _baseText = '';

  String _resolveLocale(BuildContext context) {
    final explicit = widget.locale?.trim();
    if (explicit != null && explicit.isNotEmpty) return explicit;
    return AppL10n.of(context).localeName.startsWith('en') ? 'en-US' : 'id-ID';
  }

  void _applyText(String dictated) {
    final next = NoteVoiceMicButton.composeNoteText(_baseText, dictated);
    if (next == widget.controller.text) return;
    widget.controller.value = TextEditingValue(
      text: next,
      selection: TextSelection.collapsed(offset: next.length),
    );
    widget.onTextChanged?.call(next);
  }

  void _deactivate({bool showReset = true}) {
    _sessionId++;
    if (identical(_activeOwner, this)) _activeOwner = null;
    if (showReset && _isListening && mounted) {
      setState(() => _isListening = false);
    } else {
      _isListening = false;
    }
  }

  void _handleSpeechEvent(int session, Map<String, dynamic> event) {
    if (!mounted || session != _sessionId || !_isListening) return;
    final type = event['type'] as String? ?? '';
    final text = (event['text'] as String? ?? '').trim();

    if (type == 'partial') {
      if (text.isNotEmpty) _applyText(text);
    } else if (type == 'final') {
      if (text.isNotEmpty) _applyText(text);
      _deactivate();
    } else if (type == 'unavailable') {
      _deactivate();
      _showUnavailable(AppL10n.of(context).noteVoiceUnavailableMsg);
    } else if (type == 'error') {
      final code = (event['code'] as num?)?.toInt();
      final reason = event['reason'] as String?;
      _deactivate();
      if (reason == 'permission_denied') {
        _showUnavailable(AppL10n.of(context).noteVoicePermissionDeniedMsg);
      } else if (code != 6 && code != 7) {
        // Android ERROR_SPEECH_TIMEOUT (6) and ERROR_NO_MATCH (7) indicate silence.
        _showUnavailable(AppL10n.of(context).noteVoiceFailedMsg);
      }
    }
  }

  void _showUnavailable(String message) {
    if (!mounted) return;
    final l10n = AppL10n.of(context);
    AppSnackBar.showWarning(context, l10n.noteVoiceUnavailableTitle, message: message);
  }

  Future<void> _toggle() async {
    HapticFeedback.selectionClick();
    if (_isListening) {
      if (identical(_activeOwner, this)) {
        await SmartInputBridge.stopHeadlessListening();
      }
      return;
    }

    final previous = _activeOwner;
    if (previous != null && !identical(previous, this)) {
      previous._deactivate();
    }

    _baseText = widget.controller.text;
    final session = ++_sessionId;
    _activeOwner = this;
    setState(() => _isListening = true);

    if (SmartInputBridge.hasVoiceOverride) {
      final spoken = await SmartInputBridge.invokeVoiceOverride();
      if (!mounted || session != _sessionId) return;
      if (spoken != null && spoken.trim().isNotEmpty) _applyText(spoken);
      _deactivate();
      return;
    }

    final status = await SmartInputBridge.startHeadlessListening(
      locale: _resolveLocale(context),
      onEvent: (event) => _handleSpeechEvent(session, event),
    );
    if (!mounted || session != _sessionId) return;
    if (status != 'STARTED' && status != 'PERMISSION_REQUESTED') {
      _deactivate();
      final l10n = AppL10n.of(context);
      final isMissing = status == 'UNAVAILABLE' || status == 'MISSING_PLUGIN';
      _showUnavailable(isMissing ? l10n.noteVoiceUnavailableMsg : l10n.noteVoiceFailedMsg);
    }
  }

  @override
  void dispose() {
    if (identical(_activeOwner, this)) {
      _activeOwner = null;
      SmartInputBridge.cancelHeadlessListening();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppL10n.of(context);
    final tooltip = _isListening ? l10n.noteVoiceStopTooltip : l10n.noteVoiceTooltip;
    final accent = AppColors.textAccent;

    return Tooltip(
      message: tooltip,
      child: Semantics(
        button: true,
        label: tooltip,
        child: InkResponse(
          onTap: _toggle,
          radius: 20,
          child: SizedBox(
            width: 44,
            height: 44,
            child: Center(
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 160),
                width: 30,
                height: 30,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: _isListening ? accent.withValues(alpha: 0.14) : Colors.transparent,
                  border: _isListening
                      ? Border.all(color: accent.withValues(alpha: 0.55), width: 1.0)
                      : null,
                ),
                child: Icon(
                  _isListening ? Icons.graphic_eq_rounded : Icons.mic_none_rounded,
                  size: 19,
                  color: _isListening ? accent : AppColors.textMuted,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
