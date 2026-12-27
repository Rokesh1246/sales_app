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
                          'Lead Follow-Up List',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 18.5,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -0.3,
                            color: AppColors.textPrimary,
                            height: 1.1,
                          ),
                        ),
                        SizedBox(height: 2),
                        Text(
                          'Calls, schedules & team reminders',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w500,
                            color: AppColors.textMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  ElevatedButton.icon(
                    onPressed: () => _handleDownload(provider),
                    icon: const Icon(Icons.download_rounded, size: 15.5),
                    label: const Text(
                      'Download',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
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
                        borderRadius: BorderRadius.circular(12),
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
                        borderRadius: BorderRadius.circular(11),
                        child: Container(
                          width: 38,
                          height: 38,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(11),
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
                            width: 9.5,
                            height: 9.5,
                            decoration: BoxDecoration(
                              color: AppColors.accentGreen,
                              shape: BoxShape.circle,
                              border: Border.all(color: Colors.white, width: 1.5),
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
      height: 48,
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: AppColors.divider,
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
                    gradient: const LinearGradient(
                      colors: [AppColors.accentGreenDark, AppColors.teal],
                      begin: Alignment.centerLeft,
                      end: Alignment.centerRight,
                    ),
                    borderRadius: BorderRadius.circular(11),
                    boxShadow: [
                      BoxShadow(
                        color: AppColors.accentGreenDark.withValues(alpha: 0.25),
                        blurRadius: 8,
                        offset: const Offset(0, 2),
                      ),
                    ],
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
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: AppColors.border),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 58,
                height: 58,
                decoration: const BoxDecoration(
                  color: AppColors.divider,
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.inbox_outlined,
                  size: 30,
                  color: AppColors.textMuted,
                ),
              ),
              const SizedBox(height: 12),
              const Text(
                'No data',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textSecondary,
                ),
              ),
              const SizedBox(height: 4),
              const Text(
                'Try adjusting filters or pull down to refresh.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 12,
                  color: AppColors.textMuted,
                ),
              ),
            ],
          ),
        ),
      );
    }

    final pendingCount = items.where((e) => !e.isCompleted).length;
    final overdueCount = items.where((e) => e.isOverdue).length;

    return RefreshIndicator(
      color: AppColors.accentGreen,
      onRefresh: onRefresh,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 6, 16, 24),
        children: [
          Container(
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: AppColors.border.withValues(alpha: 0.8),
              ),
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
                _FuStatColumn(
                  count: items.length,
                  label: 'All Records',
                  color: AppColors.navyBlue,
                ),
                Container(width: 1, height: 28, color: AppColors.divider),
                _FuStatColumn(
                  count: pendingCount,
                  label: 'Pending',
                  color: AppColors.warningText,
                ),
                Container(width: 1, height: 28, color: AppColors.divider),
                _FuStatColumn(
                  count: overdueCount,
                  label: 'Past Due',
                  color: AppColors.danger,
                ),
              ],
            ),
          ),
          if (isTeamTab && incompleteCount > 0 && onSendBulkReminders != null)
            Container(
              margin: const EdgeInsets.only(bottom: 12),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: AppColors.warningBg,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: AppColors.warningText.withValues(alpha: 0.35),
                ),
              ),
              child: Row(
                children: [
                  Container(
                    width: 30,
                    height: 30,
                    decoration: BoxDecoration(
                      color: AppColors.warningText.withValues(alpha: 0.14),
                      borderRadius: BorderRadius.circular(9),
                    ),
                    child: const Icon(
                      Icons.notifications_active_outlined,
                      size: 16,
                      color: AppColors.warningText,
                    ),
                  ),
                  const SizedBox(width: 9),
                  Expanded(
                    child: Text(
                      '$incompleteCount incomplete team follow-up${incompleteCount == 1 ? '' : 's'}',
                      maxLines: 2,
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
                        horizontal: 11,
                        vertical: 7,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(9),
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

String _fuInitials(String text) {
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
    final title =
        item.companyName.isNotEmpty ? item.companyName : item.leadName;
    final accentColor = overdue ? AppColors.danger : badgeText;
    final accentBg =
        overdue ? AppColors.danger.withValues(alpha: 0.12) : badgeBg;

    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: overdue
              ? AppColors.danger.withValues(alpha: 0.4)
              : AppColors.border.withValues(alpha: 0.8),
          width: overdue ? 1.2 : 1,
        ),
        boxShadow: [
          BoxShadow(
            color: (overdue ? AppColors.danger : AppColors.navyBlue)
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
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: 42,
                      height: 42,
                      decoration: BoxDecoration(
                        color: accentBg,
                        borderRadius: BorderRadius.circular(13),
                        border: Border.all(
                          color: accentColor.withValues(alpha: 0.18),
                        ),
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        _fuInitials(title),
                        style: TextStyle(
                          fontSize: 13.5,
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
                            title,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                              letterSpacing: -0.25,
                              color: AppColors.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 3),
                          Text(
                            'Client: ${item.leadName} • Followed By ${item.employeeName}',
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w500,
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 6),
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
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                          color: badgeText,
                        ),
                      ),
                    ),
                  ],
                ),
                if (overdue ||
                    item.enquiry != null ||
                    item.port != null ||
                    item.creditPeriod != null) ...[
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      if (overdue)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3.5,
                          ),
                          decoration: BoxDecoration(
                            color: AppColors.danger.withValues(alpha: 0.13),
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
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.w800,
                                  color: AppColors.danger,
                                ),
                              ),
                            ],
                          ),
                        ),
                      if (item.enquiry != null)
                        _MetaPill(
                          label: item.enquiry!,
                          icon: Icons.local_shipping_outlined,
                        ),
                      if (item.port != null)
                        _MetaPill(
                          label: item.port!,
                          icon: Icons.anchor_rounded,
                        ),
                      if (item.creditPeriod != null)
                        _MetaPill(
                          label: 'Credit: ${item.creditPeriod!}',
                          icon: Icons.account_balance_wallet_outlined,
                        ),
                    ],
                  ),
                ],
                if (item.remarks != null && item.remarks!.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 11,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.background,
                      borderRadius: BorderRadius.circular(10),
                      border: Border(
                        left: BorderSide(
                          color: accentColor.withValues(alpha: 0.7),
                          width: 2.5,
                        ),
                      ),
                    ),
                    child: Text(
                      item.remarks!,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12,
                        height: 1.32,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 10),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.only(top: 9),
                  decoration: const BoxDecoration(
                    border: Border(
                      top: BorderSide(color: AppColors.divider),
                    ),
                  ),
                  child: Wrap(
                    spacing: 12,
                    runSpacing: 5,
                    children: [
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.calendar_today_rounded,
                            size: 12,
                            color: AppColors.textMuted,
                          ),
                          const SizedBox(width: 4),
                          Flexible(
                            child: Text(
                              'Date: ${DateRangeBar.formatShort(item.scheduledAt)}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 11.5,
                                color: AppColors.textMuted,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                      if (item.nextFollowUpAt != null)
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              overdue
                                  ? Icons.event_busy_rounded
                                  : Icons.event_available_rounded,
                              size: 13,
                              color:
                                  overdue ? AppColors.danger : AppColors.primary,
                            ),
                            const SizedBox(width: 4),
                            Flexible(
                              child: Text(
                                overdue
                                    ? 'Overdue • ${DateRangeBar.formatShort(item.nextFollowUpAt!)}'
                                    : 'Next Follow-up: ${DateRangeBar.formatShort(item.nextFollowUpAt!)}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 11.5,
                                  color: overdue
                                      ? AppColors.danger
                                      : AppColors.primary,
                                  fontWeight: overdue
                                      ? FontWeight.w700
                                      : FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        ),
                    ],
                  ),
                ),
                if (showReminderAction && onSendReminder != null) ...[
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.only(top: 9),
                    decoration: const BoxDecoration(
                      border: Border(
                        top: BorderSide(color: AppColors.divider),
                      ),
                    ),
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
                            size: 14.5,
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
                              horizontal: 11,
                              vertical: 6.5,
                            ),
                            minimumSize: Size.zero,
                            tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(9),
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

class _FuStatColumn extends StatelessWidget {
  const _FuStatColumn({
    required this.count,
    required this.label,
    required this.color,
  });

  final int count;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Expanded(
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
            style: const TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w600,
              color: AppColors.textMuted,
            ),
          ),
        ],
      ),
    );
  }
}

class _MetaPill extends StatelessWidget {
  const _MetaPill({required this.label, this.icon});

  final String label;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8.5, vertical: 3.5),
      decoration: BoxDecoration(
        color: AppColors.divider,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 11.5, color: AppColors.textSecondary),
            const SizedBox(width: 4),
          ],
          Text(
            label,
            style: const TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w600,
              color: AppColors.textSecondary,
            ),
          ),
        ],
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
        final (badgeBg, badgeText) = _FollowUpItemCard._statusColors(item.status);
        final title =
            item.companyName.isNotEmpty ? item.companyName : item.leadName;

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
                // Hero card
                Container(
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: overdue
                          ? const [Color(0xFF7F1D1D), Color(0xFFB91C1C)]
                          : const [AppColors.navyBlue, Color(0xFF006D77)],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(20),
                    boxShadow: [
                      BoxShadow(
                        color: (overdue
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
                            width: 48,
                            height: 48,
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.16),
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: Colors.white.withValues(alpha: 0.25),
                              ),
                            ),
                            alignment: Alignment.center,
                            child: Text(
                              _fuInitials(title),
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w800,
                                color: Colors.white,
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  title,
                                  style: const TextStyle(
                                    fontSize: 18.5,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: -0.2,
                                    color: Colors.white,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  'Client: ${item.leadName} • Followed By ${item.employeeName}',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w500,
                                    color: Colors.white.withValues(alpha: 0.85),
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
                          if (overdue)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 9,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.white,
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
                              color: Colors.white.withValues(alpha: 0.18),
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Text(
                              item.status,
                              style: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                // Key dates row
                Row(
                  children: [
                    Expanded(
                      child: _DateHighlightCard(
                        icon: Icons.calendar_today_rounded,
                        label: 'Date',
                        value: DateRangeBar.formatShort(item.scheduledAt),
                        accent: AppColors.primary,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _DateHighlightCard(
                        icon: overdue
                            ? Icons.event_busy_rounded
                            : Icons.event_available_rounded,
                        label: 'Next Follow-up',
                        value: item.nextFollowUpAt != null
                            ? DateRangeBar.formatShort(item.nextFollowUpAt!)
                            : '—',
                        accent: overdue
                            ? AppColors.danger
                            : (item.nextFollowUpAt != null
                                ? AppColors.accentGreenDark
                                : AppColors.textMuted),
                        highlightDanger: overdue,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                // Client & contact section
                _FuSectionCard(
                  title: 'Client & Contact',
                  icon: Icons.person_outline_rounded,
                  child: Column(
                    children: [
                      _DetailRow(
                        'Client Name',
                        item.leadName,
                        icon: Icons.person_outline_rounded,
                      ),
                      _DetailRow(
                        'Company Name',
                        item.companyName,
                        icon: Icons.business_outlined,
                      ),
                      _DetailRow(
                        'Followed By',
                        item.employeeName,
                        icon: Icons.badge_outlined,
                      ),
                      _DetailRow(
                        'Client Email',
                        item.clientEmail ?? '—',
                        icon: Icons.mail_outline_rounded,
                      ),
                      _DetailRow(
                        'Client Phone',
                        item.clientPhone ?? '—',
                        icon: Icons.phone_outlined,
                        showDivider: false,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                // Shipment & status section
                _FuSectionCard(
                  title: 'Follow-up Summary',
                  icon: Icons.local_shipping_outlined,
                  child: Column(
                    children: [
                      _DetailRow(
                        'Status',
                        item.status,
                        valueColor: badgeText,
                        icon: Icons.flag_outlined,
                      ),
                      _DetailRow(
                        'Enquiry',
                        item.enquiry ?? '—',
                        icon: Icons.category_outlined,
                      ),
                      _DetailRow(
                        'Port',
                        item.port ?? '—',
                        icon: Icons.anchor_rounded,
                      ),
                      _DetailRow(
                        'Credit Period',
                        item.creditPeriod ?? '—',
                        icon: Icons.account_balance_wallet_outlined,
                        showDivider: item.reminderSentAt != null,
                      ),
                      if (item.reminderSentAt != null)
                        _DetailRow(
                          'Reminder Sent',
                          '${item.reminderCount}x (${DateRangeBar.formatShort(item.reminderSentAt!)})',
                          icon: Icons.notifications_active_outlined,
                          valueColor: AppColors.infoText,
                          showDivider: false,
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                // Remarks card
                _FuSectionCard(
                  title: 'Remarks',
                  icon: Icons.sticky_note_2_outlined,
                  child: Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 11,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.primary.withValues(alpha: 0.05),
                      borderRadius: BorderRadius.circular(12),
                      border: const Border(
                        left: BorderSide(color: AppColors.primary, width: 3),
                      ),
                    ),
                    child: Text(
                      (item.remarks != null && item.remarks!.isNotEmpty)
                          ? item.remarks!
                          : '—',
                      style: const TextStyle(
                        fontSize: 13,
                        height: 1.4,
                        fontWeight: FontWeight.w500,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ),
                ),
                if (!item.isMine && !item.isCompleted) ...[
                  const SizedBox(height: 14),
                  Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(
                        color: AppColors.warningText.withValues(alpha: 0.35),
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: AppColors.warningText.withValues(alpha: 0.06),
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
                              width: 30,
                              height: 30,
                              decoration: BoxDecoration(
                                color: AppColors.warningBg,
                                borderRadius: BorderRadius.circular(9),
                              ),
                              child: const Icon(
                                Icons.notifications_active_outlined,
                                size: 17,
                                color: AppColors.warningText,
                              ),
                            ),
                            const SizedBox(width: 9),
                            Expanded(
                              child: Text(
                                'Send Reminder to ${item.employeeName}',
                                style: const TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w800,
                                  color: AppColors.textPrimary,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        TextField(
                          controller: _noteCtrl,
                          maxLines: 2,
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
                              vertical: 11,
                            ),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide:
                                  const BorderSide(color: AppColors.border),
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide:
                                  const BorderSide(color: AppColors.border),
                            ),
                            focusedBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                              borderSide: const BorderSide(
                                color: AppColors.warningText,
                                width: 1.3,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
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
                              padding: const EdgeInsets.symmetric(vertical: 13),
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

class _FuSectionCard extends StatelessWidget {
  const _FuSectionCard({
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
          const SizedBox(height: 11),
          child,
        ],
      ),
    );
  }
}

class _DateHighlightCard extends StatelessWidget {
  const _DateHighlightCard({
    required this.icon,
    required this.label,
    required this.value,
    required this.accent,
    this.highlightDanger = false,
  });

  final IconData icon;
  final String label;
  final String value;
  final Color accent;
  final bool highlightDanger;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: highlightDanger
            ? AppColors.danger.withValues(alpha: 0.07)
            : AppColors.surface,
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: accent.withValues(alpha: 0.22)),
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
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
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

class _DetailRow extends StatelessWidget {
  const _DetailRow(
    this.label,
    this.value, {
    this.icon,
    this.valueColor,
    this.showDivider = true,
  });

  final String label;
  final String value;
  final IconData? icon;
  final Color? valueColor;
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
              child: Icon(icon, size: 15.5, color: AppColors.textMuted),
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
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w600,
                color: valueColor ?? AppColors.textPrimary,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
