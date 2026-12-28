import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../data/database/app_database.dart';
import '../theme/app_colors.dart';
import '../widgets/common/common_widgets.dart';

class SettleModeBar extends StatelessWidget {
  final bool isEn;
  final bool isBarter;
  final ValueChanged<bool> onChanged;

  const SettleModeBar({
    super.key,
    required this.isEn,
    required this.isBarter,
    required this.onChanged,
  });

  Widget _tab(String label, bool active, VoidCallback onTap, Key key) => Expanded(
        child: GestureDetector(
          key: key,
          behavior: HitTestBehavior.opaque,
          onTap: () { HapticFeedback.selectionClick(); onTap(); },
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 160),
            padding: const EdgeInsets.symmetric(vertical: 9),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: active ? AppColors.textAccent : Colors.transparent,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(
              label,
              style: GoogleFonts.plusJakartaSans(
                fontSize: 12.5,
                fontWeight: FontWeight.w700,
                color: active ? AppColors.textDarkPrimary : AppColors.textMuted,
              ),
            ),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: AppColors.canvasInputSearch,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          _tab(isEn ? 'Cash / Transfer' : 'Uang Balik', !isBarter, () => onChanged(false), const Key('settle_mode_cash')),
          _tab(isEn ? 'Offset / Treated' : 'Impas / Dibayarin', isBarter, () => onChanged(true), const Key('settle_mode_barter')),
        ],
      ),
    );
  }
}

class SettleBarterFields extends StatelessWidget {
  final bool isEn;
  final List<CategoryEntry> expenseCategories;
  final String? selectedCategoryId;
  final ValueChanged<String?> onCategoryChanged;
  final TextEditingController noteController;

  const SettleBarterFields({
    super.key,
    required this.isEn,
    required this.expenseCategories,
    required this.selectedCategoryId,
    required this.onCategoryChanged,
    required this.noteController,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (expenseCategories.isNotEmpty) ...[
          Text(
            isEn ? 'EXPENSE CATEGORY' : 'KATEGORI PENGELUARAN',
            style: GoogleFonts.plusJakartaSans(fontSize: 10.5, fontWeight: FontWeight.w700, color: AppColors.textSubtle, letterSpacing: 1.0),
          ),
          const SizedBox(height: 8),
          AppDropdownField<String>(
            value: selectedCategoryId,
            hintText: isEn ? 'Select category' : 'Pilih kategori',
            onChanged: onCategoryChanged,
            options: expenseCategories
                .map((c) => AppDropdownOption<String>(
                      value: c.id,
                      label: c.name,
                      accentColor: AppColors.textAccent,
                      leading: const Icon(Icons.restaurant_outlined, size: 17),
                    ))
                .toList(),
          ),
          const SizedBox(height: 12),
        ],
        AppTextField(
          key: const Key('settle_barter_note_field'),
          controller: noteController,
          textCapitalization: TextCapitalization.sentences,
          hintText: isEn ? 'Note (e.g. Treated lunch)' : 'Catatan (mis. Dibayarin makan siang)',
          suffixIcon: NoteVoiceMicButton(controller: noteController),
        ),
        const SizedBox(height: 8),
        Text(
          isEn
              ? 'Wallet balance stays unchanged. Recorded as your expense.'
              : 'Saldo rekening tidak berubah. Tercatat sebagai pengeluaranmu.',
          style: GoogleFonts.plusJakartaSans(fontSize: 11.5, color: AppColors.textMuted, height: 1.4),
        ),
      ],
    );
  }
}
