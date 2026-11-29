import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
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
    '#D4F442', '#10B981', '#14B8A6', '#06B6D4',
    '#3B82F6', '#6366F1', '#8B5CF6', '#A855F7',
    '#EC4899', '#F43F5E', '#EF4444', '#F97316',
    '#F59E0B', '#D97706', '#78716C', '#64748B',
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
  bool _customHexOpen = false;
  late final TextEditingController _hexCtrl;

  @override
  void initState() {
    super.initState();
    _hexCtrl = TextEditingController(text: widget.selectedColor);
  }

  @override
  void dispose() {
    _hexCtrl.dispose();
    super.dispose();
  }

  static final math.Random _rng = math.Random();

  void _onHexSubmitted(String val) {
    final clean = val.replaceAll('#', '').trim();
    if (RegExp(r'^[0-9a-fA-F]{6}$').hasMatch(clean)) {
      widget.onColorChanged('#${clean.toUpperCase()}');
    }
  }

  void _pickRandomColor() {
    HapticFeedback.selectionClick();
    final hue = _rng.nextDouble() * 360.0;
    final sat = 0.66 + _rng.nextDouble() * 0.22;
    final light = 0.56 + _rng.nextDouble() * 0.14;
    final c = HSLColor.fromAHSL(1.0, hue, sat, light).toColor();
    final r = (c.r * 255).round().toRadixString(16).padLeft(2, '0');
    final g = (c.g * 255).round().toRadixString(16).padLeft(2, '0');
    final b = (c.b * 255).round().toRadixString(16).padLeft(2, '0');
    final hex = '#${(r + g + b).toUpperCase()}';
    _hexCtrl.text = hex;
    widget.onColorChanged(hex);
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'PILIH WARNA',
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w700,
                color: AppColors.textSubtle,
                letterSpacing: 0.8,
              ),
            ),
            Row(
              children: [
                GestureDetector(
                  key: const Key('category_color_random_button'),
                  behavior: HitTestBehavior.opaque,
                  onTap: _pickRandomColor,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.shuffle_rounded, size: 12, color: AppColors.textMuted),
                      const SizedBox(width: 4),
                      Text(
                        'Random',
                        style: TextStyle(fontSize: 10, fontWeight: FontWeight.w600, color: AppColors.textMuted),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () => setState(() => _customHexOpen = !_customHexOpen),
                  child: const Text(
                    '# Custom HEX',
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w600,
                      color: AppColors.neoChartreuse,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
        const SizedBox(height: 8),
        if (_customHexOpen) ...[
          Row(
            children: [
              Container(
                width: 20,
                height: 20,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: CategoryColorPicker.parseColor(widget.selectedColor),
                  border: Border.all(color: AppColors.borderSubtle, width: 1.5),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: TextField(
                  controller: _hexCtrl,
                  style: TextStyle(fontSize: 12, color: AppColors.textPrimary, fontFamily: 'monospace'),
                  decoration: InputDecoration(
                    hintText: 'Misal: #FF6B6B',
                    hintStyle: TextStyle(fontSize: 12, color: AppColors.textMuted),
                    isDense: true,
                    contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    filled: true,
                    fillColor: AppColors.canvasInputSearch,
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: BorderSide.none),
                  ),
                  onChanged: _onHexSubmitted,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
        ],
        Wrap(
          spacing: 7,
          runSpacing: 7,
          children: CategoryColorPicker.palette.map((hex) {
            final active = widget.selectedColor.toUpperCase() == hex.toUpperCase();
            return GestureDetector(
              key: Key('color_chip_$hex'),
              onTap: () {
                _hexCtrl.text = hex;
                widget.onColorChanged(hex);
              },
              child: Container(
                width: 20,
                height: 20,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: CategoryColorPicker.parseColor(hex),
                  border: active ? Border.all(color: AppColors.textPrimary, width: 2.2) : null,
                ),
              ),
            );
          }).toList(),
        ),
      ],
    );
  }
}
