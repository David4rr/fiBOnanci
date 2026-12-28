import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../core/l10n/locale_notifier.dart';
import '../../theme/app_colors.dart';

class CategoryColorPicker extends StatefulWidget {
  final String selectedColor;
  final ValueChanged<String> onColorChanged;

  const CategoryColorPicker({
    super.key,
    required this.selectedColor,
    required this.onColorChanged,
  });

  static const palette = [
    '#FF7052', '#F8BE68', '#D4F442', '#71D196',
    '#52B6F5', '#B284FA', '#F07EB0', '#94A3B8',
    '#10B981', '#14B8A6', '#06B6D4', '#3B82F6',
    '#6366F1', '#8B5CF6', '#F43F5E', '#D97706',
  ];

  static Color parseColor(String hex) {
    final cleaned = hex.replaceAll('#', '').trim();
    final val = int.tryParse('FF$cleaned', radix: 16);
    return val != null ? Color(val) : AppColors.neoChartreuse;
  }

  @override
  State<CategoryColorPicker> createState() => _CategoryColorPickerState();
}

class _CategoryColorPickerState extends State<CategoryColorPicker> {
  static final math.Random _rng = math.Random();
  bool _customHexOpen = false;
  late final TextEditingController _hexCtrl;

  @override
  void initState() {
    super.initState();
    _hexCtrl = TextEditingController(text: widget.selectedColor);
  }

  @override
  void didUpdateWidget(covariant CategoryColorPicker oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.selectedColor != widget.selectedColor && _hexCtrl.text.toUpperCase() != widget.selectedColor.toUpperCase()) {
      _hexCtrl.text = widget.selectedColor;
    }
  }

  @override
  void dispose() {
    _hexCtrl.dispose();
    super.dispose();
  }

  bool get _isValidHex => RegExp(r'^#?[0-9a-fA-F]{6}$').hasMatch(_hexCtrl.text.trim());

  void _onHexSubmitted(String val) {
    final clean = val.replaceAll('#', '').trim();
    if (RegExp(r'^[0-9a-fA-F]{6}$').hasMatch(clean)) {
      widget.onColorChanged('#${clean.toUpperCase()}');
    }
    setState(() {});
  }

  void _pickRandomColor() {
    HapticFeedback.selectionClick();
    final c = HSLColor.fromAHSL(1.0, _rng.nextDouble() * 360.0, 0.66 + _rng.nextDouble() * 0.22, 0.56 + _rng.nextDouble() * 0.14).toColor();
    String ch(double v) => (v * 255).round().toRadixString(16).padLeft(2, '0');
    final hex = '#${(ch(c.r) + ch(c.g) + ch(c.b)).toUpperCase()}';
    _hexCtrl.text = hex;
    widget.onColorChanged(hex);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppL10n.of(context);
    final accent = CategoryColorPicker.parseColor(widget.selectedColor);
    final toggleCol = _customHexOpen ? AppColors.textMuted : (AppColors.isDark ? accent : const Color(0xFF8C5200));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(l10n.catFlowColorLabel, style: GoogleFonts.plusJakartaSans(fontSize: 10.5, fontWeight: FontWeight.w600, color: AppColors.textMuted)),
            GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => setState(() => _customHexOpen = !_customHexOpen),
              child: Text(_customHexOpen ? l10n.catFlowHexClose : l10n.catFlowHexOpen, style: GoogleFonts.plusJakartaSans(fontSize: 10.5, fontWeight: FontWeight.w700, color: toggleCol)),
            ),
          ],
        ),
        const SizedBox(height: 10),
        SizedBox(
          height: 36,
          child: Row(
            children: [
              Expanded(
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  physics: const BouncingScrollPhysics(),
                  itemCount: CategoryColorPicker.palette.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 8),
                  itemBuilder: (_, i) {
                    final hex = CategoryColorPicker.palette[i];
                    final active = widget.selectedColor.toUpperCase() == hex.toUpperCase();
                    return GestureDetector(
                      key: Key('color_chip_$hex'),
                      behavior: HitTestBehavior.opaque,
                      onTap: () {
                        HapticFeedback.selectionClick();
                        _hexCtrl.text = hex;
                        widget.onColorChanged(hex);
                      },
                      child: Center(
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 180),
                          width: 30,
                          height: 30,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: CategoryColorPicker.parseColor(hex),
                            border: active ? Border.all(color: AppColors.textPrimary, width: 2.2) : null,
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
              const SizedBox(width: 8),
              GestureDetector(
                key: const Key('category_color_random_button'),
                behavior: HitTestBehavior.opaque,
                onTap: _pickRandomColor,
                child: Container(
                  width: 34,
                  height: 30,
                  decoration: BoxDecoration(
                    color: AppColors.canvasInputSearch,
                    borderRadius: BorderRadius.circular(15),
                    border: Border.all(color: AppColors.borderSubtle, width: 0.8),
                  ),
                  child: Icon(Icons.shuffle_rounded, size: 15, color: AppColors.textMuted),
                ),
              ),
            ],
          ),
        ),
        AnimatedSize(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
          child: !_customHexOpen
              ? const SizedBox.shrink()
              : Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                    decoration: BoxDecoration(
                      color: AppColors.canvasInputSearch,
                      borderRadius: BorderRadius.circular(13),
                      border: Border.all(color: _isValidHex ? accent : AppColors.neoCoral, width: 1.0),
                    ),
                    child: Row(
                      children: [
                        Container(width: 18, height: 18, decoration: BoxDecoration(shape: BoxShape.circle, color: accent)),
                        const SizedBox(width: 10),
                        Expanded(
                          child: TextField(
                            controller: _hexCtrl,
                            style: GoogleFonts.plusJakartaSans(fontSize: 12.5, fontWeight: FontWeight.w700, color: AppColors.textPrimary, fontFeatures: const [FontFeature.tabularFigures()]),
                            decoration: InputDecoration(
                              hintText: '#F8BE68',
                              hintStyle: GoogleFonts.plusJakartaSans(fontSize: 12, color: AppColors.textSubtle),
                              isDense: true,
                              border: InputBorder.none,
                            ),
                            onChanged: _onHexSubmitted,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
        ),
      ],
    );
  }
}
