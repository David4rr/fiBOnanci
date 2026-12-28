import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../bloc/finance/finance_bloc.dart';
import '../../../bloc/finance/finance_event.dart';
import '../../../core/l10n/locale_notifier.dart';
import '../../../data/database/app_database.dart';
import '../../theme/app_colors.dart';
import '../../widgets/common/common_widgets.dart';
import 'category_color_picker.dart';
import 'category_flow_tree_math.dart';
import 'category_icon_grid.dart';
import 'category_live_orb_stage.dart';

/// Interactive single-screen category builder with live meaningful stem preview
/// and zero-gap shared-element flight straight into [CategoryCapsuleTimeline].
class CategoryFormView extends StatefulWidget {
  final String initialType;
  final CategoryEntry? editingCategory;
  final bool canDelete;
  final VoidCallback onCancel;
  final VoidCallback? onDelete;
  final void Function({required Rect? fromRect, required Color color, required String iconId, required String committedType, required String? createdName}) onCommitted;

  const CategoryFormView({
    super.key,
    required this.initialType,
    this.editingCategory,
    this.canDelete = true,
    required this.onCancel,
    this.onDelete,
    required this.onCommitted,
  });

  @override
  State<CategoryFormView> createState() => _CategoryFormViewState();
}

class _CategoryFormViewState extends State<CategoryFormView> {
  final _mergedOrbKey = GlobalKey();
  late final TextEditingController _nameCtrl;
  late String _selectedType, _selectedColor, _selectedIcon;
  bool _isCommitting = false;

  bool get _isEditing => widget.editingCategory != null;

  @override
  void initState() {
    super.initState();
    final edit = widget.editingCategory;
    _nameCtrl = TextEditingController(text: edit?.name ?? '')..addListener(() => setState(() {}));
    _selectedType = edit?.type ?? widget.initialType;
    _selectedColor = edit?.colorHex ?? CategoryColorPicker.palette[1];
    _selectedIcon = edit?.iconName ?? 'category';
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    super.dispose();
  }

  Rect? _globalRect(GlobalKey key) {
    final box = key.currentContext?.findRenderObject() as RenderBox?;
    return (box != null && box.hasSize) ? (box.localToGlobal(Offset.zero) & box.size) : null;
  }

  void _submit() {
    if (_isCommitting) return;
    final name = _nameCtrl.text.trim();
    if (name.isEmpty) return;
    setState(() => _isCommitting = true);
    HapticFeedback.mediumImpact();

    final fromRect = _globalRect(_mergedOrbKey);
    final bloc = context.read<FinanceBloc>();
    if (_isEditing) {
      bloc.add(UpdateCategoryEvent(categoryId: widget.editingCategory!.id, name: name, colorHex: _selectedColor, iconName: _selectedIcon));
    } else {
      bloc.add(AddCategoryEvent(name: name, type: _selectedType, colorHex: _selectedColor, iconName: _selectedIcon));
    }
    widget.onCommitted(
      fromRect: fromRect,
      color: CategoryColorPicker.parseColor(_selectedColor),
      iconId: _selectedIcon,
      committedType: _selectedType,
      createdName: _isEditing ? null : name,
    );
  }

  Widget _navBtn(Key? key, IconData icon, Color iconColor, VoidCallback? onTap) => GestureDetector(
    key: key,
    behavior: HitTestBehavior.opaque,
    onTap: onTap,
    child: Container(
      width: 34,
      height: 34,
      decoration: BoxDecoration(color: AppColors.canvasInputSearch, borderRadius: BorderRadius.circular(11)),
      child: Icon(icon, size: icon == Icons.chevron_left_rounded ? 20 : 17, color: iconColor),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final l10n = AppL10n.of(context);
    final state = context.watch<FinanceBloc>().state;
    final accent = CategoryColorPicker.parseColor(_selectedColor);
    final isLightAccent = ThemeData.estimateBrightnessForColor(accent) == Brightness.light;
    final onAccent = isLightAccent ? const Color(0xFF141008) : Colors.white;
    final canSave = _nameCtrl.text.trim().isNotEmpty && !_isCommitting;

    final typeCats = state.categories.where((c) => !c.isDeleted && c.type == _selectedType).toList();
    final tree = CategoryFlowTreeData.build(categories: typeCats, transactions: state.transactions);
    final editStats = _isEditing ? tree.byId[widget.editingCategory!.id] : null;

    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Row(children: [
        _navBtn(const Key('settings_category_back_step'), Icons.chevron_left_rounded, AppColors.textWhite, _isCommitting ? null : widget.onCancel),
        const SizedBox(width: 12),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(_isEditing ? l10n.catFlowEditTitle : l10n.catFlowAddTitle, style: GoogleFonts.plusJakartaSans(fontSize: 17, fontWeight: FontWeight.w800, color: AppColors.textWhite, letterSpacing: -0.3)),
          Text(_isEditing ? l10n.catFlowEditSub : l10n.catFlowAddSub, maxLines: 1, overflow: TextOverflow.ellipsis, style: GoogleFonts.plusJakartaSans(fontSize: 10.8, color: AppColors.textMuted)),
        ])),
        _navBtn(null, Icons.close_rounded, AppColors.textMuted, _isCommitting ? null : widget.onCancel),
      ]),
      const SizedBox(height: 18),
      CategoryLiveOrbStage(
        orbKey: _mergedOrbKey, name: _nameCtrl.text, iconId: _selectedIcon, accentColor: accent, type: _selectedType,
        isEditing: _isEditing, existingTxCount: editStats?.txCount ?? 0, existingShare: editStats?.share ?? 0.0, tier: editStats?.tier ?? CategoryBranchTier.unused,
      ),
      const SizedBox(height: 18),
      Row(children: [_typePill('expense', l10n.txTypeExpense, AppColors.neoCoral), const SizedBox(width: 8), _typePill('income', l10n.txTypeIncome, AppColors.neoMint)]),
      const SizedBox(height: 16),
      Text(l10n.catFlowStepName, style: GoogleFonts.plusJakartaSans(fontSize: 10.5, fontWeight: FontWeight.w600, color: AppColors.textMuted)),
      const SizedBox(height: 6),
      AppTextField(key: const Key('settings_new_category_input'), controller: _nameCtrl, hintText: l10n.hintCategoryName),
      const SizedBox(height: 16),
      CategoryColorPicker(selectedColor: _selectedColor, onColorChanged: (c) => setState(() => _selectedColor = c)),
      const SizedBox(height: 16),
      CategoryIconGrid(selectedIcon: _selectedIcon, accentColor: accent, onIconSelected: (id) => setState(() => _selectedIcon = id)),
      const SizedBox(height: 18),
      Row(children: [
        Expanded(
          child: SizedBox(height: 50, child: OutlinedButton(
            style: OutlinedButton.styleFrom(side: BorderSide(color: AppColors.canvasBorder), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16))),
            onPressed: _isCommitting ? null : widget.onCancel,
            child: Text(l10n.txCancel, style: GoogleFonts.plusJakartaSans(fontSize: 13, fontWeight: FontWeight.w600, color: AppColors.textMuted)),
          )),
        ),
        const SizedBox(width: 10),
        Expanded(
          flex: 2,
          child: SizedBox(height: 50, child: ElevatedButton(
            key: const Key('settings_save_category_button'),
            style: ElevatedButton.styleFrom(backgroundColor: accent, disabledBackgroundColor: accent.withValues(alpha: 0.35), elevation: 0, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16))),
            onPressed: canSave ? _submit : null,
            child: Text(_isEditing ? l10n.catFlowUpdateBtn : l10n.catFlowSaveBtn, style: GoogleFonts.plusJakartaSans(fontSize: 13, fontWeight: FontWeight.w800, color: canSave ? onAccent : onAccent.withValues(alpha: 0.55))),
          )),
        ),
      ]),
      if (_isEditing && widget.onDelete != null && widget.canDelete) ...[
        const SizedBox(height: 12),
        SlideToDeleteButton(label: l10n.catFlowSlideDelete, onSlideComplete: widget.onDelete!),
      ],
    ]);
  }

  Widget _typePill(String value, String label, Color col) {
    final selected = _selectedType == value;
    final bright = col.computeLuminance() > 0.45;
    return Expanded(
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: (_isEditing || _isCommitting) ? null : () { HapticFeedback.selectionClick(); setState(() => _selectedType = value); },
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
            color: selected ? col : AppColors.canvasInputSearch,
            borderRadius: BorderRadius.circular(13),
            border: Border.all(color: selected ? col : AppColors.borderSubtle, width: 0.9),
          ),
          child: Center(child: Text(label, style: GoogleFonts.plusJakartaSans(fontSize: 12, fontWeight: selected ? FontWeight.w800 : FontWeight.w500, color: selected ? (bright ? const Color(0xFF0C0E12) : Colors.white) : AppColors.textMuted))),
        ),
      ),
    );
  }
}
