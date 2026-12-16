import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../core/constants/app_colors.dart';
import '../../../models/lead_model.dart';
import '../../../providers/dashboard_provider.dart';

/// Top date-range display bar that opens an interactive From-To calendar sheet on tap.
class DateRangeBar extends StatelessWidget {
  const DateRangeBar({super.key});

  static const _shortMonths = [
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];

  static String formatShort(DateTime date) {
    return '${date.day} ${_shortMonths[date.month - 1]} ${date.year}';
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<DashboardProvider>();
    final range = provider.selectedRange;
    final leadsCount = provider.leadsInSelectedRange.length;
    final isSingleDay = range.start.year == range.end.year &&
        range.start.month == range.end.month &&
        range.start.day == range.end.day;
    final dateText = isSingleDay
        ? formatShort(range.start)
        : '${formatShort(range.start)} - ${formatShort(range.end)}';

    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.05),
            blurRadius: 14,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(18),
        child: InkWell(
          borderRadius: BorderRadius.circular(18),
          onTap: () => _DateRangePickerSheet.show(context),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            child: Row(
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: AppColors.accentGreen.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(
                    Icons.calendar_month_rounded,
                    size: 20,
                    color: AppColors.accentGreenDark,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Selected Date Range',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: AppColors.textMuted,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        dateText,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 6),
                InkWell(
                  borderRadius: BorderRadius.circular(20),
                  onTap: () => _FilteredLeadsSheet.show(context),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.primarySoft,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      '$leadsCount Leads',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: AppColors.primary,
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

class _DateRangePickerSheet extends StatefulWidget {
  const _DateRangePickerSheet({
    required this.initialStart,
    required this.initialEnd,
    required this.today,
  });

  final DateTime initialStart;
  final DateTime initialEnd;
  final DateTime today;

  static Future<void> show(BuildContext context) {
    final provider = context.read<DashboardProvider>();
    return showDialog<void>(
      context: context,
      builder: (_) => _DateRangePickerSheet(
        initialStart: provider.selectedRange.start,
        initialEnd: provider.selectedRange.end,
        today: provider.today,
      ),
    );
  }

  @override
  State<_DateRangePickerSheet> createState() => _DateRangePickerSheetState();
}

class _DateRangePickerSheetState extends State<_DateRangePickerSheet> {
  static const _monthNames = [
    'January',
    'February',
    'March',
    'April',
    'May',
    'June',
    'July',
    'August',
    'September',
    'October',
    'November',
    'December',
  ];

  static const _weekdays = ['Sun', 'Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat'];

  late DateTime _start;
  late DateTime _end;
  late DateTime _visibleMonth;
  bool _pickingEnd = false;

  @override
  void initState() {
    super.initState();
    _start = _norm(widget.initialStart);
    _end = _norm(widget.initialEnd);
    _visibleMonth = DateTime(_end.year, _end.month);
  }

  static DateTime _norm(DateTime d) => DateTime(d.year, d.month, d.day);

  void _onTapDay(DateTime day) {
    final normalized = _norm(day);
    setState(() {
      if (!_pickingEnd) {
        _start = normalized;
        _end = normalized;
        _pickingEnd = true;
      } else {
        if (normalized.isBefore(_start)) {
          _end = _start;
          _start = normalized;
        } else {
          _end = normalized;
        }
        _pickingEnd = false;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final cells = _buildCalendarDays(_visibleMonth);

    return Dialog(
      backgroundColor: AppColors.surface,
      surfaceTintColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: 440,
          maxHeight: MediaQuery.of(context).size.height * 0.85,
        ),
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 18),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  const Expanded(
                    child: Text(
                      'Select Date Range',
                      style: TextStyle(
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
              const SizedBox(height: 8),
              SingleChildScrollView(
                scrollDirection: Axis.horizontal,
                child: Row(
                  children: [
                    _PresetChip(
                      label: 'Today',
                      onTap: () {
                        setState(() {
                          _start = widget.today;
                          _end = widget.today;
                          _visibleMonth =
                              DateTime(widget.today.year, widget.today.month);
                          _pickingEnd = false;
                        });
                      },
                    ),
                    const SizedBox(width: 8),
                    _PresetChip(
                      label: 'Last 7 Days',
                      onTap: () {
                        setState(() {
                          _end = widget.today;
                          _start = widget.today.subtract(const Duration(days: 6));
                          _visibleMonth =
                              DateTime(widget.today.year, widget.today.month);
                          _pickingEnd = false;
                        });
                      },
                    ),
                    const SizedBox(width: 8),
                    _PresetChip(
                      label: 'This Month',
                      onTap: () {
                        setState(() {
                          _start = DateTime(widget.today.year, widget.today.month, 1);
                          _end = widget.today;
                          _visibleMonth =
                              DateTime(widget.today.year, widget.today.month);
                          _pickingEnd = false;
                        });
                      },
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: _SelectedEndpointBox(
                      label: 'From Date',
                      value: DateRangeBar.formatShort(_start),
                      isActive: !_pickingEnd,
                    ),
                  ),
                  const Padding(
                    padding: EdgeInsets.symmetric(horizontal: 8),
                    child: Icon(
                      Icons.arrow_forward_rounded,
                      size: 18,
                      color: AppColors.textMuted,
                    ),
                  ),
                  Expanded(
                    child: _SelectedEndpointBox(
                      label: 'To Date',
                      value: DateRangeBar.formatShort(_end),
                      isActive: _pickingEnd,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  IconButton(
                    tooltip: 'Previous month',
                    onPressed: () {
                      setState(() {
                        _visibleMonth = DateTime(
                          _visibleMonth.year,
                          _visibleMonth.month - 1,
                        );
                      });
                    },
                    icon: const Icon(Icons.chevron_left_rounded),
                  ),
                  Expanded(
                    child: Center(
                      child: Text(
                        '${_monthNames[_visibleMonth.month - 1]} ${_visibleMonth.year}',
                        style: const TextStyle(
                          fontSize: 15.5,
                          fontWeight: FontWeight.w700,
                          color: AppColors.textPrimary,
                        ),
                      ),
                    ),
                  ),
                  IconButton(
                    tooltip: 'Next month',
                    onPressed: () {
                      setState(() {
                        _visibleMonth = DateTime(
                          _visibleMonth.year,
                          _visibleMonth.month + 1,
                        );
                      });
                    },
                    icon: const Icon(Icons.chevron_right_rounded),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Row(
                children: _weekdays
                    .map(
                      (day) => Expanded(
                        child: Center(
                          child: Text(
                            day,
                            style: const TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w600,
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ),
                      ),
                    )
                    .toList(),
              ),
              const SizedBox(height: 6),
              for (int row = 0; row < cells.length ~/ 7; row++)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 2),
                  child: Row(
                    children: [
                      for (int col = 0; col < 7; col++)
                        _RangeDayCell(
                          date: cells[row * 7 + col],
                          isCurrentMonth:
                              cells[row * 7 + col].month == _visibleMonth.month,
                          isStart: _isSameDay(cells[row * 7 + col], _start),
                          isEnd: _isSameDay(cells[row * 7 + col], _end),
                          isInRange: _isBetween(
                            cells[row * 7 + col],
                            _start,
                            _end,
                          ),
                          onTap: () => _onTapDay(cells[row * 7 + col]),
                        ),
                    ],
                  ),
                ),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                height: 46,
                child: ElevatedButton(
                  onPressed: () {
                    context.read<DashboardProvider>().setDateRange(_start, _end);
                    Navigator.of(context).pop();
                    _FilteredLeadsSheet.show(context);
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.accentGreen,
                    foregroundColor: Colors.white,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  child: const Text(
                    'Apply Date Filter',
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  static bool _isSameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  static bool _isBetween(DateTime d, DateTime start, DateTime end) {
    final n = _norm(d);
    return n.isAfter(_norm(start)) && n.isBefore(_norm(end));
  }

  static List<DateTime> _buildCalendarDays(DateTime month) {
    final firstOfMonth = DateTime(month.year, month.month, 1);
    final leadingDays = firstOfMonth.weekday % 7;
    final start = firstOfMonth.subtract(Duration(days: leadingDays));
    final daysInMonth = DateTime(month.year, month.month + 1, 0).day;
    final totalCells = ((leadingDays + daysInMonth) / 7).ceil() * 7;

    return List.generate(
      totalCells,
      (index) => DateTime(start.year, start.month, start.day + index),
    );
  }
}

class _PresetChip extends StatelessWidget {
  const _PresetChip({required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return ActionChip(
      label: Text(
        label,
        style: const TextStyle(
          fontSize: 12,
          fontWeight: FontWeight.w600,
          color: AppColors.primary,
        ),
      ),
      backgroundColor: AppColors.primarySoft,
      side: BorderSide.none,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      onPressed: onTap,
    );
  }
}

class _SelectedEndpointBox extends StatelessWidget {
  const _SelectedEndpointBox({
    required this.label,
    required this.value,
    required this.isActive,
  });

  final String label;
  final String value;
  final bool isActive;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: AppColors.background,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: isActive ? AppColors.accentGreen : AppColors.border,
          width: isActive ? 1.5 : 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(
              fontSize: 10.5,
              fontWeight: FontWeight.w600,
              color: AppColors.textMuted,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            value,
            style: const TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w700,
              color: AppColors.textPrimary,
            ),
          ),
        ],
      ),
    );
  }
}

class _RangeDayCell extends StatelessWidget {
  const _RangeDayCell({
    required this.date,
    required this.isCurrentMonth,
    required this.isStart,
    required this.isEnd,
    required this.isInRange,
    required this.onTap,
  });

  final DateTime date;
  final bool isCurrentMonth;
  final bool isStart;
  final bool isEnd;
  final bool isInRange;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isEndpoint = isStart || isEnd;
    return Expanded(
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: onTap,
        child: Container(
          height: 38,
          margin: const EdgeInsets.symmetric(horizontal: 1),
          decoration: BoxDecoration(
            color: isEndpoint
                ? AppColors.accentGreen
                : isInRange
                    ? AppColors.accentGreen.withValues(alpha: 0.16)
                    : Colors.transparent,
            borderRadius: BorderRadius.circular(10),
          ),
          alignment: Alignment.center,
          child: Text(
            '${date.day}',
            style: TextStyle(
              fontSize: 12.5,
              fontWeight: isEndpoint ? FontWeight.w700 : FontWeight.w500,
              color: isEndpoint
                  ? Colors.white
                  : isCurrentMonth
                      ? AppColors.textPrimary
                      : AppColors.textMuted,
            ),
          ),
        ),
      ),
    );
  }
}

class _FilteredLeadsSheet extends StatelessWidget {
  const _FilteredLeadsSheet();

  static Future<void> show(BuildContext context) {
    return showDialog<void>(
      context: context,
      builder: (_) => const _FilteredLeadsSheet(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<DashboardProvider>();
    final leads = provider.leadsInSelectedRange;
    final range = provider.selectedRange;

    return Dialog(
      backgroundColor: AppColors.surface,
      surfaceTintColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: 440,
          maxHeight: MediaQuery.of(context).size.height * 0.75,
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Leads in Selected Dates',
                          style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${DateRangeBar.formatShort(range.start)} - ${DateRangeBar.formatShort(range.end)} • ${leads.length} Found',
                          style: const TextStyle(
                            fontSize: 12,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'Close',
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(Icons.close_rounded),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              const Divider(),
              if (leads.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 36),
                  child: Text(
                    'No leads found in this date range.',
                    style: TextStyle(
                      fontSize: 13.5,
                      color: AppColors.textSecondary,
                    ),
                  ),
                )
              else
                Flexible(
                  child: ListView.separated(
                    shrinkWrap: true,
                    itemCount: leads.length,
                    separatorBuilder: (_, _) => const Divider(),
                    itemBuilder: (context, index) => _LeadSheetTile(
                      lead: leads[index],
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _LeadSheetTile extends StatelessWidget {
  const _LeadSheetTile({required this.lead});

  final LeadModel lead;

  @override
  Widget build(BuildContext context) {
    return ListTile(
      contentPadding: EdgeInsets.zero,
      leading: CircleAvatar(
        backgroundColor: AppColors.primarySoft,
        child: Text(
          lead.name.isNotEmpty ? lead.name[0].toUpperCase() : 'L',
          style: const TextStyle(
            fontWeight: FontWeight.w700,
            color: AppColors.primary,
          ),
        ),
      ),
      title: Text(
        (lead.companyName != null && lead.companyName!.isNotEmpty)
            ? lead.companyName!
            : lead.name,
        style: const TextStyle(
          fontSize: 14,
          fontWeight: FontWeight.w700,
          color: AppColors.textPrimary,
        ),
      ),
      subtitle: Text(
        '${lead.name} • ${DateRangeBar.formatShort(lead.createdAt)}',
        style: const TextStyle(
          fontSize: 12,
          color: AppColors.textSecondary,
        ),
      ),
      trailing: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
        decoration: BoxDecoration(
          color: AppColors.infoBg,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Text(
          lead.status,
          style: const TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w700,
            color: AppColors.infoText,
          ),
        ),
      ),
    );
  }
}
