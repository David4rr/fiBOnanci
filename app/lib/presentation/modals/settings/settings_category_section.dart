import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';

import '../../../bloc/finance/finance_bloc.dart';
import '../../../bloc/finance/finance_event.dart';
import '../../../core/l10n/category_localizer.dart';
import '../../../core/l10n/locale_notifier.dart';
import '../../../data/database/app_database.dart';
import '../../theme/app_colors.dart';
import '../../widgets/common/common_widgets.dart';
import 'category_capsule_flight_overlay.dart';
import 'category_capsule_timeline.dart';
import 'category_form_view.dart';
import 'settings_budget_cycle_section.dart';

/// Settings tab for managing expense/income transaction categories inline
/// with pixel-precise, zero-gap shared-capsule flight into [CategoryCapsuleTimeline].
class SettingsCategorySection extends StatefulWidget {
  final List<CategoryEntry> categories;

  const SettingsCategorySection({super.key, required this.categories});

  @override
  State<SettingsCategorySection> createState() => _SettingsCategorySectionState();
}

class _SettingsCategorySectionState extends State<SettingsCategorySection> {
  final _timelineKey = GlobalKey();
  final Map<String, GlobalKey> _capsuleKeys = {};
  String _selectedType = 'expense';
  String? _selectedCategoryId, _pendingSelectName, _hiddenCategoryId, _pendingArrivalSelectId;
  ValueNotifier<Rect?>? _pendingTargetNotifier;
  VoidCallback? _activeFlightCancel;
  Timer? _flightFallbackTimer;
  bool _isFormOpen = false;
  CategoryEntry? _editingCategory;

  @override
  void dispose() { _flightFallbackTimer?.cancel(); _activeFlightCancel?.call(); super.dispose(); }
  GlobalKey _keyFor(String id) => _capsuleKeys.putIfAbsent(id, () => GlobalKey());
  Rect? _rectOf(GlobalKey? key) {
    final box = key?.currentContext?.findRenderObject() as RenderBox?;
    return (box != null && box.hasSize) ? (box.localToGlobal(Offset.zero) & box.size) : null;
  }

  @override
  void didUpdateWidget(covariant SettingsCategorySection oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_pendingSelectName != null && widget.categories.length > oldWidget.categories.length) {
      final match = widget.categories.where((c) => !c.isDeleted && c.type == _selectedType && c.name == _pendingSelectName).lastOrNull;
      if (match != null) {
        _pendingArrivalSelectId = match.id;
        _pendingSelectName = null;
        if (_pendingTargetNotifier != null) {
          _hiddenCategoryId = match.id;
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (!mounted) return;
            _resolveTargetNotifier(match.id);
          });
        } else {
          _selectedCategoryId = match.id;
        }
      }
    }
  }

  void _resolveTargetNotifier(String? capsuleId) {
    _flightFallbackTimer?.cancel();
    _flightFallbackTimer = null;
    final notifier = _pendingTargetNotifier;
    if (notifier == null || notifier.value != null) return;
    final capsuleRect = capsuleId != null ? _rectOf(_capsuleKeys[capsuleId]) : null;
    final timelineRect = _rectOf(_timelineKey);
    final resolved = capsuleRect ?? (timelineRect != null ? Rect.fromCenter(center: timelineRect.center, width: 54, height: 66) : null);
    _pendingTargetNotifier = null;
    if (resolved == null) { _activeFlightCancel?.call(); _activeFlightCancel = null; return; }
    notifier.value = resolved;
  }

  void _openAdd() => setState(() { _editingCategory = null; _isFormOpen = true; });
  void _openEdit(CategoryEntry cat) => setState(() { _editingCategory = cat; _isFormOpen = true; });

  void _onFlightArrive() {
    _activeFlightCancel = null;
    if (!mounted) return;
    setState(() {
      _hiddenCategoryId = null;
      if (_pendingArrivalSelectId != null) { _selectedCategoryId = _pendingArrivalSelectId; _pendingArrivalSelectId = null; }
    });
  }

  void _handleCommitted({required Rect? fromRect, required Color color, required String iconId, required String committedType, required String? createdName}) {
    final overlay = Overlay.maybeOf(context, rootOverlay: true);
    final editId = _editingCategory?.id;
    ValueNotifier<Rect?>? notifier;

    if (overlay != null && fromRect != null) {
      notifier = ValueNotifier<Rect?>(null);
      _pendingTargetNotifier = notifier;
      _activeFlightCancel = CategoryCapsuleFlightOverlay.fly(
        overlay: overlay, fromRect: fromRect, targetNotifier: notifier, color: color, iconId: iconId, onArrive: _onFlightArrive,
      );
      if (editId == null) {
        _flightFallbackTimer?.cancel();
        _flightFallbackTimer = Timer(const Duration(milliseconds: 180), () {
          if (mounted && _pendingTargetNotifier == notifier) _resolveTargetNotifier(_pendingArrivalSelectId);
        });
      }
    }

    setState(() {
      _selectedType = committedType;
      if (createdName != null) _pendingSelectName = createdName;
      if (editId != null) _pendingArrivalSelectId = editId;
      _selectedCategoryId = null; _hiddenCategoryId = editId; _isFormOpen = false; _editingCategory = null;
    });

    if (editId != null && notifier != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) { if (mounted) _resolveTargetNotifier(editId); });
    }
  }

  Future<void> _confirmDelete(BuildContext context, CategoryEntry cat) async {
    final l10n = AppL10n.of(context);
    final catName = CategoryLocalizer.entry(context, cat);
    final ok = await AppConfirmationDialog.show(
      context,
      title: l10n.catDeleteConfirmTitle,
      content: l10n.catDeleteConfirmBody(catName),
      confirmText: l10n.txDeleteConfirm,
    );
    if (ok == true && context.mounted) {
      context.read<FinanceBloc>().add(DeleteCategoryEvent(cat.id));
      if (_selectedCategoryId == cat.id) setState(() => _selectedCategoryId = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppL10n.of(context);
    final allActive = widget.categories.where((c) => !c.isDeleted).toList();
    final filtered = allActive.where((c) => c.type == _selectedType).toList();

    return ListView(
      physics: const BouncingScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(24, 12, 24, 48),
      children: [
        if (_isFormOpen)
          CategoryFormView(
            key: ValueKey('form_${_editingCategory?.id ?? 'new'}'),
            initialType: _selectedType,
            editingCategory: _editingCategory,
            onCancel: () => setState(() { _isFormOpen = false; _editingCategory = null; }),
            onCommitted: _handleCommitted,
          )
        else ...[
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(children: [
                SettingsStyle.flatChip(key: const Key('settings_cat_type_expense'), label: l10n.txTypeExpense, selected: _selectedType == 'expense', onTap: () => setState(() => _selectedType = 'expense')),
                const SizedBox(width: 8),
                SettingsStyle.flatChip(key: const Key('settings_cat_type_income'), label: l10n.txTypeIncome, selected: _selectedType == 'income', onTap: () => setState(() => _selectedType = 'income')),
              ]),
              GestureDetector(
                key: const Key('settings_add_category_toggle'),
                behavior: HitTestBehavior.opaque,
                onTap: _openAdd,
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
                  decoration: BoxDecoration(color: AppColors.neoChartreuse.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(10)),
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    const Icon(Icons.add_rounded, size: 15, color: AppColors.neoChartreuse),
                    const SizedBox(width: 4),
                    Text(l10n.catAddBtn.replaceFirst('+ ', ''), style: SettingsStyle.accent.copyWith(fontSize: 12)),
                  ]),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          CategoryCapsuleTimeline(
            key: _timelineKey,
            categories: filtered,
            selectedCategoryId: _selectedCategoryId,
            hiddenCategoryId: _hiddenCategoryId,
            capsuleKeyBuilder: _keyFor,
            onSelectCategory: (id) => setState(() => _selectedCategoryId = _selectedCategoryId == id ? null : id),
            onEditCategory: _openEdit,
            onDeleteCategory: (cat) => _confirmDelete(context, cat),
          ),
        ],
      ],
    );
  }
}
