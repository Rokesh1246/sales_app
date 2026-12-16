import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../core/constants/app_colors.dart';
import '../../models/followup_model.dart';
import '../../providers/lead_provider.dart';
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

  @override
  void initState() {
    super.initState();
    _activeTab = widget.initialTabIndex.clamp(0, 1);
    _pageController = PageController(initialPage: _activeTab);
    _companyCtrl = TextEditingController(
      text: context.read<LeadProvider>().followUpCompanyQuery,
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

  Future<void> _pickDateRange(LeadProvider provider) async {
    final now = DateTime.now();
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: DateTime(2035),
      initialDateRange: provider.followUpDateRange ??
          DateTimeRange(
            start: now.subtract(const Duration(days: 7)),
            end: now,
          ),
    );
    if (picked != null) {
      provider.setFollowUpDateRange(picked);
    }
  }

  Future<void> _pickSingleDate(LeadProvider provider) async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      initialDate: provider.followUpSingleDate ?? now,
      firstDate: DateTime(2020),
      lastDate: DateTime(2035),
    );
    if (picked != null) {
      provider.setFollowUpSingleDate(picked);
    }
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

  void _showFollowUpDetails(FollowUpModel item) {
    showDialog<void>(
      context: context,
      builder: (dialogContext) => Dialog(
        backgroundColor: AppColors.surface,
        surfaceTintColor: Colors.transparent,
        insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: 440,
            maxHeight: MediaQuery.of(context).size.height * 0.8,
          ),
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 18),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        item.companyName.isNotEmpty
                            ? item.companyName
                            : item.leadName,
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ),
                    IconButton(
                      tooltip: 'Close',
                      onPressed: () => Navigator.of(dialogContext).pop(),
                      icon: const Icon(Icons.close_rounded),
                    ),
                  ],
                ),
                const Divider(),
                const SizedBox(height: 6),
                _DetailRow('Client Name', item.leadName),
                _DetailRow('Company Name', item.companyName),
                _DetailRow(
                  'Next Follow-up',
                  item.nextFollowUpAt != null
                      ? DateRangeBar.formatShort(item.nextFollowUpAt!)
                      : '—',
                ),
                _DetailRow('Followed By', item.employeeName),
                _DetailRow('Client Email', item.clientEmail ?? '—'),
                _DetailRow('Client Phone', item.clientPhone ?? '—'),
                _DetailRow('Date', DateRangeBar.formatShort(item.scheduledAt)),
                _DetailRow('Remarks', item.remarks ?? '—'),
                _DetailRow('Enquiry', item.enquiry ?? '—'),
                _DetailRow('Port', item.port ?? '—'),
                _DetailRow('Credit Period', item.creditPeriod ?? '—'),
              ],
            ),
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

    final rangeText = provider.followUpDateRange != null
        ? '${DateRangeBar.formatShort(provider.followUpDateRange!.start)} -> ${DateRangeBar.formatShort(provider.followUpDateRange!.end)}'
        : 'Start Date -> End Date';

    final singleDateText = provider.followUpSingleDate != null
        ? DateRangeBar.formatShort(provider.followUpSingleDate!)
        : 'Follow-up Date';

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
                  Expanded(
                    child: Text(
                      'Lead Follow-Up List',
                      style: const TextStyle(
                        fontSize: 21,
                        fontWeight: FontWeight.w800,
                        color: AppColors.textPrimary,
                      ),
                    ),
                  ),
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
                        horizontal: 12,
                        vertical: 9,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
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
              const SizedBox(height: 12),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    _DateFilterButton(
                      icon: Icons.date_range_rounded,
                      label: rangeText,
                      isActive: provider.followUpDateRange != null,
                      onTap: () => _pickDateRange(provider),
                    ),
                    const SizedBox(width: 8),
                    _DateFilterButton(
                      icon: Icons.calendar_today_rounded,
                      label: singleDateText,
                      isActive: provider.followUpSingleDate != null,
                      onTap: () => _pickSingleDate(provider),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _companyCtrl,
                      onChanged: provider.setFollowUpCompanyQuery,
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
                        fillColor: AppColors.surface,
                        isDense: true,
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 10,
                        ),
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
                  ),
                  const SizedBox(width: 8),
                  OutlinedButton(
                    onPressed: provider.hasActiveFollowUpFilters
                        ? () {
                            _companyCtrl.clear();
                            provider.resetFollowUpFilters();
                          }
                        : null,
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.textPrimary,
                      backgroundColor: AppColors.surface,
                      side: const BorderSide(color: AppColors.border),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 11,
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
                ],
              ),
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
                onRefresh: provider.loadLeadsData,
                onTapItem: _showFollowUpDetails,
              ),
              _FollowUpListView(
                items: teamItems,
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
    required this.onRefresh,
    required this.onTapItem,
  });

  final List<FollowUpModel> items;
  final Future<void> Function() onRefresh;
  final ValueChanged<FollowUpModel> onTapItem;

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
      child: ListView.separated(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
        itemCount: items.length,
        separatorBuilder: (_, _) => const SizedBox(height: 12),
        itemBuilder: (context, index) {
          final item = items[index];
          return _FollowUpItemCard(
            item: item,
            onTap: () => onTapItem(item),
          );
        },
      ),
    );
  }
}

class _FollowUpItemCard extends StatelessWidget {
  const _FollowUpItemCard({
    required this.item,
    required this.onTap,
  });

  final FollowUpModel item;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final (badgeBg, badgeText) = _statusColors(item.status);

    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: AppColors.border),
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
                        'Next Follow-up: ${DateRangeBar.formatShort(item.nextFollowUpAt!)}',
                        style: const TextStyle(
                          fontSize: 11.5,
                          color: AppColors.primary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                  ],
                ),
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
