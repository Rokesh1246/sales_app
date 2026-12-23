import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_colors.dart';
import '../../core/widgets/app_dot_loader.dart';
import '../../models/lead_model.dart';
import '../../providers/dashboard_provider.dart';
import '../../providers/lead_provider.dart';
import '../../providers/profile_provider.dart';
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

    return RefreshIndicator(
      color: AppColors.primary,
      onRefresh: provider.loadLeadsData,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
        children: [
          Row(
            children: [
              Expanded(
                child: Row(
                  children: [
                    const Flexible(
                      child: Text(
                        'Leads',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w800,
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 9,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.primarySoft,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        '${leads.length} Leads',
                        style: const TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: AppColors.primary,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              ElevatedButton.icon(
                onPressed: () => LeadFormSheet.show(context),
                icon: const Icon(Icons.add_rounded, size: 18),
                label: const Text(
                  'Add lead',
                  style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          TextField(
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
                color: AppColors.textMuted,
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
              fillColor: AppColors.surface,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 14,
                vertical: 10,
              ),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: AppColors.border),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(color: AppColors.border),
              ),
            ),
          ),
          const SizedBox(height: 10),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                _FilterChipPill(
                  label: 'All (${searched.length})',
                  isSelected: _activeFilter == _LeadQuickFilter.all,
                  activeColor: AppColors.primary,
                  onTap: () =>
                      setState(() => _activeFilter = _LeadQuickFilter.all),
                ),
                const SizedBox(width: 8),
                _FilterChipPill(
                  label: 'Due ($dueCount)',
                  isSelected: _activeFilter == _LeadQuickFilter.due,
                  activeColor: AppColors.accentGreenDark,
                  onTap: () =>
                      setState(() => _activeFilter = _LeadQuickFilter.due),
                ),
                const SizedBox(width: 8),
                _FilterChipPill(
                  label: 'High ($highCount)',
                  isSelected: _activeFilter == _LeadQuickFilter.high,
                  activeColor: AppColors.danger,
                  onTap: () =>
                      setState(() => _activeFilter = _LeadQuickFilter.high),
                ),
                const SizedBox(width: 8),
                _FilterChipPill(
                  label: 'Medium ($mediumCount)',
                  isSelected: _activeFilter == _LeadQuickFilter.medium,
                  activeColor: AppColors.warningText,
                  onTap: () =>
                      setState(() => _activeFilter = _LeadQuickFilter.medium),
                ),
                const SizedBox(width: 8),
                _FilterChipPill(
                  label: 'Low ($lowCount)',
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
                  onTap: () => provider.setStatusFilter(null),
                ),
                ...LeadProvider.apiStatusFilters.map((statusKey) {
                  final label =
                      '${statusKey[0].toUpperCase()}${statusKey.substring(1)}';
                  return Padding(
                    padding: const EdgeInsets.only(left: 8),
                    child: _FilterChipPill(
                      key: ValueKey('lead_status_filter_$statusKey'),
                      label: label,
                      isSelected: provider.selectedStatusFilter == statusKey,
                      activeColor: AppColors.royalBlue,
                      onTap: () => provider.setStatusFilter(statusKey),
                    ),
                  );
                }),
              ],
            ),
          ),
          const SizedBox(height: 12),
          if (provider.isLoading)
            const Padding(
              padding: EdgeInsets.all(32),
              child: Center(child: AppDotLoader()),
            )
          else if (provider.errorMessage != null)
            Container(
              padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 16),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: AppColors.danger.withValues(alpha: 0.4),
                ),
              ),
              child: Column(
                children: [
                  Text(
                    provider.errorMessage!,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 13.5,
                      color: AppColors.danger,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 10),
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
              padding: const EdgeInsets.symmetric(vertical: 38, horizontal: 16),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: AppColors.border),
              ),
              child: const Text(
                'No leads found. Tap "Add lead" to create one.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 13.5,
                  color: AppColors.textSecondary,
                ),
              ),
            )
          else
            ...leads.map(
              (lead) => Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: _LeadSummaryCard(
                  lead: lead,
                  onTap: () => _showLeadDetails(lead),
                ),
              ),
            ),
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
  });

  final String label;
  final bool isSelected;
  final Color activeColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(20),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: isSelected
              ? activeColor.withValues(alpha: 0.14)
              : AppColors.surface,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: isSelected ? activeColor : AppColors.border,
            width: isSelected ? 1.4 : 1,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: isSelected ? FontWeight.w700 : FontWeight.w600,
            color: isSelected ? activeColor : AppColors.textSecondary,
          ),
        ),
      ),
    );
  }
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

    return Container(
      decoration: BoxDecoration(
        color: isOverdue
            ? AppColors.danger.withValues(alpha: 0.04)
            : AppColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: isOverdue
              ? AppColors.danger.withValues(alpha: 0.5)
              : AppColors.border,
          width: isOverdue ? 1.4 : 1,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: onTap,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(14),
            child: IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Container(
                    width: isOverdue ? 5 : 4,
                    color: isOverdue ? AppColors.danger : levelFg,
                  ),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(12, 11, 12, 10),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  companyTitle,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w700,
                                    color: AppColors.textPrimary,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 6),
                              if (isOverdue) ...[
                                _StatusBadge(
                                  text: 'Overdue',
                                  background:
                                      AppColors.danger.withValues(alpha: 0.14),
                                  foreground: AppColors.danger,
                                ),
                                const SizedBox(width: 4),
                              ],
                              _StatusBadge(
                                text: lead.leadLevel,
                                background: levelBg,
                                foreground: levelFg,
                              ),
                              const SizedBox(width: 4),
                              _StatusBadge(
                                text: lead.status,
                                background: AppColors.infoBg,
                                foreground: AppColors.infoText,
                              ),
                            ],
                          ),
                          const SizedBox(height: 5),
                          Row(
                            children: [
                              const Icon(
                                Icons.person_outline_rounded,
                                size: 14,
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
                              if (lead.assignedTo != null &&
                                  lead.assignedTo!.isNotEmpty)
                                Text(
                                  lead.assignedTo!,
                                  style: const TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.textMuted,
                                  ),
                                ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 7,
                            ),
                            decoration: BoxDecoration(
                              color: isOverdue
                                  ? AppColors.danger.withValues(alpha: 0.08)
                                  : AppColors.background,
                              borderRadius: BorderRadius.circular(10),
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
                                      size: 13.5,
                                      color: isOverdue
                                          ? AppColors.danger
                                          : (hasFollowUp
                                              ? (isDue
                                                  ? AppColors.warningText
                                                  : AppColors.accentGreenDark)
                                              : AppColors.textMuted),
                                    ),
                                    const SizedBox(width: 5),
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
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.w700,
                                          color: isOverdue
                                              ? AppColors.danger
                                              : (hasFollowUp
                                                  ? (isDue
                                                      ? AppColors.warningText
                                                      : AppColors
                                                          .accentGreenDark)
                                                  : AppColors.textMuted),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                                if (lead.notes != null &&
                                    lead.notes!.isNotEmpty) ...[
                                  const SizedBox(height: 4),
                                  Text(
                                    'Remarks: ${lead.notes!}',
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
                                  const SizedBox(height: 2),
                                  Text(
                                    'Note: ${lead.followUpNotes!}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 11.5,
                                      fontWeight: FontWeight.w500,
                                      color: AppColors.textPrimary,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                          const SizedBox(height: 7),
                          Row(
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
                                    color: AppColors.textMuted,
                                  ),
                                ),
                              ),
                              const Text(
                                'Actions',
                                style: TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.primary,
                                ),
                              ),
                              const SizedBox(width: 2),
                              const Icon(
                                Icons.chevron_right_rounded,
                                size: 16,
                                color: AppColors.primary,
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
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
  });

  final String text;
  final Color background;
  final Color foreground;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2.5),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 10.5,
          fontWeight: FontWeight.w700,
          color: foreground,
        ),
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
    await provider.deleteSingle(lead.id);
    if (!context.mounted) return;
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

        return Scaffold(
          backgroundColor: AppColors.background,
          appBar: AppBar(
            backgroundColor: AppColors.surface,
            surfaceTintColor: Colors.transparent,
            elevation: 0,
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
                    minHeight: 2,
                    color: AppColors.primary,
                    backgroundColor: AppColors.primarySoft,
                  ),
                Expanded(
                  child: ListView(
                    padding: const EdgeInsets.fromLTRB(16, 14, 16, 80),
                    children: [
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(
                      color: isOverdue
                          ? AppColors.danger.withValues(alpha: 0.45)
                          : AppColors.border,
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        lead.companyName ?? lead.name,
                        style: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w800,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        children: [
                          if (isOverdue)
                            _StatusBadge(
                              text: 'Overdue',
                              background:
                                  AppColors.danger.withValues(alpha: 0.14),
                              foreground: AppColors.danger,
                            ),
                          _StatusBadge(
                            text: '${lead.leadLevel} Priority',
                            background: levelBg,
                            foreground: levelFg,
                          ),
                          _StatusBadge(
                            text: lead.status,
                            background: AppColors.infoBg,
                            foreground: AppColors.infoText,
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _DetailItem('Contact name', lead.name),
                      _DetailItem('Phone', lead.phone),
                      _DetailItem('Email', lead.email ?? '—'),
                      _DetailItem('Assigned To', lead.assignedTo ?? '—'),
                      _DetailItem('Address', lead.address ?? '—'),
                      _DetailItem(
                        'Last Remark',
                        lead.notes ?? 'No remarks added',
                      ),
                      _DetailItem(
                        'Next Follow-up',
                        lead.nextFollowUpAt != null
                            ? _LeadsScreenState.formatDateTime(
                                lead.nextFollowUpAt!,
                              )
                            : 'Not scheduled',
                      ),
                      _DetailItem(
                        'Follow-up Notes',
                        lead.followUpNotes ?? 'No follow-up notes',
                      ),
                      _DetailItem(
                        'Created',
                        _LeadsScreenState.formatDateTime(lead.createdAt),
                      ),
                      if (lead.customFieldValues.isNotEmpty) ...[
                        const SizedBox(height: 6),
                        const Divider(),
                        const SizedBox(height: 4),
                        const Text(
                          'Additional Form Fields',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                            color: AppColors.primary,
                          ),
                        ),
                        const SizedBox(height: 4),
                        ...lead.customFieldValues.entries.map((entry) {
                          final matched = provider.formFields.where(
                            (f) => f.id == entry.key || f.fieldKey == entry.key,
                          );
                          final label = matched.isNotEmpty
                              ? matched.first.name
                              : entry.key;
                          return _DetailItem(label, entry.value);
                        }),
                      ],
                    ],
                  ),
                ),
                if (lead.followups.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Follow-up History (${lead.followups.length})',
                          style: const TextStyle(
                            fontSize: 13.5,
                            fontWeight: FontWeight.w800,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 10),
                        ...List.generate(lead.followups.length, (index) {
                          final fu = lead.followups[index];
                          final isLast = index == lead.followups.length - 1;
                          return Container(
                            padding: const EdgeInsets.symmetric(vertical: 8),
                            decoration: BoxDecoration(
                              border: isLast
                                  ? null
                                  : const Border(
                                      bottom:
                                          BorderSide(color: AppColors.divider),
                                    ),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        fu.subject.isNotEmpty
                                            ? fu.subject
                                            : fu.followupType.toUpperCase(),
                                        style: const TextStyle(
                                          fontSize: 13,
                                          fontWeight: FontWeight.w700,
                                          color: AppColors.textPrimary,
                                        ),
                                      ),
                                    ),
                                    _StatusBadge(
                                      text: fu.status,
                                      background: fu.status.toLowerCase() ==
                                              'completed'
                                          ? AppColors.successBg
                                          : AppColors.warningBg,
                                      foreground: fu.status.toLowerCase() ==
                                              'completed'
                                          ? AppColors.successText
                                          : AppColors.warningText,
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  [
                                    fu.followupType.toUpperCase(),
                                    if (fu.followupDate != null)
                                      _LeadsScreenState.formatDateTime(
                                        fu.followupDate!,
                                      ),
                                  ].join(' • '),
                                  style: const TextStyle(
                                    fontSize: 11.5,
                                    color: AppColors.textMuted,
                                  ),
                                ),
                                if (fu.remarks != null &&
                                    fu.remarks!.isNotEmpty) ...[
                                  const SizedBox(height: 4),
                                  Text(
                                    fu.remarks!,
                                    style: const TextStyle(
                                      fontSize: 12.5,
                                      color: AppColors.textSecondary,
                                    ),
                                  ),
                                ],
                                if (fu.createdByEmail != null &&
                                    fu.createdByEmail!.isNotEmpty) ...[
                                  const SizedBox(height: 2),
                                  Text(
                                    'By: ${fu.createdByEmail!}',
                                    style: const TextStyle(
                                      fontSize: 11,
                                      color: AppColors.textMuted,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          );
                        }),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 16),
                Row(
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
                            fontSize: 13,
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
                    const SizedBox(width: 8),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () => _FollowUpFormDialog.show(
                          context,
                          lead: lead,
                          isReschedule: true,
                        ),
                        icon: const Icon(
                          Icons.event_repeat_rounded,
                          size: 17,
                        ),
                        label: const Text(
                          'Reschedule',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppColors.warningText,
                          backgroundColor: AppColors.warningBg,
                          side: BorderSide(
                            color:
                                AppColors.warningText.withValues(alpha: 0.4),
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
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  child: OutlinedButton.icon(
                    onPressed: () => LeadFormSheet.show(context, lead: lead),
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
                      side: const BorderSide(color: AppColors.primary),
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
    );
    if (!mounted) return;
    if (ok) {
      await dashboardProvider.loadDashboard();
      if (!mounted) return;
      navigator.pop();
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            widget.isReschedule
                ? 'Follow-up rescheduled for ${_LeadsScreenState.formatDateTime(scheduledAt)}'
                : 'Follow-up saved for ${_LeadsScreenState.formatDateTime(scheduledAt)}',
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

class _DetailItem extends StatelessWidget {
  const _DetailItem(this.label, this.value);

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 108,
            child: Text(
              label,
              style: const TextStyle(
                fontSize: 12.5,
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
                fontWeight: FontWeight.w500,
                color: AppColors.textPrimary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
