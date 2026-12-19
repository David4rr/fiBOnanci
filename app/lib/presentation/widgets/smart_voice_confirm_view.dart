import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/formatters/app_currency.dart';
import '../../core/formatters/rupiah_input_formatter.dart';
import '../../core/l10n/category_localizer.dart';
import '../../core/l10n/locale_notifier.dart';
import '../../core/smart_input/smart_transaction_draft.dart';
import '../../data/database/app_database.dart';
import '../theme/app_colors.dart';
import '../theme/app_typography.dart';
import 'common/common_widgets.dart';
import 'smart_voice_chip_strip.dart';

class VoiceQuickResult {
  final SmartTransactionDraft draft;
  final bool openFullEditor;
  const VoiceQuickResult({required this.draft, this.openFullEditor = false});
}

/// Minimalist cardless 1-tap confirmation view rendered inside the Voice sheet.
class SmartVoiceConfirmView extends StatefulWidget {
  final SmartTransactionDraft initialDraft;
  final List<WalletEntry> wallets;
  final List<CategoryEntry> categories;
  final ValueChanged<SmartTransactionDraft> onConfirm;
  final ValueChanged<SmartTransactionDraft> onEditFull;
  final VoidCallback onClose;

  const SmartVoiceConfirmView({
    super.key,
    required this.initialDraft,
    required this.wallets,
    required this.categories,
    required this.onConfirm,
    required this.onEditFull,
    required this.onClose,
  });

  @override
  State<SmartVoiceConfirmView> createState() => _SmartVoiceConfirmViewState();
}

enum _PickerMode { none, wallet, destWallet, category }

class _SmartVoiceConfirmViewState extends State<SmartVoiceConfirmView> {
  late double _amount;
  late String _type;
  late String? _walletId, _destWalletId, _categoryId, _notes;
  late bool _usedDefault;
  bool _editingAmount = false;
  _PickerMode _picker = _PickerMode.none;
  final _amountCtrl = TextEditingController();

  @override
  void initState() {
    super.initState();
    final d = widget.initialDraft;
    _amount = (d.amount != null && d.amount!.isFinite && d.amount! > 0) ? d.amount! : 0.0;
    _type = d.type;
    _walletId = d.walletId;
    _destWalletId = d.destinationWalletId;
    _categoryId = d.categoryId;
    _notes = d.notes;
    _usedDefault = d.usedDefaultWallet;
  }

  @override
  void dispose() { _amountCtrl.dispose(); super.dispose(); }

  bool get _isTransfer => _type == 'transfer';
  bool get _canSave => _amount > 0 && _walletId != null && (_isTransfer ? (_destWalletId != null && _destWalletId != _walletId) : _categoryId != null);

  SmartTransactionDraft _buildDraft() => SmartTransactionDraft(
        amount: _amount > 0 ? _amount : null, type: _type, walletId: _walletId,
        destinationWalletId: _destWalletId, categoryId: _categoryId, notes: _notes,
        rawText: widget.initialDraft.rawText, source: widget.initialDraft.source,
        confidence: widget.initialDraft.confidence, usedAiFallback: widget.initialDraft.usedAiFallback,
        usedDefaultWallet: _usedDefault,
      );

  String? _walletName(String? id) => widget.wallets.where((w) => w.id == id).map((w) => w.name).firstOrNull;
  String? _categoryName(BuildContext context, String? id) =>
      widget.categories.where((c) => c.id == id).map((c) => CategoryLocalizer.entry(context, c)).firstOrNull;

  void _toggleAmountEdit() {
    if (_editingAmount) { setState(() => _editingAmount = false); return; }
    _amountCtrl.text = _amount > 0 ? AppCurrency.formatInputOf(context, _amount) : '';
    setState(() { _editingAmount = true; _picker = _PickerMode.none; });
  }

  void _togglePicker(_PickerMode target) {
    HapticFeedback.selectionClick();
    setState(() { _editingAmount = false; _picker = _picker == target ? _PickerMode.none : target; });
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppL10n.of(context);
    final fmt = AppCurrency.of(context);
    final typeLabel = _isTransfer ? l10n.txTypeTransfer : (_type == 'income' ? l10n.txTypeIncome : l10n.txTypeExpense);
    final amountColor = _isTransfer ? AppColors.neoCyan : (_type == 'income' ? AppColors.neoMint : AppColors.neoCoral);
    final wallets = widget.wallets.where((w) => !w.isDeleted).toList();
    final cats = widget.categories.where((c) => !c.isDeleted && c.type == _type).toList();

    return Column(mainAxisSize: MainAxisSize.min, children: [
      Row(children: [
        Text(typeLabel, style: AppTypography.listSubtitle.copyWith(fontSize: 12.5, fontWeight: FontWeight.w600, color: AppColors.textMuted)),
        const Spacer(),
        GestureDetector(key: const Key('voice_confirm_edit_full'), onTap: () => widget.onEditFull(_buildDraft()), child: Icon(Icons.edit_outlined, size: 19, color: AppColors.textMuted)),
        const SizedBox(width: 14),
        GestureDetector(onTap: widget.onClose, child: Icon(Icons.close_rounded, size: 19, color: AppColors.textMuted)),
      ]),
      const SizedBox(height: 18),
      if (_editingAmount)
        SizedBox(
          width: 210,
          child: TextField(
            key: const Key('voice_confirm_amount_input'), controller: _amountCtrl, autofocus: true,
            keyboardType: TextInputType.number, inputFormatters: [RupiahInputFormatter()], textAlign: TextAlign.center,
            style: AppTypography.cardMetricValue.copyWith(fontSize: 30, color: amountColor),
            decoration: InputDecoration(isDense: true, border: InputBorder.none, hintText: '0', hintStyle: AppTypography.cardMetricValue.copyWith(fontSize: 30, color: AppColors.textMuted)),
            onChanged: (v) => setState(() => _amount = AppCurrency.parseInputOf(context, v)),
            onSubmitted: (_) => setState(() => _editingAmount = false),
          ),
        )
      else
        GestureDetector(
          key: const Key('voice_confirm_amount_tap'), onTap: _toggleAmountEdit,
          child: Text(
            _amount > 0 ? fmt.format(_amount) : l10n.voiceAmountPlaceholder,
            style: AppTypography.cardMetricValue.copyWith(fontSize: 32, color: _amount > 0 ? amountColor : AppColors.textMuted),
          ),
        ),
      const SizedBox(height: 10),
      _buildMetaRow(context),
      if (_picker != _PickerMode.none) ...[const SizedBox(height: 14), _buildPickerStrip(context, wallets, cats)],
      const SizedBox(height: 22),
      PrimaryActionButton(
        key: const Key('voice_confirm_save_btn'), text: l10n.voiceSaveBtn,
        onPressed: _canSave ? () { HapticFeedback.mediumImpact(); widget.onConfirm(_buildDraft()); } : null,
      ),
    ]);
  }

  Widget _buildMetaRow(BuildContext context) {
    final l10n = AppL10n.of(context);
    final baseStyle = AppTypography.listSubtitle.copyWith(fontSize: 13.5, color: AppColors.textWhite);
    final sep = Text('  ·  ', style: AppTypography.listSubtitle.copyWith(fontSize: 13.5, color: AppColors.textMuted));
    if (_isTransfer) {
      final src = _walletName(_walletId), dst = _walletName(_destWalletId);
      return Wrap(alignment: WrapAlignment.center, crossAxisAlignment: WrapCrossAlignment.center, children: [
        _metaTap(const Key('voice_confirm_src_wallet'), src ?? l10n.voicePickOrigin, missing: src == null, onTap: () => _togglePicker(_PickerMode.wallet), style: baseStyle),
        Text('  →  ', style: AppTypography.listSubtitle.copyWith(fontSize: 13.5, color: AppColors.textMuted)),
        _metaTap(const Key('voice_confirm_dst_wallet'), dst ?? l10n.voicePickDest, missing: dst == null, onTap: () => _togglePicker(_PickerMode.destWallet), style: baseStyle),
      ]);
    }
    final cat = _categoryName(context, _categoryId), wal = _walletName(_walletId);
    final walLabel = wal == null ? l10n.voicePickWallet : (_usedDefault ? l10n.voiceWalletDefaultTag(wal) : wal);
    return Wrap(alignment: WrapAlignment.center, crossAxisAlignment: WrapCrossAlignment.center, runSpacing: 4, children: [
      if (_notes != null && _notes!.trim().isNotEmpty) ...[Text(_notes!, style: baseStyle.copyWith(color: AppColors.textMuted)), sep],
      _metaTap(const Key('voice_confirm_category'), cat ?? l10n.voicePickCategory, missing: cat == null, onTap: () => _togglePicker(_PickerMode.category), style: baseStyle),
      sep,
      _metaTap(const Key('voice_confirm_wallet'), walLabel, missing: wal == null, onTap: () => _togglePicker(_PickerMode.wallet), style: baseStyle),
    ]);
  }

  Widget _metaTap(Key key, String text, {required bool missing, required VoidCallback onTap, required TextStyle style}) =>
      GestureDetector(
        key: key, behavior: HitTestBehavior.opaque, onTap: onTap,
        child: Text(text, style: style.copyWith(color: missing ? AppColors.textAccent : style.color, fontWeight: missing ? FontWeight.w700 : FontWeight.w500)),
      );

  Widget _buildPickerStrip(BuildContext context, List<WalletEntry> wallets, List<CategoryEntry> cats) {
    if (_picker == _PickerMode.category) {
      return SmartVoiceChipStrip(options: [
        for (final c in cats) SmartVoiceChipOption(label: CategoryLocalizer.entry(context, c), selected: c.id == _categoryId, onTap: () => setState(() { _categoryId = c.id; _picker = _PickerMode.none; })),
      ]);
    }
    final isDest = _picker == _PickerMode.destWallet;
    final excludeId = isDest ? _walletId : (_isTransfer ? _destWalletId : null);
    return SmartVoiceChipStrip(options: [
      for (final w in wallets.where((w) => w.id != excludeId))
        SmartVoiceChipOption(label: w.name, selected: isDest ? w.id == _destWalletId : w.id == _walletId, onTap: () => setState(() {
          if (isDest) { _destWalletId = w.id; } else { _walletId = w.id; _usedDefault = false; }
          _picker = _PickerMode.none;
        })),
    ]);
  }
}
