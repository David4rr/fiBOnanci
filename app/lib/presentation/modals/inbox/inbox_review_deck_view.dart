import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../core/l10n/locale_notifier.dart';
import '../../../core/storage/notification_preferences_storage.dart';
import '../../theme/app_colors.dart';
import 'inbox_cards_list.dart';
import 'inbox_empty_view.dart';
import 'inbox_unmatched_section.dart';

class InboxReviewDeckView extends StatelessWidget {
  final List<Map<String, dynamic>> pending;
  final ValueChanged<Map<String, dynamic>> onConfirm;
  final ValueChanged<Map<String, dynamic>> onReject;
  final ValueChanged<Map<String, dynamic>> onReassign;
  final ValueChanged<Map<String, dynamic>> onEdit;

  const InboxReviewDeckView({
    super.key,
    required this.pending,
    required this.onConfirm,
    required this.onReject,
    required this.onReassign,
    required this.onEdit,
  });

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<List<Map<String, dynamic>>>(
      valueListenable: NotificationPreferencesStorage.unmatchedNotifier,
      builder: (context, unmatched, _) {
        if (pending.isEmpty && unmatched.isEmpty) {
          return const Center(child: InboxEmptyView());
        }
        return ListView(
          physics: const BouncingScrollPhysics(),
          padding: const EdgeInsets.only(bottom: 12),
          children: [
            if (pending.isNotEmpty) ...[
              Padding(
                padding: const EdgeInsets.only(top: 2, bottom: 12),
                child: Text(
                  AppL10n.of(context).inboxSwipeHint,
                  style: GoogleFonts.plusJakartaSans(
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                    color: AppColors.textMuted,
                  ),
                ),
              ),
              InboxCardsList(
                items: pending,
                onConfirm: onConfirm,
                onReject: onReject,
                onReassign: onReassign,
                onEdit: onEdit,
              ),
            ] else
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 28),
                child: InboxEmptyView(),
              ),
            InboxUnmatchedSection(items: unmatched),
          ],
        );
      },
    );
  }
}
