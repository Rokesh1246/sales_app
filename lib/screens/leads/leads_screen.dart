import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_colors.dart';
import '../../core/widgets/app_dot_loader.dart';
import '../../models/lead_draft_model.dart';
import '../../models/lead_model.dart';
import '../../providers/dashboard_provider.dart';
import '../../providers/lead_provider.dart';
import '../../providers/profile_provider.dart';
import '../../services/location_service.dart';
import '../dashboard/widgets/date_range_bar.dart';
import 'widgets/lead_form_sheet.dart';

enum _LeadQuickFilter { all, high, medium, low, due }

/// Leads screen designed for fast analysis and action:
/// - Quick priority & due-date filter chips
/// - Clean scannable lead cards without multi-select checkbox clutter
/// - Tapping any lead opens Lead Details with Edit, Reschedule, Follow-up, and Delete
class LeadsScreen extends StatefulWidget {
  const LeadsScreen({super.key});

  @override
  State<LeadsScreen> createState() => _LeadsScreenState();
}

class _LeadsScreenState extends State<LeadsScreen> {
  late final TextEditingController _searchCtrl;
  _LeadQuickFilter _activeFilter = _LeadQuickFilter.all;

  @override
  void initState() {
    super.initState();
    _searchCtrl = TextEditingController(
      text: context.read<LeadProvider>().searchQuery,
    );
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  static bool _isDueOrToday(LeadModel lead) {
    final dt = lead.nextFollowUpAt;
    if (dt == null) return false;
    final now = DateTime.now();
    final todayEnd = DateTime(now.year, now.month, now.day, 23, 59, 59);
    return !dt.isAfter(todayEnd);
  }

  static bool isOverdue(LeadModel lead) {
    final dt = lead.nextFollowUpAt;
    if (dt == null) return false;
    final s = lead.status.trim().toLowerCase();
    if (s == 'won' || s == 'lost' || s == 'completed') return false;
    final now = DateTime.now();
    final todayStart = DateTime(now.year, now.month, now.day);
    return dt.isBefore(todayStart);
  }

  List<LeadModel> _applyQuickFilter(List<LeadModel> source) {
    switch (_activeFilter) {
      case _LeadQuickFilter.all:
        return source;
      case _LeadQuickFilter.high:
        return source
            .where((l) => l.leadLevel.toLowerCase() == 'high')
            .toList();
      case _LeadQuickFilter.medium:
        return source
            .where((l) => l.leadLevel.toLowerCase() == 'medium')
            .toList();
      case _LeadQuickFilter.low:
        return source
            .where((l) => l.leadLevel.toLowerCase() == 'low')
            .toList();
      case _LeadQuickFilter.due:
        return source.where(_isDueOrToday).toList();
    }
  }

  void _showLeadDetails(LeadModel lead) {
    Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => _LeadDetailsScreen(initialLead: lead),
      ),
    );
  }

  static String formatDateTime(DateTime dt) {
    return '${DateRangeBar.formatShort(dt)} • ${formatTime(dt)}';
  }

  static String formatTime(DateTime dt) {
    final hour12 = dt.hour % 12 == 0 ? 12 : dt.hour % 12;
    final min = dt.minute.toString().padLeft(2, '0');
    final period = dt.hour >= 12 ? 'PM' : 'AM';
    return '$hour12:$min $period';
  }

  static String formatTimeOfDay(TimeOfDay time) {
    final hour12 = time.hour % 12 == 0 ? 12 : time.hour % 12;
    final min = time.minute.toString().padLeft(2, '0');
    final period = time.hour >= 12 ? 'PM' : 'AM';
    return '$hour12:$min $period';
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<LeadProvider>();
    final searched = provider.filteredLeads;
    final leads = _applyQuickFilter(searched);

    final highCount =
        searched.where((l) => l.leadLevel.toLowerCase() == 'high').length;
    final mediumCount =
        searched.where((l) => l.leadLevel.toLowerCase() == 'medium').length;
    final lowCount =
        searched.where((l) => l.leadLevel.toLowerCase() == 'low').length;
    final dueCount = searched.where(_isDueOrToday).length;

    return Stack(
      children: [
        RefreshIndicator(
          color: AppColors.primary,
          onRefresh: provider.loadLeadsData,
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Container(
                    width: 4.5,
                    height: 30,
                    decoration: BoxDecoration(
                      gradient: AppColors.proGradient,
                      borderRadius: BorderRadius.circular(3),
                    ),
                  ),
                  const SizedBox(width: 10),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Leads',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.4,
                            color: AppColors.textPrimary,
                            height: 1.1,
                          ),
                        ),
                        SizedBox(height: 2),
                        Text(
                          'Track active prospects & follow-ups',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w500,
                            color: AppColors.textMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 11,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.primarySoft,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: AppColors.primary.withValues(alpha: 0.16),
                      ),
                    ),
                    child: Text(
                      '${leads.length} Leads',
                      style: const TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w800,
                        color: AppColors.primary,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              _LeadMiniStatsBar(
                totalCount: searched.length,
                dueCount: dueCount,
                highCount: highCount,
                activeFilter: _activeFilter,
                onSelect: (filter) => setState(() => _activeFilter = filter),
              ),
              const SizedBox(height: 12),
              Container(
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: AppColors.border.withValues(alpha: 0.7)),
                  boxShadow: [
                    BoxShadow(
                      color: AppColors.navyBlue.withValues(alpha: 0.045),
                      blurRadius: 14,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: TextField(
                  controller: _searchCtrl,
                  onChanged: provider.setSearchQuery,
                  decoration: InputDecoration(
                    hintText: 'Search leads...',
                    hintStyle: const TextStyle(
                      fontSize: 13.5,
                      color: AppColors.textMuted,
                    ),
                    prefixIcon: const Icon(
                      Icons.search_rounded,
                      size: 20,
                      color: AppColors.primary,
                    ),
                    suffixIcon: provider.searchQuery.isNotEmpty
                        ? IconButton(
                            tooltip: 'Clear',
                            onPressed: () {
                              _searchCtrl.clear();
                              provider.setSearchQuery('');
                            },
                            icon: const Icon(Icons.close_rounded, size: 18),
                          )
                        : null,
                    filled: true,
                    fillColor: Colors.transparent,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 12,
                    ),
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16),
                      borderSide: const BorderSide(
                        color: AppColors.primary,
                        width: 1.4,
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    _FilterChipPill(
                      label: 'All (${searched.length})',
                      isSelected: _activeFilter == _LeadQuickFilter.all,
                      activeColor: AppColors.navyBlue,
                      onTap: () =>
                          setState(() => _activeFilter = _LeadQuickFilter.all),
                    ),
                    const SizedBox(width: 8),
                    _FilterChipPill(
                      label: 'Due ($dueCount)',
                      dotColor: AppColors.accentGreenDark,
                      isSelected: _activeFilter == _LeadQuickFilter.due,
                      activeColor: AppColors.accentGreenDark,
                      onTap: () =>
                          setState(() => _activeFilter = _LeadQuickFilter.due),
                    ),
                    const SizedBox(width: 8),
                    _FilterChipPill(
                      label: 'High ($highCount)',
                      dotColor: AppColors.danger,
                      isSelected: _activeFilter == _LeadQuickFilter.high,
                      activeColor: AppColors.danger,
                      onTap: () =>
                          setState(() => _activeFilter = _LeadQuickFilter.high),
                    ),
                    const SizedBox(width: 8),
                    _FilterChipPill(
                      label: 'Medium ($mediumCount)',
                      dotColor: AppColors.warningText,
                      isSelected: _activeFilter == _LeadQuickFilter.medium,
                      activeColor: AppColors.warningText,
                      onTap: () => setState(
                        () => _activeFilter = _LeadQuickFilter.medium,
                      ),
                    ),
                    const SizedBox(width: 8),
                    _FilterChipPill(
                      label: 'Low ($lowCount)',
                      dotColor: AppColors.successText,
                      isSelected: _activeFilter == _LeadQuickFilter.low,
                      activeColor: AppColors.successText,
                      onTap: () =>
                          setState(() => _activeFilter = _LeadQuickFilter.low),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    _FilterChipPill(
                      key: const ValueKey('lead_status_filter_all'),
                      label: 'All Status',
                      isSelected: provider.selectedStatusFilter == null,
                      activeColor: AppColors.royalBlue,
                      isCompact: true,
                      onTap: () => provider.setStatusFilter(null),
                    ),
                    ...LeadProvider.apiStatusFilters.map((statusKey) {
                      final label =
                          '${statusKey[0].toUpperCase()}${statusKey.substring(1)}';
                      return Padding(
                        padding: const EdgeInsets.only(left: 7),
                        child: _FilterChipPill(
                          key: ValueKey('lead_status_filter_$statusKey'),
                          label: label,
                          isSelected:
                              provider.selectedStatusFilter == statusKey,
                          activeColor: AppColors.royalBlue,
                          isCompact: true,
                          onTap: () => provider.setStatusFilter(statusKey),
                        ),
                      );
                    }),
                  ],
                ),
              ),
              const SizedBox(height: 14),
              if (provider.drafts.isNotEmpty) ...[
                _LeadDraftsSection(
                  drafts: provider.drafts,
                  onResume: (draft) => LeadFormSheet.show(context, draft: draft),
                  onDelete: (draft) async {
                    final messenger = ScaffoldMessenger.of(context);
                    await provider.deleteDraft(draft.id);
                    if (!mounted) return;
                    messenger.showSnackBar(
                      const SnackBar(content: Text('Draft deleted')),
                    );
                  },
                ),
                const SizedBox(height: 14),
              ],
              if (provider.isLoading)
                const Padding(
                  padding: EdgeInsets.all(40),
                  child: Center(child: AppDotLoader()),
                )
              else if (provider.errorMessage != null)
                Container(
                  padding:
                      const EdgeInsets.symmetric(vertical: 28, horizontal: 18),
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(
                      color: AppColors.danger.withValues(alpha: 0.35),
                    ),
                  ),
                  child: Column(
                    children: [
                      Container(
                        width: 48,
                        height: 48,
                        decoration: BoxDecoration(
                          color: AppColors.danger.withValues(alpha: 0.1),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.error_outline_rounded,
                          color: AppColors.danger,
                          size: 26,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        provider.errorMessage!,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 13.5,
                          color: AppColors.danger,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 12),
                      OutlinedButton.icon(
                        onPressed: () => provider.loadLeadsData(),
                        icon: const Icon(Icons.refresh_rounded, size: 18),
                        label: const Text('Retry'),
                      ),
                    ],
                  ),
                )
              else if (leads.isEmpty)
                Container(
                  padding:
                      const EdgeInsets.symmetric(vertical: 44, horizontal: 20),
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Column(
                    children: [
                      Container(
                        width: 56,
                        height: 56,
                        decoration: const BoxDecoration(
                          color: AppColors.primarySoft,
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.person_search_rounded,
                          color: AppColors.primary,
                          size: 28,
                        ),
                      ),
                      const SizedBox(height: 12),
                      const Text(
                        'No leads found. Tap "Add lead" to create one.',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                          color: AppColors.textSecondary,
                        ),
                      ),
                    ],
                  ),
                )
              else
                ...leads.map(
                  (lead) => Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: _LeadSummaryCard(
                      lead: lead,
                      onTap: () => _showLeadDetails(lead),
                    ),
                  ),
                ),
        ],
      ),
        ),
        Positioned(
          right: 16,
          bottom: 16,
          child: Container(
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [AppColors.royalBlue, AppColors.teal],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(18),
              boxShadow: [
                BoxShadow(
                  color: AppColors.royalBlue.withValues(alpha: 0.35),
                  blurRadius: 16,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: FloatingActionButton.extended(
              heroTag: 'add_lead_fab',
              onPressed: () => LeadFormSheet.show(context),
              backgroundColor: Colors.transparent,
              foregroundColor: Colors.white,
              elevation: 0,
              highlightElevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(18),
              ),
              icon: const Icon(Icons.add_rounded, size: 21),
              label: const Text(
                'Add lead',
                style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

class _LeadMiniStatsBar extends StatelessWidget {
  const _LeadMiniStatsBar({
    required this.totalCount,
    required this.dueCount,
    required this.highCount,
    required this.activeFilter,
    required this.onSelect,
  });

  final int totalCount;
  final int dueCount;
  final int highCount;
  final _LeadQuickFilter activeFilter;
  final ValueChanged<_LeadQuickFilter> onSelect;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 6),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border.withValues(alpha: 0.8)),
        boxShadow: [
          BoxShadow(
            color: AppColors.navyBlue.withValues(alpha: 0.035),
            blurRadius: 12,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Row(
        children: [
          _MiniStatSegment(
            count: totalCount,
            label: 'All Leads',
            color: AppColors.navyBlue,
            isSelected: activeFilter == _LeadQuickFilter.all,
            onTap: () => onSelect(_LeadQuickFilter.all),
          ),
          Container(width: 1, height: 30, color: AppColors.divider),
          _MiniStatSegment(
            count: dueCount,
            label: 'Due Today',
            color: AppColors.accentGreenDark,
            isSelected: activeFilter == _LeadQuickFilter.due,
            onTap: () => onSelect(_LeadQuickFilter.due),
          ),
          Container(width: 1, height: 30, color: AppColors.divider),
          _MiniStatSegment(
            count: highCount,
            label: 'High Priority',
            color: AppColors.danger,
            isSelected: activeFilter == _LeadQuickFilter.high,
            onTap: () => onSelect(_LeadQuickFilter.high),
          ),
        ],
      ),
    );
  }
}

class _MiniStatSegment extends StatelessWidget {
  const _MiniStatSegment({
    required this.count,
    required this.label,
    required this.color,
    required this.isSelected,
    required this.onTap,
  });

  final int count;
  final String label;
  final Color color;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(12),
          onTap: onTap,
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 160),
            padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
            decoration: BoxDecoration(
              color: isSelected
                  ? color.withValues(alpha: 0.08)
                  : Colors.transparent,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Column(
              children: [
                Text(
                  '$count',
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    color: color,
                    height: 1.1,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 10.5,
                    fontWeight: isSelected ? FontWeight.w700 : FontWeight.w600,
                    color: isSelected ? color : AppColors.textMuted,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _LeadDraftsSection extends StatelessWidget {
  const _LeadDraftsSection({
    required this.drafts,
    required this.onResume,
    required this.onDelete,
  });

  final List<LeadDraftModel> drafts;
  final ValueChanged<LeadDraftModel> onResume;
  final ValueChanged<LeadDraftModel> onDelete;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.warningBg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: AppColors.warningText.withValues(alpha: 0.35),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.edit_note_rounded,
                size: 18,
                color: AppColors.warningText,
              ),
              const SizedBox(width: 6),
              Text(
                'Drafts (${drafts.length})',
                style: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w800,
                  color: AppColors.warningText,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          ...List.generate(drafts.length, (index) {
            final draft = drafts[index];
            final isLast = index == drafts.length - 1;
            return Padding(
              padding: EdgeInsets.only(bottom: isLast ? 0 : 8),
              child: Material(
                color: AppColors.surface,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                  side: const BorderSide(color: AppColors.border),
                ),
                clipBehavior: Clip.antiAlias,
                child: ListTile(
                  dense: true,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 2,
                  ),
                  onTap: () => onResume(draft),
                  leading: const Icon(
                    Icons.drafts_outlined,
                    size: 18,
                    color: AppColors.warningText,
                  ),
                  title: Text(
                    draft.displayTitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                      color: AppColors.textPrimary,
                    ),
                  ),
                  subtitle: Text(
                    draft.subtitle,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 11.5,
                      color: AppColors.textSecondary,
                    ),
                  ),
                  trailing: IconButton(
                    tooltip: 'Delete draft',
                    onPressed: () => onDelete(draft),
                    icon: const Icon(
                      Icons.delete_outline_rounded,
                      size: 18,
                      color: AppColors.danger,
                    ),
                  ),
                ),
              ),
            );
          }),
        ],
      ),
    );
  }
}

class _FilterChipPill extends StatelessWidget {
  const _FilterChipPill({
    super.key,
    required this.label,
    required this.isSelected,
    required this.activeColor,
    required this.onTap,
    this.dotColor,
    this.isCompact = false,
  });

  final String label;
  final bool isSelected;
  final Color activeColor;
  final VoidCallback onTap;
  final Color? dotColor;
  final bool isCompact;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          padding: EdgeInsets.symmetric(
            horizontal: isCompact ? 11 : 12,
            vertical: isCompact ? 5.5 : 7,
          ),
          decoration: BoxDecoration(
            color: isSelected ? activeColor : AppColors.surface,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(
              color: isSelected ? activeColor : AppColors.border,
              width: 1,
            ),
            boxShadow: isSelected
                ? [
                    BoxShadow(
                      color: activeColor.withValues(alpha: 0.22),
                      blurRadius: 8,
                      offset: const Offset(0, 2),
                    ),
                  ]
                : null,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (dotColor != null) ...[
                Container(
                  width: 6.5,
                  height: 6.5,
                  decoration: BoxDecoration(
                    color: isSelected ? Colors.white : dotColor,
                    shape: BoxShape.circle,
                  ),
                ),
                const SizedBox(width: 6),
              ],
              Text(
                label,
                style: TextStyle(
                  fontSize: isCompact ? 11.5 : 12,
                  fontWeight: isSelected ? FontWeight.w700 : FontWeight.w600,
                  color: isSelected ? Colors.white : AppColors.textSecondary,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

String _initialsFor(String text) {
  final parts = text
      .trim()
      .split(RegExp(r'\s+'))
      .where((p) => p.isNotEmpty)
      .toList();
  if (parts.isEmpty) return '?';
  if (parts.length == 1) {
    return parts.first.substring(0, parts.first.length >= 2 ? 2 : 1).toUpperCase();
  }
  return '${parts[0][0]}${parts[1][0]}'.toUpperCase();
}

class _LeadSummaryCard extends StatelessWidget {
  const _LeadSummaryCard({
    required this.lead,
    required this.onTap,
  });

  final LeadModel lead;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final (levelBg, levelFg) = _levelColors(lead.leadLevel);
    final companyTitle =
        (lead.companyName != null && lead.companyName!.isNotEmpty)
            ? lead.companyName!
            : lead.name;
    final hasFollowUp = lead.nextFollowUpAt != null;
    final isDue = _LeadsScreenState._isDueOrToday(lead);
    final isOverdue = _LeadsScreenState.isOverdue(lead);
    final accentColor = isOverdue ? AppColors.danger : levelFg;
    final accentBg =
        isOverdue ? AppColors.danger.withValues(alpha: 0.12) : levelBg;
    final followUpColor = isOverdue
        ? AppColors.danger
        : (hasFollowUp
            ? (isDue ? AppColors.warningText : AppColors.accentGreenDark)
            : AppColors.textMuted);

    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: isOverdue
              ? AppColors.danger.withValues(alpha: 0.4)
              : AppColors.border.withValues(alpha: 0.8),
          width: isOverdue ? 1.2 : 1,
        ),
        boxShadow: [
          BoxShadow(
            color: (isOverdue ? AppColors.danger : AppColors.navyBlue)
                .withValues(alpha: 0.055),
            blurRadius: 16,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(20),
        child: InkWell(
          borderRadius: BorderRadius.circular(20),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        color: accentBg,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: accentColor.withValues(alpha: 0.18),
                        ),
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        _initialsFor(companyTitle),
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                          color: accentColor,
                        ),
                      ),
                    ),
                    const SizedBox(width: 11),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            companyTitle,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 15.5,
                              fontWeight: FontWeight.w800,
                              letterSpacing: -0.25,
                              color: AppColors.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Row(
                            children: [
                              const Icon(
                                Icons.person_outline_rounded,
                                size: 13.5,
                                color: AppColors.textMuted,
                              ),
                              const SizedBox(width: 4),
                              Expanded(
                                child: Text(
                                  '${lead.name} • ${lead.phone}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w500,
                                    color: AppColors.textSecondary,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    if (isOverdue)
                      _StatusBadge(
                        text: 'Overdue',
                        background: AppColors.danger.withValues(alpha: 0.13),
                        foreground: AppColors.danger,
                        dotColor: AppColors.danger,
                      )
                    else
                      Container(
                        width: 28,
                        height: 28,
                        decoration: const BoxDecoration(
                          color: AppColors.background,
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.chevron_right_rounded,
                          size: 18,
                          color: AppColors.textSecondary,
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 11),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    _StatusBadge(
                      text: lead.leadLevel,
                      background: levelBg,
                      foreground: levelFg,
                      dotColor: levelFg,
                    ),
                    _StatusBadge(
                      text: lead.status,
                      background: AppColors.infoBg,
                      foreground: AppColors.infoText,
                    ),
                    if (lead.assignedTo != null && lead.assignedTo!.isNotEmpty)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.divider,
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.badge_outlined,
                              size: 11.5,
                              color: AppColors.textSecondary,
                            ),
                            const SizedBox(width: 3.5),
                            Text(
                              lead.assignedTo!,
                              style: const TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w600,
                                color: AppColors.textSecondary,
                              ),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 11),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 11,
                    vertical: 9,
                  ),
                  decoration: BoxDecoration(
                    color: isOverdue
                        ? AppColors.danger.withValues(alpha: 0.06)
                        : AppColors.background,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(
                            isOverdue
                                ? Icons.warning_amber_rounded
                                : Icons.event_available_rounded,
                            size: 14.5,
                            color: followUpColor,
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              hasFollowUp
                                  ? (isOverdue
                                      ? 'Overdue • ${_LeadsScreenState.formatDateTime(lead.nextFollowUpAt!)}'
                                      : 'Next Follow-up: ${_LeadsScreenState.formatDateTime(lead.nextFollowUpAt!)}')
                                  : 'Next Follow-up: Not scheduled',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: followUpColor,
                              ),
                            ),
                          ),
                        ],
                      ),
                      if (lead.notes != null && lead.notes!.isNotEmpty) ...[
                        const SizedBox(height: 5),
                        Text(
                          lead.notes!,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 11.5,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ],
                      if (lead.followUpNotes != null &&
                          lead.followUpNotes!.isNotEmpty) ...[
                        const SizedBox(height: 3),
                        Text(
                          'Note: ${lead.followUpNotes!}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 11.5,
                            fontWeight: FontWeight.w600,
                            color: AppColors.textPrimary,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.only(top: 9),
                  decoration: const BoxDecoration(
                    border: Border(
                      top: BorderSide(color: AppColors.divider),
                    ),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.schedule_rounded,
                        size: 12.5,
                        color: AppColors.textMuted,
                      ),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text(
                          'Created: ${_LeadsScreenState.formatDateTime(lead.createdAt)}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w500,
                            color: AppColors.textMuted,
                          ),
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 9,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.primarySoft,
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              'Actions',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: AppColors.primary,
                              ),
                            ),
                            SizedBox(width: 3),
                            Icon(
                              Icons.arrow_forward_rounded,
                              size: 12.5,
                              color: AppColors.primary,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  static (Color, Color) _levelColors(String level) {
    switch (level.toLowerCase()) {
      case 'high':
        return (
          AppColors.danger.withValues(alpha: 0.12),
          AppColors.danger,
        );
      case 'low':
        return (AppColors.successBg, AppColors.successText);
      default:
        return (AppColors.warningBg, AppColors.warningText);
    }
  }
}

class _StatusBadge extends StatelessWidget {
  const _StatusBadge({
    required this.text,
    required this.background,
    required this.foreground,
    this.dotColor,
  });

  final String text;
  final Color background;
  final Color foreground;
  final Color? dotColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (dotColor != null) ...[
            Container(
              width: 5.5,
              height: 5.5,
              decoration: BoxDecoration(
                color: dotColor,
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 4.5),
          ],
          Flexible(
            child: Text(
              text,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 10.5,
                fontWeight: FontWeight.w700,
                color: foreground,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Full-screen Lead Details & Actions page opened when tapping any Lead card.
/// Shows Edit, Reschedule, Follow-up, and Delete actions cleanly.
class _LeadDetailsScreen extends StatefulWidget {
  const _LeadDetailsScreen({required this.initialLead});

  final LeadModel initialLead;

  @override
  State<_LeadDetailsScreen> createState() => _LeadDetailsScreenState();
}

class _LeadDetailsScreenState extends State<_LeadDetailsScreen> {
  bool _isLoadingDetail = false;
  LeadModel? _fetchedLead;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _loadDetail();
    });
  }

  Future<void> _loadDetail() async {
    setState(() => _isLoadingDetail = true);
    final detail =
        await context.read<LeadProvider>().fetchLeadById(widget.initialLead.id);
    if (!mounted) return;
    setState(() {
      if (detail != null) _fetchedLead = detail;
      _isLoadingDetail = false;
    });
  }

  Future<void> _confirmDelete(
    BuildContext context,
    LeadProvider provider,
    LeadModel lead,
  ) async {
    final title =
        (lead.companyName != null && lead.companyName!.isNotEmpty)
            ? lead.companyName!
            : lead.name;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete lead'),
        content: Text('Are you sure you want to delete $title?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.danger,
              foregroundColor: Colors.white,
            ),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirmed != true || !context.mounted) return;
    final dashboardProvider = context.read<DashboardProvider>();
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);
    final ok = await provider.deleteSingle(lead.id);
    if (!context.mounted) return;
    if (!ok) {
      messenger.showSnackBar(
        SnackBar(
          content: Text(provider.leadsError ?? 'Failed to delete $title'),
          backgroundColor: AppColors.danger,
        ),
      );
      return;
    }
    await dashboardProvider.loadDashboard();
    if (!context.mounted) return;
    navigator.pop();
    messenger.showSnackBar(SnackBar(content: Text('$title deleted')));
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<LeadProvider>(
      builder: (context, provider, _) {
        final lead = provider.leads.firstWhere(
          (item) => item.id == widget.initialLead.id,
          orElse: () => _fetchedLead ?? widget.initialLead,
        );
        final (levelBg, levelFg) = _LeadSummaryCard._levelColors(lead.leadLevel);
        final isOverdue = _LeadsScreenState.isOverdue(lead);

        final titleText = (lead.companyName != null && lead.companyName!.isNotEmpty)
            ? lead.companyName!
            : lead.name;

        return Scaffold(
          backgroundColor: AppColors.background,
          appBar: AppBar(
            backgroundColor: AppColors.surface,
            surfaceTintColor: Colors.transparent,
            elevation: 0,
            bottom: PreferredSize(
              preferredSize: const Size.fromHeight(1),
              child: Container(height: 1, color: AppColors.divider),
            ),
            leading: IconButton(
              tooltip: 'Back',
              onPressed: () => Navigator.of(context).pop(),
              icon: const Icon(
                Icons.arrow_back_rounded,
                color: AppColors.textPrimary,
              ),
            ),
            title: const Text(
              'Lead Details',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: AppColors.textPrimary,
              ),
            ),
            actions: [
              IconButton(
                tooltip: 'Delete lead',
                onPressed: provider.isSaving
                    ? null
                    : () => _confirmDelete(context, provider, lead),
                icon: const Icon(
                  Icons.delete_outline_rounded,
                  color: AppColors.danger,
                ),
              ),
            ],
          ),
          body: SafeArea(
            top: false,
            child: Column(
              children: [
                if (_isLoadingDetail)
                  const LinearProgressIndicator(
                    minHeight: 2.5,
                    color: AppColors.primary,
                    backgroundColor: AppColors.primarySoft,
                  ),
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(16, 14, 16, 20),
                    children: [
                      // Hero header card
                      Container(
                        padding: const EdgeInsets.all(18),
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: isOverdue
                                ? const [Color(0xFF7F1D1D), Color(0xFFB91C1C)]
                                : const [AppColors.navyBlue, Color(0xFF1D4E89)],
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                          ),
                          borderRadius: BorderRadius.circular(20),
                          boxShadow: [
                            BoxShadow(
                              color: (isOverdue
                                      ? AppColors.danger
                                      : AppColors.navyBlue)
                                  .withValues(alpha: 0.22),
                              blurRadius: 18,
                              offset: const Offset(0, 6),
                            ),
                          ],
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Container(
                                  width: 50,
                                  height: 50,
                                  decoration: BoxDecoration(
                                    color: Colors.white.withValues(alpha: 0.16),
                                    borderRadius: BorderRadius.circular(15),
                                    border: Border.all(
                                      color:
                                          Colors.white.withValues(alpha: 0.25),
                                    ),
                                  ),
                                  alignment: Alignment.center,
                                  child: Text(
                                    _initialsFor(titleText),
                                    style: const TextStyle(
                                      fontSize: 17,
                                      fontWeight: FontWeight.w800,
                                      color: Colors.white,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 13),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        titleText,
                                        style: const TextStyle(
                                          fontSize: 19,
                                          fontWeight: FontWeight.w800,
                                          letterSpacing: -0.2,
                                          color: Colors.white,
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        '${lead.name} • ${lead.phone}',
                                        style: TextStyle(
                                          fontSize: 12.5,
                                          fontWeight: FontWeight.w500,
                                          color: Colors.white
                                              .withValues(alpha: 0.85),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 14),
                            Wrap(
                              spacing: 6,
                              runSpacing: 6,
                              children: [
                                if (isOverdue)
                                  const _StatusBadge(
                                    text: 'Overdue',
                                    background: Colors.white,
                                    foreground: AppColors.danger,
                                    dotColor: AppColors.danger,
                                  ),
                                _StatusBadge(
                                  text: '${lead.leadLevel} Priority',
                                  background:
                                      Colors.white.withValues(alpha: 0.18),
                                  foreground: Colors.white,
                                  dotColor: isOverdue ? Colors.white : levelFg,
                                ),
                                _StatusBadge(
                                  text: lead.status,
                                  background:
                                      Colors.white.withValues(alpha: 0.18),
                                  foreground: Colors.white,
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),
                      // Key highlights row
                      Row(
                        children: [
                          Expanded(
                            child: _HighlightTile(
                              icon: isOverdue
                                  ? Icons.warning_amber_rounded
                                  : Icons.event_available_rounded,
                              label: 'Next Follow-up',
                              value: lead.nextFollowUpAt != null
                                  ? _LeadsScreenState.formatDateTime(
                                      lead.nextFollowUpAt!,
                                    )
                                  : 'Not scheduled',
                              accent: isOverdue
                                  ? AppColors.danger
                                  : (lead.nextFollowUpAt != null
                                      ? AppColors.accentGreenDark
                                      : AppColors.textMuted),
                              background: isOverdue
                                  ? AppColors.danger.withValues(alpha: 0.08)
                                  : AppColors.surface,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: _HighlightTile(
                              icon: Icons.badge_outlined,
                              label: 'Assigned To',
                              value: (lead.assignedTo != null &&
                                      lead.assignedTo!.isNotEmpty)
                                  ? lead.assignedTo!
                                  : '—',
                              accent: AppColors.primary,
                              background: AppColors.surface,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      // Remarks & Notes card (shown right after highlights for fast review)
                      _SectionCard(
                        title: 'Remarks & Notes',
                        icon: Icons.sticky_note_2_outlined,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _NoteCallout(
                              label: 'Last Remark',
                              value: lead.notes ?? 'No remarks added',
                              accent: AppColors.primary,
                            ),
                            const SizedBox(height: 10),
                            _NoteCallout(
                              label: 'Follow-up Notes',
                              value:
                                  lead.followUpNotes ?? 'No follow-up notes',
                              accent: AppColors.accentGreenDark,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 12),
                      // Contact & Lead Info card
                      _SectionCard(
                        title: 'Contact & Lead Info',
                        icon: Icons.contact_page_outlined,
                        child: Column(
                          children: [
                            _DetailItem(
                              'Contact name',
                              lead.name,
                              icon: Icons.person_outline_rounded,
                            ),
                            _DetailItem(
                              'Phone',
                              lead.phone,
                              icon: Icons.phone_outlined,
                            ),
                            _DetailItem(
                              'Email',
                              lead.email ?? '—',
                              icon: Icons.mail_outline_rounded,
                            ),
                            _DetailItem(
                              'Address',
                              lead.address ?? '—',
                              icon: Icons.location_on_outlined,
                            ),
                            _DetailItem(
                              'Created',
                              _LeadsScreenState.formatDateTime(lead.createdAt),
                              icon: Icons.schedule_rounded,
                              showDivider: false,
                            ),
                          ],
                        ),
                      ),
                      if (lead.customFieldValues.isNotEmpty) ...[
                        const SizedBox(height: 12),
                        _SectionCard(
                          title: 'Additional Form Fields',
                          icon: Icons.tune_rounded,
                          child: Column(
                            children: lead.customFieldValues.entries
                                .toList()
                                .asMap()
                                .entries
                                .map((indexed) {
                              final entry = indexed.value;
                              final isLast = indexed.key ==
                                  lead.customFieldValues.length - 1;
                              final matched = provider.formFields.where(
                                (f) =>
                                    f.id == entry.key ||
                                    f.fieldKey == entry.key,
                              );
                              final label = matched.isNotEmpty
                                  ? matched.first.name
                                  : entry.key;
                              return _DetailItem(
                                label,
                                entry.value,
                                showDivider: !isLast,
                              );
                            }).toList(),
                          ),
                        ),
                      ],
                      if (lead.followups.isNotEmpty) ...[
                        const SizedBox(height: 12),
                        _SectionCard(
                          title: 'Follow-up History (${lead.followups.length})',
                          icon: Icons.history_rounded,
                          child: Column(
                            children:
                                List.generate(lead.followups.length, (index) {
                              final fu = lead.followups[index];
                              final isLast = index == lead.followups.length - 1;
                              final isCompleted =
                                  fu.status.toLowerCase() == 'completed';
                              final dotColor = isCompleted
                                  ? AppColors.accentGreenDark
                                  : AppColors.warningText;
                              return IntrinsicHeight(
                                child: Row(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                    SizedBox(
                                      width: 22,
                                      child: Column(
                                        children: [
                                          Container(
                                            margin:
                                                const EdgeInsets.only(top: 5),
                                            width: 10,
                                            height: 10,
                                            decoration: BoxDecoration(
                                              color: dotColor,
                                              shape: BoxShape.circle,
                                              border: Border.all(
                                                color: dotColor.withValues(
                                                  alpha: 0.25,
                                                ),
                                                width: 3,
                                              ),
                                            ),
                                          ),
                                          if (!isLast)
                                            Expanded(
                                              child: Container(
                                                width: 2,
                                                margin:
                                                    const EdgeInsets.symmetric(
                                                  vertical: 4,
                                                ),
                                                color: AppColors.border,
                                              ),
                                            ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(width: 10),
                                    Expanded(
                                      child: Padding(
                                        padding: EdgeInsets.only(
                                          bottom: isLast ? 0 : 14,
                                        ),
                                        child: Container(
                                          padding: const EdgeInsets.all(11),
                                          decoration: BoxDecoration(
                                            color: AppColors.background,
                                            borderRadius:
                                                BorderRadius.circular(12),
                                            border: Border.all(
                                              color: AppColors.divider,
                                            ),
                                          ),
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Row(
                                                children: [
                                                  Expanded(
                                                    child: Text(
                                                      fu.subject.isNotEmpty
                                                          ? fu.subject
                                                          : fu.followupType
                                                              .toUpperCase(),
                                                      style: const TextStyle(
                                                        fontSize: 13,
                                                        fontWeight:
                                                            FontWeight.w700,
                                                        color: AppColors
                                                            .textPrimary,
                                                      ),
                                                    ),
                                                  ),
                                                  const SizedBox(width: 6),
                                                  _StatusBadge(
                                                    text: fu.status,
                                                    background: isCompleted
                                                        ? AppColors.successBg
                                                        : AppColors.warningBg,
                                                    foreground: isCompleted
                                                        ? AppColors.successText
                                                        : AppColors.warningText,
                                                  ),
                                                ],
                                              ),
                                              const SizedBox(height: 3),
                                              Text(
                                                [
                                                  fu.followupType.toUpperCase(),
                                                  if (fu.followupDate != null)
                                                    _LeadsScreenState
                                                        .formatDateTime(
                                                      fu.followupDate!,
                                                    ),
                                                ].join(' • '),
                                                style: const TextStyle(
                                                  fontSize: 11,
                                                  fontWeight: FontWeight.w600,
                                                  color: AppColors.textMuted,
                                                ),
                                              ),
                                              if (fu.remarks != null &&
                                                  fu.remarks!.isNotEmpty) ...[
                                                const SizedBox(height: 5),
                                                Text(
                                                  fu.remarks!,
                                                  style: const TextStyle(
                                                    fontSize: 12.5,
                                                    color:
                                                        AppColors.textSecondary,
                                                  ),
                                                ),
                                              ],
                                              if (fu.createdByEmail != null &&
                                                  fu.createdByEmail!
                                                      .isNotEmpty) ...[
                                                const SizedBox(height: 4),
                                                Text(
                                                  'By: ${fu.createdByEmail!}',
                                                  style: const TextStyle(
                                                    fontSize: 11,
                                                    color: AppColors.textMuted,
                                                  ),
                                                ),
                                              ],
                                              Builder(
                                                builder: (_) {
                                                  final check = LocationService
                                                      .compareDistance(
                                                    leadLat: lead.latitude,
                                                    leadLng: lead.longitude,
                                                    followUpLat: fu.latitude,
                                                    followUpLng: fu.longitude,
                                                  );
                                                  if (check == null) {
                                                    return const SizedBox
                                                        .shrink();
                                                  }
                                                  final (bg, fg) =
                                                      _proximityColors(
                                                    check.level,
                                                  );
                                                  return Padding(
                                                    padding:
                                                        const EdgeInsets.only(
                                                      top: 6,
                                                    ),
                                                    child: _StatusBadge(
                                                      text: check.label,
                                                      background: bg,
                                                      foreground: fg,
                                                      dotColor: fg,
                                                    ),
                                                  );
                                                },
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              );
                            }),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                // Pinned action dock (Reschedule hidden per user request)
                Container(
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    border: const Border(
                      top: BorderSide(color: AppColors.border),
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: AppColors.navyBlue.withValues(alpha: 0.06),
                        blurRadius: 14,
                        offset: const Offset(0, -3),
                      ),
                    ],
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: ElevatedButton.icon(
                          onPressed: () => _FollowUpFormDialog.show(
                            context,
                            lead: lead,
                            isReschedule: false,
                          ),
                          icon: const Icon(Icons.add_task_rounded, size: 17),
                          label: const Text(
                            'Follow-up',
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.accentGreen,
                            foregroundColor: Colors.white,
                            elevation: 0,
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () =>
                              LeadFormSheet.show(context, lead: lead),
                          icon: const Icon(Icons.edit_outlined, size: 17),
                          label: const Text(
                            'Edit Lead',
                            style: TextStyle(
                              fontSize: 13.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: AppColors.primary,
                            backgroundColor: AppColors.primarySoft,
                            side: BorderSide(
                              color: AppColors.primary.withValues(alpha: 0.35),
                            ),
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// Form dialog for Follow-up and Reschedule with Date, Time, Status, and Notes.
class _FollowUpFormDialog extends StatefulWidget {
  const _FollowUpFormDialog({
    required this.lead,
    required this.isReschedule,
  });

  final LeadModel lead;
  final bool isReschedule;

  static Future<void> show(
    BuildContext context, {
    required LeadModel lead,
    required bool isReschedule,
  }) {
    return showDialog<void>(
      context: context,
      builder: (_) => _FollowUpFormDialog(
        lead: lead,
        isReschedule: isReschedule,
      ),
    );
  }

  @override
  State<_FollowUpFormDialog> createState() => _FollowUpFormDialogState();
}

class _FollowUpFormDialogState extends State<_FollowUpFormDialog> {
  final _formKey = GlobalKey<FormState>();
  late DateTime _selectedDate;
  late TimeOfDay _selectedTime;
  late String _status;
  late final TextEditingController _notesCtrl;
  bool _isFetchingLocation = false;
  String? _latitude;
  String? _longitude;
  String? _locationAddress;
  String? _locationError;

  @override
  void initState() {
    super.initState();
    final initial = widget.lead.nextFollowUpAt ?? DateTime.now();
    _selectedDate = DateTime(initial.year, initial.month, initial.day);
    _selectedTime = TimeOfDay.fromDateTime(initial);
    _status = widget.lead.status;
    _notesCtrl = TextEditingController(
      text: widget.isReschedule ? (widget.lead.followUpNotes ?? '') : '',
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _fetchCurrentLocation();
    });
  }

  Future<void> _fetchCurrentLocation() async {
    if (_isFetchingLocation) return;
    setState(() {
      _isFetchingLocation = true;
      _locationError = null;
    });
    final result = await LocationService.fetchCurrentLocation();
    if (!mounted) return;
    setState(() {
      _isFetchingLocation = false;
      if (result.isSuccess) {
        _latitude = result.latitude!.toStringAsFixed(6);
        _longitude = result.longitude!.toStringAsFixed(6);
        _locationAddress = result.address;
      } else {
        _locationError = result.errorMessage;
      }
    });
  }

  @override
  void dispose() {
    _notesCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime(2020),
      lastDate: DateTime(2035),
    );
    if (picked != null && mounted) {
      setState(() => _selectedDate = picked);
    }
  }

  Future<void> _pickTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: _selectedTime,
    );
    if (picked != null && mounted) {
      setState(() => _selectedTime = picked);
    }
  }

  Future<void> _save() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    final leadProvider = context.read<LeadProvider>();
    final dashboardProvider = context.read<DashboardProvider>();
    final userName = context.read<ProfileProvider>().profile.name;
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);

    final scheduledAt = DateTime(
      _selectedDate.year,
      _selectedDate.month,
      _selectedDate.day,
      _selectedTime.hour,
      _selectedTime.minute,
    );

    final ok = await leadProvider.scheduleLeadFollowUp(
      lead: widget.lead,
      nextFollowUpAt: scheduledAt,
      followUpNotes: _notesCtrl.text,
      status: _status,
      employeeName: userName,
      isReschedule: widget.isReschedule,
      latitude: _latitude,
      longitude: _longitude,
      locationAddress: _locationAddress,
    );
    if (!mounted) return;
    if (ok) {
      final distanceCheck = leadProvider.lastFollowUpDistanceCheck;
      await dashboardProvider.loadDashboard();
      if (!mounted) return;
      navigator.pop();
      final snackColor = distanceCheck == null
          ? null
          : switch (distanceCheck.level) {
              ProximityLevel.withinRange => AppColors.accentGreenDark,
              ProximityLevel.moderate => const Color(0xFFEA580C),
              ProximityLevel.far => AppColors.danger,
            };
      final baseMsg = widget.isReschedule
          ? 'Follow-up rescheduled for ${_LeadsScreenState.formatDateTime(scheduledAt)}'
          : 'Follow-up saved for ${_LeadsScreenState.formatDateTime(scheduledAt)}';
      messenger.showSnackBar(
        SnackBar(
          backgroundColor: snackColor,
          content: Text(
            distanceCheck != null
                ? '$baseMsg\n${distanceCheck.label}'
                : baseMsg,
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<LeadProvider>();
    final isSaving = provider.isSaving;
    final title =
        widget.isReschedule ? 'Reschedule Follow-up' : 'Follow-up Form';

    return Dialog(
      backgroundColor: AppColors.surface,
      surfaceTintColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 430),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 18),
          child: Form(
            key: _formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        title,
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Close',
                      onPressed: () => Navigator.of(context).pop(),
                      icon: const Icon(Icons.close_rounded),
                    ),
                  ],
                ),
                Text(
                  '${widget.lead.companyName ?? widget.lead.name} • ${widget.lead.name}',
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textSecondary,
                  ),
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Follow-up Date *',
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                              color: AppColors.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 6),
                          InkWell(
                            borderRadius: BorderRadius.circular(10),
                            onTap: _pickDate,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 11,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.background,
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(color: AppColors.border),
                              ),
                              child: Row(
                                children: [
                                  const Icon(
                                    Icons.calendar_month_rounded,
                                    size: 17,
                                    color: AppColors.primary,
                                  ),
                                  const SizedBox(width: 6),
                                  Expanded(
                                    child: Text(
                                      DateRangeBar.formatShort(_selectedDate),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w600,
                                        color: AppColors.textPrimary,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Follow-up Time *',
                            style: TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                              color: AppColors.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 6),
                          InkWell(
                            borderRadius: BorderRadius.circular(10),
                            onTap: _pickTime,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 11,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.background,
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(color: AppColors.border),
                              ),
                              child: Row(
                                children: [
                                  const Icon(
                                    Icons.access_time_rounded,
                                    size: 17,
                                    color: AppColors.primary,
                                  ),
                                  const SizedBox(width: 6),
                                  Expanded(
                                    child: Text(
                                      _LeadsScreenState.formatTimeOfDay(
                                        _selectedTime,
                                      ),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 13,
                                        fontWeight: FontWeight.w600,
                                        color: AppColors.textPrimary,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                const Text(
                  'Lead Status',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 6),
                DropdownButtonFormField<String>(
                  initialValue: provider.leadStatuses.contains(_status)
                      ? _status
                      : provider.leadStatuses.first,
                  decoration: InputDecoration(
                    filled: true,
                    fillColor: AppColors.background,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                      borderSide: const BorderSide(color: AppColors.border),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                      borderSide: const BorderSide(color: AppColors.border),
                    ),
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 10,
                    ),
                  ),
                  items: provider.leadStatuses
                      .map(
                        (s) => DropdownMenuItem(value: s, child: Text(s)),
                      )
                      .toList(),
                  onChanged: (val) {
                    if (val != null) setState(() => _status = val);
                  },
                ),
                const SizedBox(height: 12),
                const Text(
                  'Follow-up Notes *',
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 6),
                TextFormField(
                  controller: _notesCtrl,
                  maxLines: 3,
                  validator: (v) => (v == null || v.trim().isEmpty)
                      ? 'Please enter follow-up notes'
                      : null,
                  decoration: InputDecoration(
                    hintText: 'Enter follow-up notes...',
                    filled: true,
                    fillColor: AppColors.background,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                      borderSide: const BorderSide(color: AppColors.border),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                      borderSide: const BorderSide(color: AppColors.border),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                _LocationStatusCard(
                  isFetching: _isFetchingLocation,
                  latitude: _latitude,
                  longitude: _longitude,
                  address: _locationAddress,
                  errorMessage: _locationError,
                  distanceCheck: LocationService.compareDistance(
                    leadLat: widget.lead.latitude,
                    leadLng: widget.lead.longitude,
                    followUpLat: double.tryParse(_latitude ?? ''),
                    followUpLng: double.tryParse(_longitude ?? ''),
                  ),
                  onRefresh: _fetchCurrentLocation,
                ),
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  height: 44,
                  child: ElevatedButton(
                    onPressed: isSaving ? null : _save,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: widget.isReschedule
                          ? AppColors.primary
                          : AppColors.accentGreen,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: isSaving
                        ? const AppDotLoader.button()
                        : Text(
                            widget.isReschedule
                                ? 'Save Reschedule'
                                : 'Save Follow-up',
                            style: const TextStyle(
                              fontSize: 14.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

(Color, Color) _proximityColors(ProximityLevel level) {
  return switch (level) {
    ProximityLevel.withinRange => (
        AppColors.successBg,
        AppColors.accentGreenDark,
      ),
    ProximityLevel.moderate => (
        const Color(0xFFFFF7ED),
        const Color(0xFFEA580C),
      ),
    ProximityLevel.far => (
        AppColors.danger.withValues(alpha: 0.13),
        AppColors.danger,
      ),
  };
}

class _LocationStatusCard extends StatelessWidget {
  const _LocationStatusCard({
    required this.isFetching,
    required this.latitude,
    required this.longitude,
    required this.address,
    required this.errorMessage,
    required this.onRefresh,
    this.distanceCheck,
  });

  final bool isFetching;
  final String? latitude;
  final String? longitude;
  final String? address;
  final String? errorMessage;
  final VoidCallback onRefresh;
  final DistanceCheckResult? distanceCheck;

  @override
  Widget build(BuildContext context) {
    final hasCoords = latitude != null && longitude != null;
    final (bgColor, accentColor) = distanceCheck != null
        ? _proximityColors(distanceCheck!.level)
        : (
            hasCoords
                ? AppColors.successBg
                : (errorMessage != null
                    ? AppColors.warningBg
                    : AppColors.infoBg),
            hasCoords
                ? AppColors.accentGreenDark
                : (errorMessage != null
                    ? AppColors.warningText
                    : AppColors.primary),
          );

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 9),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(11),
        border: Border.all(color: accentColor.withValues(alpha: 0.3)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          if (isFetching)
            SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(
                strokeWidth: 2,
                color: accentColor,
              ),
            )
          else
            Icon(
              hasCoords
                  ? Icons.my_location_rounded
                  : Icons.location_off_outlined,
              size: 17,
              color: accentColor,
            ),
          const SizedBox(width: 9),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  isFetching
                      ? 'Fetching current location...'
                      : (hasCoords
                          ? (address != null && address!.isNotEmpty
                              ? address!
                              : 'Current location captured')
                          : (errorMessage ?? 'Location not captured')),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: hasCoords ? AppColors.textPrimary : accentColor,
                  ),
                ),
                if (hasCoords) ...[
                  const SizedBox(height: 2),
                  Text(
                    'Lat: $latitude • Lng: $longitude',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w600,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
                if (distanceCheck != null) ...[
                  const SizedBox(height: 4),
                  _StatusBadge(
                    text: distanceCheck!.label,
                    background: accentColor.withValues(alpha: 0.14),
                    foreground: accentColor,
                    dotColor: accentColor,
                  ),
                ],
              ],
            ),
          ),
          IconButton(
            tooltip: 'Fetch current location',
            constraints: const BoxConstraints(),
            padding: const EdgeInsets.all(4),
            onPressed: isFetching ? null : onRefresh,
            icon: Icon(Icons.refresh_rounded, size: 18, color: accentColor),
          ),
        ],
      ),
    );
  }
}

class _SectionCard extends StatelessWidget {
  const _SectionCard({
    required this.title,
    required this.icon,
    required this.child,
  });

  final String title;
  final IconData icon;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.border),
        boxShadow: [
          BoxShadow(
            color: AppColors.navyBlue.withValues(alpha: 0.03),
            blurRadius: 12,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 28,
                height: 28,
                decoration: BoxDecoration(
                  color: AppColors.primarySoft,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(icon, size: 16, color: AppColors.primary),
              ),
              const SizedBox(width: 9),
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          child,
        ],
      ),
    );
  }
}

class _HighlightTile extends StatelessWidget {
  const _HighlightTile({
    required this.icon,
    required this.label,
    required this.value,
    required this.accent,
    required this.background,
  });

  final IconData icon;
  final String label;
  final String value;
  final Color accent;
  final Color background;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: accent.withValues(alpha: 0.2)),
      ),
      child: Row(
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: accent.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(icon, size: 17, color: accent),
          ),
          const SizedBox(width: 9),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 10.5,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textMuted,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  value,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: accent == AppColors.textMuted
                        ? AppColors.textSecondary
                        : AppColors.textPrimary,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _NoteCallout extends StatelessWidget {
  const _NoteCallout({
    required this.label,
    required this.value,
    required this.accent,
  });

  final String label;
  final String value;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: accent.withValues(alpha: 0.05),
        borderRadius: BorderRadius.circular(12),
        border: Border(
          left: BorderSide(color: accent, width: 3),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: accent,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            value,
            style: const TextStyle(
              fontSize: 13,
              height: 1.35,
              fontWeight: FontWeight.w500,
              color: AppColors.textPrimary,
            ),
          ),
        ],
      ),
    );
  }
}

class _DetailItem extends StatelessWidget {
  const _DetailItem(
    this.label,
    this.value, {
    this.icon,
    this.showDivider = true,
  });

  final String label;
  final String value;
  final IconData? icon;
  final bool showDivider;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 8),
      decoration: BoxDecoration(
        border: showDivider
            ? const Border(bottom: BorderSide(color: AppColors.divider))
            : null,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (icon != null) ...[
            Padding(
              padding: const EdgeInsets.only(top: 1),
              child: Icon(icon, size: 16, color: AppColors.textMuted),
            ),
            const SizedBox(width: 9),
          ],
          SizedBox(
            width: 100,
            child: Text(
              label,
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: AppColors.textMuted,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: AppColors.textPrimary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
