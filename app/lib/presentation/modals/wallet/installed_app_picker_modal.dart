import 'package:flutter/material.dart';

import '../../../core/l10n/locale_notifier.dart';
import '../../../core/native_bridge/notification_bridge.dart';
import '../../../core/notification_parser/bank_presets.dart';
import '../../theme/app_colors.dart';
import '../../theme/app_typography.dart';
import '../../widgets/common/common_widgets.dart';

class InstalledAppPickerModal extends StatefulWidget {
  final bool isInline;
  final ValueChanged<String>? onAppSelected;
  final VoidCallback? onClose;

  const InstalledAppPickerModal({
    super.key,
    this.isInline = false,
    this.onAppSelected,
    this.onClose,
  });

  static Future<String?> show(BuildContext context) {
    return showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => const InstalledAppPickerModal(),
    );
  }

  @override
  State<InstalledAppPickerModal> createState() => _InstalledAppPickerModalState();
}

class _InstalledAppPickerModalState extends State<InstalledAppPickerModal>
    with AutomaticKeepAliveClientMixin {
  final TextEditingController _searchController = TextEditingController();
  List<Map<String, String>> _allApps = [];
  List<Map<String, String>> _filteredApps = [];
  bool _isLoading = true;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    final cached = NotificationBridge.cachedInstalledBankApps;
    if (cached != null && cached.isNotEmpty) {
      _allApps = cached;
      _filteredApps = List.from(cached);
      _isLoading = false;
    } else if (widget.isInline) {
      _allApps = kPopularBankAppPresets
          .map((p) => {'appName': p.name, 'packageName': p.packageName})
          .toList();
      _filteredApps = List.from(_allApps);
      _isLoading = false;
    }
    _loadApps();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadApps() async {
    final apps = await NotificationBridge.getInstalledBankApps();
    if (!mounted) return;
    final resolved = apps.isEmpty
        ? kPopularBankAppPresets
            .map((p) => {'appName': p.name, 'packageName': p.packageName})
            .toList()
        : apps;
    _allApps = resolved;
    _onSearch(_searchController.text);
    if (_isLoading) setState(() => _isLoading = false);
  }
  void _onSearch(String query) {
    final q = query.trim().toLowerCase();
    setState(() {
      if (q.isEmpty) {
        _filteredApps = List.from(_allApps);
      } else {
        _filteredApps = _allApps.where((app) {
          final name = (app['appName'] ?? '').toLowerCase();
          final pkg = (app['packageName'] ?? '').toLowerCase();
          return name.contains(q) || pkg.contains(q);
        }).toList();
      }
    });
  }

  Color _accentFor(String pkg) {
    final preset = findBankPresetByPackage(pkg);
    final hex = preset == null ? null : int.tryParse(preset.colorHex.replaceFirst('#', ''), radix: 16);
    return hex != null ? Color(hex | 0xFF000000) : AppColors.textAccent;
  }

  Widget _buildAppRow(Map<String, String> app) {
    final name = app['appName'] ?? 'App';
    final pkg = app['packageName'] ?? '';
    final accent = _accentFor(pkg);
    final initial = name.trim().isNotEmpty ? name.trim()[0].toUpperCase() : '?';
    return InkWell(
      borderRadius: BorderRadius.circular(12),
      onTap: () => widget.onAppSelected != null ? widget.onAppSelected!(pkg) : Navigator.of(context).pop(pkg),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6),
        child: Row(children: [
          Container(
            width: 28, height: 28, alignment: Alignment.center,
            decoration: BoxDecoration(shape: BoxShape.circle, color: accent.withValues(alpha: 0.16)),
            child: Text(initial, style: AppTypography.listTitle.copyWith(fontSize: 12, fontWeight: FontWeight.w700, color: accent)),
          ),
          const SizedBox(width: 12),
          Expanded(child: Text(name, style: AppTypography.listTitle, maxLines: 1, overflow: TextOverflow.ellipsis)),
          Icon(Icons.chevron_right_rounded, size: 17, color: AppColors.textSubtle),
        ]),
      ),
    );
  }

  Widget _buildContent(BuildContext context) {
    return Column(
      children: [
        if (!widget.isInline) ...[
          const ModalGrabHandle(),
          ModalHeader(
            title: AppL10n.of(context).pickAppTitle,
            subtitle: AppL10n.of(context).pickAppSubtitle,
            onClose: widget.onClose ?? () => Navigator.of(context).pop(),
          ),
        ],
        Padding(
          padding: EdgeInsets.fromLTRB(20, widget.isInline ? 4 : 8, 20, 8),
          child: TextField(
            controller: _searchController,
            onChanged: _onSearch,
            style: AppTypography.listTitle,
            decoration: InputDecoration(
              hintText: AppL10n.of(context).appPickerSearchHint,
              hintStyle: AppTypography.listSubtitle,
              prefixIcon: Icon(Icons.search_rounded, color: AppColors.textMuted),
              filled: true,
              fillColor: AppColors.canvasInputSearch,
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none),
            ),
          ),
        ),
        Expanded(
          child: _isLoading
              ? const Center(child: CircularProgressIndicator(color: AppColors.neoMint))
              : _filteredApps.isEmpty
                  ? Center(
                      child: Text(AppL10n.of(context).appPickerNotFound, style: AppTypography.listSubtitle),
                    )
                  : ListView.builder(
                      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 4),
                      physics: const BouncingScrollPhysics(),
                      itemExtent: 52,
                      itemCount: _filteredApps.length,
                      itemBuilder: (_, index) => _buildAppRow(_filteredApps[index]),
                    ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    if (widget.isInline) {
      return RepaintBoundary(
        child: ColoredBox(
          color: AppColors.canvasCardSurface,
          child: _buildContent(context),
        ),
      );
    }
    final height = MediaQuery.of(context).size.height * 0.75;
    return Container(
      height: height,
      decoration: BoxDecoration(
        color: AppColors.canvasCardSurface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
      ),
      child: _buildContent(context),
    );
  }
}
