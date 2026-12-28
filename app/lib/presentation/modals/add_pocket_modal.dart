import 'package:flutter/material.dart';

import '../../data/database/app_database.dart';
import '../theme/app_colors.dart';
import 'pocket/add_pocket_form.dart';

export 'pocket/add_pocket_form.dart';
export 'pocket/pocket_type_selector.dart';

class AddPocketModal {
  static void show(BuildContext context, {PocketEntry? editingPocket}) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.canvasCardSurface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      builder: (ctx) => AddPocketSheetContent(
        editingPocket: editingPocket,
        onDone: () => Navigator.pop(ctx),
      ),
    );
  }
}
