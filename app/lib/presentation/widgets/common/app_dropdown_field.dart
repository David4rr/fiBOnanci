import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../theme/app_colors.dart';
import '../../theme/app_typography.dart';

/// Data model for a single selectable row in [AppDropdownField].
class AppDropdownOption<T> {
  final T value;
  final String label;
  final Widget? leading;
  final Widget? trailing;
  final Color? accentColor;
  final Key? itemKey;

  const AppDropdownOption({required this.value, required this.label, this.leading, this.trailing, this.accentColor, this.itemKey});
}

/// Reusable, calm, minimalist 120fps Apple-standard dropdown selector with
/// GPU-composited scale + glide animation and automatic upward flip near screen edges.
class AppDropdownField<T> extends StatefulWidget {
  final T? value;
  final List<AppDropdownOption<T>> options;
  final String hintText;
  final ValueChanged<T> onChanged;
  final EdgeInsetsGeometry padding;
  final double borderRadius;
  final Color? backgroundColor;
  final Color? borderColor;

  const AppDropdownField({
    super.key, required this.value, required this.options, required this.hintText, required this.onChanged,
    this.padding = const EdgeInsets.symmetric(horizontal: 16, vertical: 13), this.borderRadius = 16,
    this.backgroundColor, this.borderColor,
  });

  @override
  State<AppDropdownField<T>> createState() => _AppDropdownFieldState<T>();
}

class _AppDropdownFieldState<T> extends State<AppDropdownField<T>> with SingleTickerProviderStateMixin {
  static const _appleCurve = Cubic(0.22, 1.0, 0.36, 1.0);
  final _portalCtrl = OverlayPortalController();
  final _link = LayerLink();
  final _triggerKey = GlobalKey();
  late final AnimationController _animCtrl;
  double _triggerWidth = 280;
  double _maxMenuHeight = 248;
  bool _openUpward = false;
  bool _isOpen = false;

  @override
  void initState() { super.initState(); _animCtrl = AnimationController(vsync: this, duration: const Duration(milliseconds: 240), reverseDuration: const Duration(milliseconds: 180)); }
  @override
  void dispose() { _animCtrl.dispose(); super.dispose(); }

  void _toggle() {
    if (_isOpen) { _close(); return; }
    if (widget.options.isEmpty) return;
    final box = _triggerKey.currentContext?.findRenderObject() as RenderBox?;
    if (box != null && box.hasSize) {
      _triggerWidth = box.size.width;
      final topLeft = box.localToGlobal(Offset.zero);
      final mq = MediaQuery.of(context);
      final spaceBelow = (mq.size.height - mq.viewInsets.bottom - mq.padding.bottom) - (topLeft.dy + box.size.height) - 12;
      final spaceAbove = topLeft.dy - mq.padding.top - 12;
      _openUpward = spaceBelow < 180 && spaceAbove > spaceBelow;
      _maxMenuHeight = (_openUpward ? spaceAbove : spaceBelow).clamp(110.0, 248.0);
    }
    HapticFeedback.selectionClick();
    setState(() => _isOpen = true);
    _portalCtrl.show();
    _animCtrl.forward(from: 0.0);
  }

  void _close({T? selectValue, bool hasSelection = false}) {
    if (!_isOpen) return;
    if (hasSelection) { HapticFeedback.selectionClick(); widget.onChanged(selectValue as T); }
    _animCtrl.reverse().then((_) {
      if (!mounted) return;
      _portalCtrl.hide();
      setState(() => _isOpen = false);
    });
  }

  @override
  Widget build(BuildContext context) {
    final selected = widget.options.where((o) => o.value == widget.value).firstOrNull;
    final bg = widget.backgroundColor ?? AppColors.canvasInputSearch;
    final border = widget.borderColor ?? AppColors.canvasBorder;

    return CompositedTransformTarget(
      link: _link,
      child: OverlayPortal(
        controller: _portalCtrl,
        overlayChildBuilder: _buildOverlay,
        child: GestureDetector(
          key: _triggerKey,
          behavior: HitTestBehavior.opaque,
          onTap: _toggle,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200), curve: _appleCurve, padding: widget.padding,
            decoration: BoxDecoration(
              color: bg, borderRadius: BorderRadius.circular(widget.borderRadius),
              border: Border.all(color: _isOpen ? AppColors.textMuted.withValues(alpha: 0.45) : border, width: 0.8),
            ),
            child: Row(children: [
              if (selected != null) ...[
                if (selected.leading != null) ...[selected.leading!, const SizedBox(width: 10)],
                Expanded(child: Text(selected.label, style: AppTypography.listTitle, overflow: TextOverflow.ellipsis)),
                if (selected.trailing != null) ...[const SizedBox(width: 6), selected.trailing!],
              ] else
                Expanded(child: Text(widget.hintText, style: AppTypography.listSubtitle)),
              AnimatedRotation(
                turns: _isOpen ? 0.5 : 0.0, duration: const Duration(milliseconds: 240), curve: _appleCurve,
                child: Icon(Icons.expand_more_rounded, size: 20, color: AppColors.textMuted),
              ),
            ]),
          ),
        ),
      ),
    );
  }

  Widget _buildOverlay(BuildContext context) {
    return Stack(children: [
      Positioned.fill(
        child: GestureDetector(
          behavior: HitTestBehavior.opaque, onTap: () => _close(),
          child: AnimatedBuilder(animation: _animCtrl, builder: (_, _) => ColoredBox(color: Colors.black.withValues(alpha: 0.24 * _animCtrl.value))),
        ),
      ),
      CompositedTransformFollower(
        link: _link, showWhenUnlinked: false,
        targetAnchor: _openUpward ? Alignment.topLeft : Alignment.bottomLeft,
        followerAnchor: _openUpward ? Alignment.bottomLeft : Alignment.topLeft,
        offset: Offset(0, _openUpward ? -6 : 6),
        child: AnimatedBuilder(
          animation: _animCtrl,
          builder: (ctx, child) {
            final t = _appleCurve.transform(_animCtrl.value);
            return Opacity(
              opacity: t.clamp(0.0, 1.0),
              child: Transform.translate(
                offset: Offset(0, lerpDouble(_openUpward ? 8.0 : -8.0, 0.0, t)!),
                child: Transform.scale(scale: lerpDouble(0.95, 1.0, t)!, alignment: _openUpward ? Alignment.bottomCenter : Alignment.topCenter, child: child),
              ),
            );
          },
          child: RepaintBoundary(
            child: Material(
              color: Colors.transparent,
              child: Container(
                width: _triggerWidth,
                constraints: BoxConstraints(maxHeight: _maxMenuHeight),
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: AppColors.canvasCardSurface,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: AppColors.canvasBorder.withValues(alpha: 0.7), width: 0.8),
                ),
                child: ListView.builder(
                  padding: EdgeInsets.zero, shrinkWrap: true, physics: const BouncingScrollPhysics(),
                  itemCount: widget.options.length,
                  itemBuilder: (_, i) => _buildOptionItem(widget.options[i]),
                ),
              ),
            ),
          ),
        ),
      ),
    ]);
  }

  Widget _buildOptionItem(AppDropdownOption<T> opt) {
    final isSelected = opt.value == widget.value;
    final accent = opt.accentColor ?? AppColors.neoChartreuse;
    return GestureDetector(
      key: opt.itemKey,
      behavior: HitTestBehavior.opaque,
      onTap: () => _close(selectValue: opt.value, hasSelection: true),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
        decoration: BoxDecoration(color: isSelected ? accent.withValues(alpha: 0.12) : Colors.transparent, borderRadius: BorderRadius.circular(12)),
        child: Row(children: [
          if (opt.leading != null) ...[opt.leading!, const SizedBox(width: 10)],
          Expanded(child: Text(opt.label, style: AppTypography.listTitle.copyWith(fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500), overflow: TextOverflow.ellipsis)),
          if (opt.trailing != null) ...[const SizedBox(width: 6), opt.trailing!],
          if (isSelected) ...[const SizedBox(width: 6), Icon(Icons.check_rounded, size: 16, color: accent)],
        ]),
      ),
    );
  }
}
