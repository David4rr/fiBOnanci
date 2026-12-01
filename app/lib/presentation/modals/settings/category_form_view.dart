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
import 'category_form_preview.dart';
import 'category_icon_grid.dart';

/// Inline 4-node category builder (Name -> Icon -> Color -> Type) rendered
/// directly inside [SettingsCategorySection] without opening a nested modal.
class CategoryFormView extends StatefulWidget {
  final String initialType;
  final CategoryEntry? editingCategory;
  final VoidCallback onCancel;
  final void Function({required Rect? fromRect, required Color color, required String iconId, required String committedType, required String? createdName}) onCommitted;

  const CategoryFormView({super.key, required this.initialType, this.editingCategory, required this.onCancel, required this.onCommitted});

  @override
  State<CategoryFormView> createState() => _CategoryFormViewState();
}

class _CategoryFormViewState extends State<CategoryFormView> with SingleTickerProviderStateMixin {
  static const _appleCurve = Cubic(0.22, 1.0, 0.36, 1.0);
  late final TextEditingController _nameCtrl;
  late final AnimationController _mergeCtrl;
  final _mergedCapsuleKey = GlobalKey();
  late String _selectedType, _selectedColor, _selectedIcon;
  late int _step, _highestUnlocked;
  bool _isMerging = false;
  int _navDir = 1;

  bool get _isEditing => widget.editingCategory != null;

  @override
  void initState() {
    super.initState();
    final edit = widget.editingCategory;
    _nameCtrl = TextEditingController(text: edit?.name ?? '')..addListener(() => setState(() {}));
    _mergeCtrl = AnimationController(vsync: this, duration: const Duration(milliseconds: 240));
    _selectedType = edit?.type ?? widget.initialType;
    _selectedColor = edit?.colorHex ?? CategoryColorPicker.palette.first;
    _selectedIcon = edit?.iconName ?? 'category';
    _step = 0;
    _highestUnlocked = _isEditing ? 3 : 0;
  }

  @override
  void dispose() { _nameCtrl.dispose(); _mergeCtrl.dispose(); super.dispose(); }
  Color _parseColor(String hex) { final val = int.tryParse('FF${hex.replaceAll('#', '')}', radix: 16); return val != null ? Color(val) : AppColors.neoChartreuse; }

  void _goToStep(int next) {
    if (_isMerging) return;
    final clamped = next.clamp(0, 3);
    if (clamped == _step) return;
    HapticFeedback.selectionClick();
    setState(() { _navDir = clamped > _step ? 1 : -1; _step = clamped; if (_step > _highestUnlocked) _highestUnlocked = _step; });
  }

  void _handleBackStep() {
    if (_isMerging) return;
    if (_step > 0) { _goToStep(_step - 1); } else { widget.onCancel(); }
  }

  Rect? _globalRect(GlobalKey key) {
    final box = key.currentContext?.findRenderObject() as RenderBox?;
    return (box != null && box.hasSize) ? (box.localToGlobal(Offset.zero) & box.size) : null;
  }

  Future<void> _submit() async {
    if (_isMerging) return;
    final name = _nameCtrl.text.trim();
    if (name.isEmpty) { _goToStep(0); return; }
    setState(() => _isMerging = true);
    HapticFeedback.mediumImpact();
    await _mergeCtrl.forward();
    if (!mounted) return;

    final fromRect = _globalRect(_mergedCapsuleKey);
    final bloc = context.read<FinanceBloc>();
    if (_isEditing) {
      bloc.add(UpdateCategoryEvent(categoryId: widget.editingCategory!.id, name: name, colorHex: _selectedColor, iconName: _selectedIcon));
    } else {
      bloc.add(AddCategoryEvent(name: name, type: _selectedType, colorHex: _selectedColor, iconName: _selectedIcon));
    }
    widget.onCommitted(fromRect: fromRect, color: _parseColor(_selectedColor), iconId: _selectedIcon, committedType: _selectedType, createdName: _isEditing ? null : name);
  }

  Widget _navIconBtn(Key? key, IconData icon, Color iconColor, VoidCallback? onTap) => GestureDetector(
        key: key, behavior: HitTestBehavior.opaque, onTap: onTap,
        child: Container(
          width: 32, height: 32,
          decoration: BoxDecoration(color: AppColors.canvasInputSearch, borderRadius: BorderRadius.circular(10)),
          child: Icon(icon, size: icon == Icons.chevron_left_rounded ? 20 : 17, color: iconColor),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final l10n = AppL10n.of(context);
    final accent = _parseColor(_selectedColor);
    final canAdvance = _step > 0 || _nameCtrl.text.trim().isNotEmpty;
    final subtitle = switch (_step) { 0 => l10n.catFlowNamePrompt, 1 => l10n.catFlowIconPrompt, 2 => l10n.catFlowColorPrompt, _ => l10n.catFlowTypePrompt };

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(children: [
          _navIconBtn(const Key('settings_category_back_step'), Icons.chevron_left_rounded, AppColors.textWhite, _handleBackStep),
          const SizedBox(width: 12),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(_isEditing ? l10n.catFlowEditTitle : l10n.catFlowAddTitle, style: GoogleFonts.plusJakartaSans(fontSize: 15, fontWeight: FontWeight.w700, color: AppColors.textWhite)),
              Text(subtitle, style: GoogleFonts.plusJakartaSans(fontSize: 11.5, color: AppColors.textMuted)),
            ]),
          ),
          _navIconBtn(null, Icons.close_rounded, AppColors.textMuted, _isMerging ? null : widget.onCancel),
        ]),
        const SizedBox(height: 16),
        AnimatedBuilder(
          animation: _mergeCtrl,
          builder: (_, _) => CategoryFormPreview(
            currentStep: _step, highestUnlockedStep: _highestUnlocked, mergeProgress: _mergeCtrl.value,
            mergedCapsuleKey: _mergedCapsuleKey, name: _nameCtrl.text, iconId: _selectedIcon, accentColor: accent, type: _selectedType, onStepTap: _goToStep,
          ),
        ),
        const SizedBox(height: 18),
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 300),
          switchInCurve: _appleCurve,
          switchOutCurve: Curves.easeInCubic,
          transitionBuilder: (child, anim) => FadeTransition(opacity: anim, child: SlideTransition(position: Tween<Offset>(begin: Offset(0.06 * _navDir, 0), end: Offset.zero).animate(anim), child: child)),
          child: KeyedSubtree(key: ValueKey(_step), child: _buildStepBody(accent)),
        ),
        const SizedBox(height: 18),
        PrimaryActionButton(
          key: _step == 3 ? const Key('settings_save_category_button') : const Key('settings_category_next_button'),
          text: _step == 3 ? (_isEditing ? l10n.catFlowUpdateBtn : l10n.catFlowSaveBtn) : l10n.catFlowNextBtn,
          backgroundColor: accent,
          onPressed: (!canAdvance || _isMerging) ? null : (_step == 3 ? _submit : () => _goToStep(_step + 1)),
        ),
        if (_isEditing && _step < 3)
          Center(child: TextButton(key: const Key('settings_save_category_button'), onPressed: _isMerging ? null : _submit, child: Text(l10n.catFlowUpdateBtn, style: GoogleFonts.plusJakartaSans(fontSize: 12.5, fontWeight: FontWeight.w700, color: AppColors.textMuted)))),
      ],
    );
  }

  Widget _buildStepBody(Color accent) {
    final l10n = AppL10n.of(context);
    return switch (_step) {
      0 => AppTextField(key: const Key('settings_new_category_input'), controller: _nameCtrl, hintText: l10n.hintCategoryName, autofocus: true),
      1 => CategoryIconGrid(selectedIcon: _selectedIcon, accentColor: accent, onIconSelected: (id) => setState(() => _selectedIcon = id)),
      2 => CategoryColorPicker(selectedColor: _selectedColor, onColorChanged: (c) => setState(() => _selectedColor = c)),
      _ => Row(children: [
          _buildTypeOption('expense', l10n.txTypeExpense, Icons.arrow_upward_rounded, accent),
          const SizedBox(width: 10),
          _buildTypeOption('income', l10n.txTypeIncome, Icons.arrow_downward_rounded, accent),
        ]),
    };
  }

  Widget _buildTypeOption(String value, String label, IconData icon, Color accent) {
    final selected = _selectedType == value;
    return Expanded(
      child: GestureDetector(
        onTap: (_isEditing || _isMerging) ? null : () => setState(() => _selectedType = value),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 220), curve: _appleCurve, padding: const EdgeInsets.symmetric(vertical: 14),
          decoration: BoxDecoration(color: selected ? accent.withValues(alpha: 0.16) : AppColors.canvasInputSearch, borderRadius: BorderRadius.circular(14)),
          child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            Icon(icon, size: 16, color: selected ? accent : AppColors.textMuted), const SizedBox(width: 6),
            Text(label, style: GoogleFonts.plusJakartaSans(fontSize: 13, fontWeight: FontWeight.w700, color: selected ? accent : AppColors.textMuted)),
          ]),
        ),
      ),
    );
  }
}
