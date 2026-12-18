import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_colors.dart';
import '../../models/followup_model.dart';
import '../../providers/lead_provider.dart';
import '../../providers/notification_provider.dart';
import '../dashboard/widgets/date_range_bar.dart';

/// Lead Follow-Up List screen featuring:
/// - Sliding switch between "My Follow-up History" and "My Team History"
/// - Start/End Date range filter, Follow-up Date filter, Company Name search, Reset Filters & Download
/// - Mobile cards & details sheet covering all 11 columns from the web CRM table
class FollowUpHubScreen extends StatefulWidget {
  const FollowUpHubScreen({
    super.key,
    required this.initialTabIndex,
  });

  final int initialTabIndex;

  @override
  State<FollowUpHubScreen> createState() => _FollowUpHubScreenState();
}

class _FollowUpHubScreenState extends State<FollowUpHubScreen> {
  late final PageController _pageController;
  late final TextEditingController _companyCtrl;
  late int _activeTab;
  bool _showFilters = false;
  DateTimeRange? _draftDateRange;
  DateTime? _draftSingleDate;

  @override
  void initState() {
    super.initState();
    _activeTab = widget.initialTabIndex.clamp(0, 1);
    _pageController = PageController(initialPage: _activeTab);
    final provider = context.read<LeadProvider>();
    _draftDateRange = provider.followUpDateRange;
    _draftSingleDate = provider.followUpSingleDate;
    _companyCtrl = TextEditingController(
      text: provider.followUpCompanyQuery,
    );
  }

  @override
  void didUpdateWidget(covariant FollowUpHubScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    final nextTab = widget.initialTabIndex.clamp(0, 1);
    if (oldWidget.initialTabIndex != widget.initialTabIndex &&
        nextTab != _activeTab) {
      _selectTab(nextTab);
    }
  }

  @override
  void dispose() {
    _pageController.dispose();
    _companyCtrl.dispose();
    super.dispose();
  }

  void _selectTab(int index) {
    setState(() => _activeTab = index);
    if (_pageController.hasClients) {
      _pageController.animateToPage(
        index,
        duration: const Duration(milliseconds: 260),
        curve: Curves.easeOutCubic,
      );
    }
  }

  void _toggleFilters(LeadProvider provider) {
    setState(() {
      _showFilters = !_showFilters;
      if (_showFilters) {
        _draftDateRange = provider.followUpDateRange;
        _draftSingleDate = provider.followUpSingleDate;
        _companyCtrl.text = provider.followUpCompanyQuery;
      }
    });
  }

  Future<void> _pickDateRange(LeadProvider provider) async {
    final now = DateTime.now();
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: DateTime(2035),
      initialDateRange: _draftDateRange ??
          provider.followUpDateRange ??
          DateTimeRange(
            start: now.subtract(const Duration(days: 7)),
            end: now,
          ),
    );
    if (picked != null && mounted) {
      setState(() => _draftDateRange = picked);
    }
  }

  Future<void> _pickSingleDate(LeadProvider provider) async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: _draftSingleDate ?? provider.followUpSingleDate ?? now,
      firstDate: DateTime(2020),
      lastDate: DateTime(2035),
    );
    if (picked != null && mounted) {
      setState(() => _draftSingleDate = picked);
    }
  }

  void _applyFilters(LeadProvider provider) {
    provider.applyFollowUpFilters(
      dateRange: _draftDateRange,
      singleDate: _draftSingleDate,
      companyQuery: _companyCtrl.text,
    );
    setState(() => _showFilters = false);
  }

  void _resetFilters(LeadProvider provider) {
    setState(() {
      _draftDateRange = null;
      _draftSingleDate = null;
      _companyCtrl.clear();
    });
    provider.resetFollowUpFilters();
  }

  void _handleDownload(LeadProvider provider) {
    final mineOnly = _activeTab == 0;
    provider.buildFollowUpsCsv(mineOnly: mineOnly);
    final count = mineOnly
        ? provider.filteredMyFollowUps.length
        : provider.filteredTeamFollowUps.length;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Prepared CSV download for $count follow-up record${count == 1 ? '' : 's'}',
        ),
      ),
    );
  }

  Future<void> _sendSingleReminder(
    LeadProvider provider,
    FollowUpModel item, {
    String? customMessage,
  }) async {
    final notificationProvider = context.read<NotificationProvider>();
    final messenger = ScaffoldMessenger.of(context);
    final ok = await provider.sendFollowUpReminder(
      item,
      customMessage: customMessage,
    );
    if (!mounted || !ok) return;
    await notificationProvider.loadNotifications();
    if (!mounted) return;
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          'Reminder sent to ${item.employeeName} for ${item.companyName}',
        ),
      ),
    );
  }

  Future<void> _sendBulkTeamReminders(LeadProvider provider) async {
    final notificationProvider = context.read<NotificationProvider>();
    final messenger = ScaffoldMessenger.of(context);
    final recipients = provider.incompleteTeamFollowUps
        .map((e) => e.employeeName)
        .toSet()
        .toList();
    final sentCount = await provider.sendBulkTeamReminders();
    if (!mounted || sentCount == 0) return;
    await notificationProvider.loadNotifications();
    if (!mounted) return;
    messenger.showSnackBar(
      SnackBar(
        content: Text(
          'Sent $sentCount reminder${sentCount == 1 ? '' : 's'} to ${recipients.join(', ')}',
        ),
      ),
    );
  }

  void _showFollowUpDetails(FollowUpModel item) {
    Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => _FollowUpDetailsScreen(
          initialItem: item,
          onSendReminder: (currentItem, message) => _sendSingleReminder(
            context.read<LeadProvider>(),
            currentItem,
            customMessage: message,
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<LeadProvider>();
    final myItems = provider.filteredMyFollowUps;
    final teamItems = provider.filteredTeamFollowUps;

    final rangeText = _draftDateRange != null
        ? '${DateRangeBar.formatShort(_draftDateRange!.start)} -> ${DateRangeBar.formatShort(_draftDateRange!.end)}'
        : 'Start Date -> End Date';

    final singleDateText = _draftSingleDate != null
        ? DateRangeBar.formatShort(_draftSingleDate!)
        : 'Follow-up Date';

    final hasDraftOrActiveFilters = _draftDateRange != null ||
        _draftSingleDate != null ||
        _companyCtrl.text.trim().isNotEmpty ||
        provider.hasActiveFollowUpFilters;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Lead Follow-Up List',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  ElevatedButton.icon(
                    onPressed: () => _handleDownload(provider),
                    icon: const Icon(Icons.download_rounded, size: 17),
                    label: const Text(
                      'Download',
                      style: TextStyle(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 11,
                        vertical: 9,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Stack(
                    clipBehavior: Clip.none,
                    children: [
                      Material(
                        color: (_showFilters || provider.hasActiveFollowUpFilters)
                            ? AppColors.primarySoft
                            : AppColors.surface,
                        borderRadius: BorderRadius.circular(10),
                        child: Container(
                          width: 38,
                          height: 38,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                              color: (_showFilters ||
                                      provider.hasActiveFollowUpFilters)
                                  ? AppColors.primary
                                  : AppColors.border,
                            ),
                          ),
                          child: IconButton(
                            tooltip: 'Filter follow-ups',
                            padding: EdgeInsets.zero,
                            onPressed: () => _toggleFilters(provider),
                            icon: Icon(
                              Icons.calendar_month_rounded,
                              size: 20,
                              color: (_showFilters ||
                                      provider.hasActiveFollowUpFilters)
                                  ? AppColors.primary
                                  : AppColors.textSecondary,
                            ),
                          ),
                        ),
                      ),
                      if (provider.hasActiveFollowUpFilters)
                        Positioned(
                          right: -2,
                          top: -2,
                          child: Container(
                            width: 9,
                            height: 9,
                            decoration: const BoxDecoration(
                              color: AppColors.accentGreen,
                              shape: BoxShape.circle,
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 12),
              _SlidingFollowUpSwitch(
                activeIndex: _activeTab,
                myCount: myItems.length,
                teamCount: teamItems.length,
                onChanged: _selectTab,
              ),
              if (_showFilters) ...[
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: [
                            _DateFilterButton(
                              icon: Icons.date_range_rounded,
                              label: rangeText,
                              isActive: _draftDateRange != null,
                              onTap: () => _pickDateRange(provider),
                            ),
                            const SizedBox(width: 8),
                            _DateFilterButton(
                              icon: Icons.calendar_today_rounded,
                              label: singleDateText,
                              isActive: _draftSingleDate != null,
                              onTap: () => _pickSingleDate(provider),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 8),
                      TextField(
                        controller: _companyCtrl,
                        onChanged: (_) => setState(() {}),
                        decoration: InputDecoration(
                          hintText: 'Company Name',
                          hintStyle: const TextStyle(
                            fontSize: 13,
                            color: AppColors.textMuted,
                          ),
                          prefixIcon: const Icon(
                            Icons.business_outlined,
                            size: 18,
                            color: AppColors.textMuted,
                          ),
                          filled: true,
                          fillColor: AppColors.background,
                          isDense: true,
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 10,
                          ),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                            borderSide:
                                const BorderSide(color: AppColors.border),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10),
                            borderSide:
                                const BorderSide(color: AppColors.border),
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton(
                              onPressed: hasDraftOrActiveFilters
                                  ? () => _resetFilters(provider)
                                  : null,
                              style: OutlinedButton.styleFrom(
                                foregroundColor: AppColors.textPrimary,
                                backgroundColor: AppColors.surface,
                                side: const BorderSide(color: AppColors.border),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 10,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(10),
                                ),
                              ),
                              child: const Text(
                                'Reset Filters',
                                style: TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: ElevatedButton(
                              onPressed: () => _applyFilters(provider),
                              style: ElevatedButton.styleFrom(
                                backgroundColor: AppColors.accentGreen,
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
                              child: const Text(
                                'Apply',
                                style: TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
        Expanded(
          child: PageView(
            controller: _pageController,
            onPageChanged: (index) {
              setState(() => _activeTab = index);
            },
            children: [
              _FollowUpListView(
                items: myItems,
                isTeamTab: false,
                onRefresh: provider.loadLeadsData,
                onTapItem: _showFollowUpDetails,
              ),
              _FollowUpListView(
                items: teamItems,
                isTeamTab: true,
                incompleteCount: provider.incompleteTeamFollowUps.length,
                isSaving: provider.isSaving,
                onSendBulkReminders: () => _sendBulkTeamReminders(provider),
                onSendReminder: (item) => _sendSingleReminder(provider, item),
                onRefresh: provider.loadLeadsData,
                onTapItem: _showFollowUpDetails,
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _DateFilterButton extends StatelessWidget {
  const _DateFilterButton({
    required this.icon,
    required this.label,
    required this.isActive,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool isActive;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return OutlinedButton.icon(
      onPressed: onTap,
      icon: Icon(
        icon,
        size: 15,
        color: isActive ? AppColors.primary : AppColors.textMuted,
      ),
      label: Text(
        label,
        style: TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: isActive ? AppColors.primary : AppColors.textSecondary,
        ),
      ),
      style: OutlinedButton.styleFrom(
        backgroundColor: isActive ? AppColors.primarySoft : AppColors.surface,
        side: BorderSide(
          color: isActive ? AppColors.primary : AppColors.border,
        ),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10),
        ),
      ),
    );
  }
}

class _SlidingFollowUpSwitch extends StatelessWidget {
  const _SlidingFollowUpSwitch({
    required this.activeIndex,
    required this.myCount,
    required this.teamCount,
    required this.onChanged,
  });

  final int activeIndex;
  final int myCount;
  final int teamCount;
  final ValueChanged<int> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 46,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border),
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final tabWidth = constraints.maxWidth / 2;
          return Stack(
            children: [
              AnimatedPositioned(
                duration: const Duration(milliseconds: 240),
                curve: Curves.easeOutCubic,
                left: activeIndex == 0 ? 0 : tabWidth,
                top: 0,
                bottom: 0,
                width: tabWidth,
                child: Container(
                  decoration: BoxDecoration(
                    color: AppColors.accentGreen,
                    borderRadius: BorderRadius.circular(10),
                  ),
                ),
              ),
              Row(
                children: [
                  Expanded(
                    child: _SwitchTabLabel(
                      label: 'My Follow-up History',
                      count: myCount,
                      isActive: activeIndex == 0,
                      onTap: () => onChanged(0),
                    ),
                  ),
                  Expanded(
                    child: _SwitchTabLabel(
                      label: 'My Team History',
                      count: teamCount,
                      isActive: activeIndex == 1,
                      onTap: () => onChanged(1),
                    ),
                  ),
                ],
              ),
            ],
          );
        },
      ),
    );
  }
}

class _SwitchTabLabel extends StatelessWidget {
  const _SwitchTabLabel({
    required this.label,
    required this.count,
    required this.isActive,
    required this.onTap,
  });

  final String label;
  final int count;
  final bool isActive;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: onTap,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 12.5,
                    fontWeight: FontWeight.w700,
                    color: isActive ? Colors.white : AppColors.textSecondary,
                  ),
                ),
                const SizedBox(width: 5),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 1.5,
                  ),
                  decoration: BoxDecoration(
                    color: isActive
                        ? Colors.white.withValues(alpha: 0.22)
                        : AppColors.background,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Text(
                    '$count',
                    style: TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w700,
                      color: isActive ? Colors.white : AppColors.textSecondary,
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

class _FollowUpListView extends StatelessWidget {
  const _FollowUpListView({
    required this.items,
    required this.isTeamTab,
    required this.onRefresh,
    required this.onTapItem,
    this.incompleteCount = 0,
    this.isSaving = false,
    this.onSendBulkReminders,
    this.onSendReminder,
  });

  final List<FollowUpModel> items;
  final bool isTeamTab;
  final int incompleteCount;
  final bool isSaving;
  final Future<void> Function() onRefresh;
  final ValueChanged<FollowUpModel> onTapItem;
  final VoidCallback? onSendBulkReminders;
  final ValueChanged<FollowUpModel>? onSendReminder;

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) {
      return Center(
        child: Container(
          margin: const EdgeInsets.all(16),
          width: double.infinity,
          padding: const EdgeInsets.symmetric(vertical: 48, horizontal: 20),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.border),
          ),
          child: const Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                Icons.inbox_outlined,
                size: 42,
                color: AppColors.textMuted,
              ),
              SizedBox(height: 8),
              Text(
                'No data',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: AppColors.textMuted,
                ),
              ),
            ],
          ),
        ),
      );
    }

    return RefreshIndicator(
      color: AppColors.accentGreen,
      onRefresh: onRefresh,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
        children: [
          if (isTeamTab && incompleteCount > 0 && onSendBulkReminders != null)
            Container(
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              decoration: BoxDecoration(
                color: AppColors.warningBg,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: AppColors.warningText.withValues(alpha: 0.3),
                ),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.notifications_active_outlined,
                    size: 16,
                    color: AppColors.warningText,
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      '$incompleteCount incomplete team follow-up${incompleteCount == 1 ? '' : 's'}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  ElevatedButton.icon(
                    onPressed: isSaving ? null : onSendBulkReminders,
                    icon: const Icon(Icons.send_rounded, size: 13),
                    label: const Text(
                      'Remind All',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.warningText,
                      foregroundColor: Colors.white,
                      elevation: 0,
                      minimumSize: Size.zero,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          for (var i = 0; i < items.length; i++) ...[
            _FollowUpItemCard(
              key: ValueKey('followup_card_${items[i].id}'),
              item: items[i],
              showReminderAction: isTeamTab && !items[i].isCompleted,
              onTap: () => onTapItem(items[i]),
              onSendReminder: onSendReminder == null
                  ? null
                  : () => onSendReminder!(items[i]),
            ),
            if (i < items.length - 1) const SizedBox(height: 10),
          ],
        ],
      ),
    );
  }
}

class _FollowUpItemCard extends StatelessWidget {
  const _FollowUpItemCard({
    super.key,
    required this.item,
    required this.onTap,
    this.showReminderAction = false,
    this.onSendReminder,
  });

  final FollowUpModel item;
  final VoidCallback onTap;
  final bool showReminderAction;
  final VoidCallback? onSendReminder;

  @override
  Widget build(BuildContext context) {
    final (badgeBg, badgeText) = _statusColors(item.status);
    final overdue = item.isOverdue;

    return Container(
      decoration: BoxDecoration(
        color: overdue
            ? AppColors.danger.withValues(alpha: 0.04)
            : AppColors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: overdue
              ? AppColors.danger.withValues(alpha: 0.5)
              : AppColors.border,
          width: overdue ? 1.4 : 1,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.03),
            blurRadius: 12,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(18),
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: onTap,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(18),
            child: IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (overdue)
                    Container(width: 5, color: AppColors.danger),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            item.companyName.isNotEmpty
                                ? item.companyName
                                : item.leadName,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              color: AppColors.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Client: ${item.leadName} • Followed By ${item.employeeName}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 12,
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    if (overdue) ...[
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.danger.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.warning_amber_rounded,
                              size: 12,
                              color: AppColors.danger,
                            ),
                            SizedBox(width: 3),
                            Text(
                              'Overdue',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w800,
                                color: AppColors.danger,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 5),
                    ],
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 9,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: badgeBg,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        item.status,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: badgeText,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    if (item.enquiry != null)
                      _MetaPill(label: item.enquiry!),
                    if (item.port != null) _MetaPill(label: item.port!),
                    if (item.creditPeriod != null)
                      _MetaPill(label: 'Credit: ${item.creditPeriod!}'),
                  ],
                ),
                if (item.remarks != null && item.remarks!.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 7,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.background,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      'Remarks: ${item.remarks!}',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 8),
                Wrap(
                  spacing: 12,
                  runSpacing: 4,
                  children: [
                    Text(
                      'Date: ${DateRangeBar.formatShort(item.scheduledAt)}',
                      style: const TextStyle(
                        fontSize: 11.5,
                        color: AppColors.textMuted,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    if (item.nextFollowUpAt != null)
                      Text(
                        overdue
                            ? 'Overdue • ${DateRangeBar.formatShort(item.nextFollowUpAt!)}'
                            : 'Next Follow-up: ${DateRangeBar.formatShort(item.nextFollowUpAt!)}',
                        style: TextStyle(
                          fontSize: 11.5,
                          color: overdue ? AppColors.danger : AppColors.primary,
                          fontWeight:
                              overdue ? FontWeight.w700 : FontWeight.w600,
                        ),
                      ),
                  ],
                ),
                if (showReminderAction && onSendReminder != null) ...[
                  const SizedBox(height: 10),
                  SizedBox(
                    width: double.infinity,
                    child: Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        if (item.reminderSentAt != null)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.infoBg,
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Text(
                              'Reminder sent (${item.reminderCount})',
                              style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: AppColors.infoText,
                              ),
                            ),
                          )
                        else
                          const SizedBox.shrink(),
                        OutlinedButton.icon(
                          onPressed: onSendReminder,
                          icon: const Icon(
                            Icons.notifications_active_outlined,
                            size: 15,
                          ),
                          label: Text(
                            item.reminderSentAt != null
                                ? 'Resend Reminder'
                                : 'Send Reminder',
                            style: const TextStyle(
                              fontSize: 11.5,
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
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 6,
                            ),
                            minimumSize: Size.zero,
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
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

  static (Color, Color) _statusColors(String status) {
    switch (status.toLowerCase()) {
      case 'completed':
        return (AppColors.successBg, AppColors.successText);
      case 'pending':
        return (AppColors.warningBg, AppColors.warningText);
      default:
        return (AppColors.infoBg, AppColors.infoText);
    }
  }
}

class _MetaPill extends StatelessWidget {
  const _MetaPill({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: AppColors.primarySoft,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        label,
        style: const TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w600,
          color: AppColors.primary,
        ),
      ),
    );
  }
}

class _FollowUpDetailsScreen extends StatefulWidget {
  const _FollowUpDetailsScreen({
    required this.initialItem,
    required this.onSendReminder,
  });

  final FollowUpModel initialItem;
  final Future<void> Function(FollowUpModel item, String? message) onSendReminder;

  @override
  State<_FollowUpDetailsScreen> createState() => _FollowUpDetailsScreenState();
}

class _FollowUpDetailsScreenState extends State<_FollowUpDetailsScreen> {
  late final TextEditingController _noteCtrl;

  @override
  void initState() {
    super.initState();
    _noteCtrl = TextEditingController();
  }

  @override
  void dispose() {
    _noteCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Consumer<LeadProvider>(
      builder: (context, provider, _) {
        final item = provider.followUps.firstWhere(
          (f) => f.id == widget.initialItem.id,
          orElse: () => widget.initialItem,
        );
        final overdue = item.isOverdue;

        return Scaffold(
          backgroundColor: AppColors.background,
          appBar: AppBar(
            backgroundColor: AppColors.surface,
            surfaceTintColor: Colors.transparent,
            elevation: 0,
            leading: IconButton(
              tooltip: 'Back',
              onPressed: () {
                FocusScope.of(context).unfocus();
                Navigator.of(context).pop();
              },
              icon: const Icon(
                Icons.arrow_back_rounded,
                color: AppColors.textPrimary,
              ),
            ),
            title: const Text(
              'Follow-up Details',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.w800,
                color: AppColors.textPrimary,
              ),
            ),
          ),
          body: SafeArea(
            top: false,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 28),
              children: [
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(
                      color: overdue
                          ? AppColors.danger.withValues(alpha: 0.45)
                          : AppColors.border,
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        item.companyName.isNotEmpty
                            ? item.companyName
                            : item.leadName,
                        style: const TextStyle(
                          fontSize: 19,
                          fontWeight: FontWeight.w800,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        children: [
                          if (overdue)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 9,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.danger.withValues(alpha: 0.14),
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: const Text(
                                'Overdue',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w800,
                                  color: AppColors.danger,
                                ),
                              ),
                            ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 9,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.infoBg,
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Text(
                              item.status,
                              style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: AppColors.infoText,
                              ),
                            ),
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
                    children: [
                      _DetailRow('Client Name', item.leadName),
                      _DetailRow('Company Name', item.companyName),
                      _DetailRow('Status', item.status),
                      _DetailRow(
                        'Next Follow-up',
                        item.nextFollowUpAt != null
                            ? DateRangeBar.formatShort(item.nextFollowUpAt!)
                            : '—',
                      ),
                      _DetailRow('Followed By', item.employeeName),
                      _DetailRow('Client Email', item.clientEmail ?? '—'),
                      _DetailRow('Client Phone', item.clientPhone ?? '—'),
                      _DetailRow(
                        'Date',
                        DateRangeBar.formatShort(item.scheduledAt),
                      ),
                      _DetailRow('Remarks', item.remarks ?? '—'),
                      _DetailRow('Enquiry', item.enquiry ?? '—'),
                      _DetailRow('Port', item.port ?? '—'),
                      _DetailRow('Credit Period', item.creditPeriod ?? '—'),
                      if (item.reminderSentAt != null)
                        _DetailRow(
                          'Reminder Sent',
                          '${item.reminderCount}x (${DateRangeBar.formatShort(item.reminderSentAt!)})',
                        ),
                    ],
                  ),
                ),
                if (!item.isMine && !item.isCompleted) ...[
                  const SizedBox(height: 14),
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
                          'Send Reminder to ${item.employeeName}',
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 8),
                        TextField(
                          controller: _noteCtrl,
                          decoration: InputDecoration(
                            hintText:
                                'Reminder message for ${item.employeeName} (optional)',
                            hintStyle: const TextStyle(
                              fontSize: 12.5,
                              color: AppColors.textMuted,
                            ),
                            filled: true,
                            fillColor: AppColors.background,
                            isDense: true,
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 10,
                            ),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(10),
                              borderSide:
                                  const BorderSide(color: AppColors.border),
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(10),
                              borderSide:
                                  const BorderSide(color: AppColors.border),
                            ),
                          ),
                        ),
                        const SizedBox(height: 10),
                        SizedBox(
                          width: double.infinity,
                          child: ElevatedButton.icon(
                            onPressed: provider.isSaving
                                ? null
                                : () async {
                                    final msg = _noteCtrl.text;
                                    FocusScope.of(context).unfocus();
                                    await widget.onSendReminder(item, msg);
                                    if (mounted) {
                                      _noteCtrl.clear();
                                    }
                                  },
                            icon: const Icon(
                              Icons.notifications_active_outlined,
                              size: 17,
                            ),
                            label: Text(
                              'Send Reminder to ${item.employeeName}',
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            style: ElevatedButton.styleFrom(
                              backgroundColor: AppColors.warningText,
                              foregroundColor: Colors.white,
                              elevation: 0,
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
              ],
            ),
          ),
        );
      },
    );
  }
}

class _DetailRow extends StatelessWidget {
  const _DetailRow(this.label, this.value);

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
            width: 112,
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
