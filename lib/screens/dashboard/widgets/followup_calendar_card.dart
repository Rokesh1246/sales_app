import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../core/constants/app_colors.dart';
import '../../../models/dashboard_summary.dart';
import '../../../models/lead_model.dart';
import '../../../providers/dashboard_provider.dart';
import 'date_range_bar.dart';

/// User-friendly monthly calendar card for Lead Follow-Ups.
class FollowUpCalendarCard extends StatelessWidget {
  const FollowUpCalendarCard({super.key});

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

  static const _weekdayLabels = [
    'Sun',
    'Mon',
    'Tue',
    'Wed',
    'Thu',
    'Fri',
    'Sat',
  ];

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<DashboardProvider>();
    final focused = provider.focusedMonth;
    final today = provider.today;
    final selected = provider.selectedDate;
    final cells = _buildCalendarDays(focused);
    final selectedCount = provider.followUpCountFor(selected);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              width: 4,
              height: 18,
              decoration: BoxDecoration(
                color: AppColors.accentGreen,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            const SizedBox(width: 8),
            const Expanded(
              child: Text(
                'Lead Follow-Ups Calendar',
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Container(
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(20),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.05),
                blurRadius: 18,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          padding: const EdgeInsets.all(14),
          child: Column(
            children: [
              Row(
                children: [
                  Container(
                    decoration: BoxDecoration(
                      color: AppColors.primary,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _NavIconButton(
                          icon: Icons.chevron_left_rounded,
                          tooltip: 'Previous month',
                          onTap: provider.previousMonth,
                        ),
                        Container(
                          width: 1,
                          height: 18,
                          color: Colors.white.withValues(alpha: 0.25),
                        ),
                        _NavIconButton(
                          icon: Icons.chevron_right_rounded,
                          tooltip: 'Next month',
                          onTap: provider.nextMonth,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  SizedBox(
                    height: 34,
                    child: ElevatedButton(
                      onPressed: provider.goToToday,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppColors.primarySoft,
                        foregroundColor: AppColors.primary,
                        elevation: 0,
                        padding: const EdgeInsets.symmetric(horizontal: 12),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      child: const Text(
                        'today',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Align(
                      alignment: Alignment.centerRight,
                      child: FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          '${_monthNames[focused.month - 1]} ${focused.year}',
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w700,
                            color: AppColors.textPrimary,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              Row(
                children: _weekdayLabels
                    .map(
                      (label) => Expanded(
                        child: Center(
                          child: Text(
                            label,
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
              const SizedBox(height: 8),
              for (int row = 0; row < cells.length ~/ 7; row++)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 2),
                  child: Row(
                    children: [
                      for (int col = 0; col < 7; col++)
                        Builder(
                          builder: (context) {
                            final cellDate = cells[row * 7 + col];
                            final cellLeads =
                                provider.leadsScheduledOn(cellDate);
                            final cellApiFollowUps =
                                provider.calendarFollowUpsOn(cellDate);
                            final hasOverdueOnDay =
                                cellApiFollowUps.any((f) => f.isOverdue) ||
                                    cellLeads.any((lead) {
                                      final s =
                                          lead.status.trim().toLowerCase();
                                      if (s == 'won' ||
                                          s == 'lost' ||
                                          s == 'completed') {
                                        return false;
                                      }
                                      return cellDate.isBefore(today);
                                    });
                            return _CalendarDayCell(
                              date: cellDate,
                              isCurrentMonth:
                                  cellDate.month == focused.month &&
                                      cellDate.year == focused.year,
                              isToday: _isSameDay(cellDate, today),
                              isSelected: _isSameDay(cellDate, selected),
                              followUpCount:
                                  provider.followUpCountFor(cellDate),
                              hasOverdue: hasOverdueOnDay,
                              onTap: () => provider.selectDate(cellDate),
                              onLongPress: () {
                                provider.selectDate(cellDate);
                                _DayTasksDialog.show(
                                  context,
                                  date: cellDate,
                                  leads: cellLeads,
                                  apiFollowUps: cellApiFollowUps,
                                );
                              },
                            );
                          },
                        ),
                    ],
                  ),
                ),
              const SizedBox(height: 12),
              InkWell(
                borderRadius: BorderRadius.circular(10),
                onTap: () => _DayTasksDialog.show(
                  context,
                  date: selected,
                  leads: provider.leadsScheduledOn(selected),
                  apiFollowUps: provider.calendarFollowUpsOn(selected),
                ),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 10,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.background,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.event_note_rounded,
                        size: 16,
                        color: AppColors.primary,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${_monthNames[selected.month - 1]} ${selected.day}, ${selected.year} • $selectedCount follow-up${selectedCount == 1 ? '' : 's'} scheduled',
                              style: const TextStyle(
                                fontSize: 12.5,
                                color: AppColors.textSecondary,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 2),
                            const Text(
                              'Long press any dotted date to view tasks & pending items',
                              style: TextStyle(
                                fontSize: 11,
                                color: AppColors.textMuted,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const Icon(
                        Icons.chevron_right_rounded,
                        size: 18,
                        color: AppColors.textMuted,
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  static bool _isSameDay(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;

  /// Generates 35 or 42 dates aligned Sunday-Saturday for the given month.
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

class _NavIconButton extends StatelessWidget {
  const _NavIconButton({
    required this.icon,
    required this.tooltip,
    required this.onTap,
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Tooltip(
        message: tooltip,
        child: SizedBox(
          width: 34,
          height: 34,
          child: Icon(icon, size: 20, color: Colors.white),
        ),
      ),
    );
  }
}

class _CalendarDayCell extends StatelessWidget {
  const _CalendarDayCell({
    required this.date,
    required this.isCurrentMonth,
    required this.isToday,
    required this.isSelected,
    required this.followUpCount,
    required this.hasOverdue,
    required this.onTap,
    required this.onLongPress,
  });

  final DateTime date;
  final bool isCurrentMonth;
  final bool isToday;
  final bool isSelected;
  final int followUpCount;
  final bool hasOverdue;
  final VoidCallback onTap;
  final VoidCallback onLongPress;

  @override
  Widget build(BuildContext context) {
    final Color backgroundColor;
    final Color textColor;

    if (isSelected) {
      backgroundColor = AppColors.primary;
      textColor = Colors.white;
    } else if (isToday) {
      backgroundColor = AppColors.calendarTodayBg;
      textColor = AppColors.textPrimary;
    } else {
      backgroundColor = Colors.transparent;
      textColor =
          isCurrentMonth ? AppColors.textPrimary : AppColors.textMuted;
    }

    return Expanded(
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: onTap,
        onLongPress: onLongPress,
        child: Container(
          height: 38,
          margin: const EdgeInsets.symmetric(horizontal: 2),
          decoration: BoxDecoration(
            color: backgroundColor,
            borderRadius: BorderRadius.circular(10),
            border: isToday && !isSelected
                ? Border.all(
                    color: AppColors.warningText.withValues(alpha: 0.45),
                  )
                : null,
          ),
          child: Stack(
            alignment: Alignment.center,
            children: [
              Text(
                '${date.day}',
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight:
                      isToday || isSelected ? FontWeight.w700 : FontWeight.w500,
                  color: textColor,
                ),
              ),
              if (followUpCount > 0)
                Positioned(
                  bottom: 4,
                  child: Container(
                    width: 5,
                    height: 5,
                    decoration: BoxDecoration(
                      color: isSelected
                          ? Colors.white
                          : (hasOverdue ? AppColors.danger : AppColors.primary),
                      shape: BoxShape.circle,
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

class _DayTasksDialog extends StatelessWidget {
  const _DayTasksDialog({
    required this.date,
    required this.leads,
    required this.apiFollowUps,
  });

  final DateTime date;
  final List<LeadModel> leads;
  final List<DashboardCalendarFollowUp> apiFollowUps;

  static Future<void> show(
    BuildContext context, {
    required DateTime date,
    required List<LeadModel> leads,
    required List<DashboardCalendarFollowUp> apiFollowUps,
  }) {
    return showDialog<void>(
      context: context,
      builder: (_) => _DayTasksDialog(
        date: date,
        leads: leads,
        apiFollowUps: apiFollowUps,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final todayStart = DateTime(now.year, now.month, now.day);
    final isPastDate = DateTime(date.year, date.month, date.day).isBefore(
      todayStart,
    );

    final tasks = <_CalendarTaskItem>[];
    final seenLeadIds = <String>{};

    for (final fu in apiFollowUps) {
      if (fu.lead != null && fu.lead!.id.isNotEmpty) {
        seenLeadIds.add(fu.lead!.id);
      }
      final statusRaw = (fu.calendarStatus ?? fu.recordStatus).trim();
      final statusLower = statusRaw.toLowerCase();
      final completed = statusLower == 'completed' && !fu.isOverdue;
      final leadCompany = fu.lead?.companyName.trim() ?? '';
      final leadName = fu.lead?.name.trim() ?? '';
      final ownerName = fu.owner?.displayName ?? '';
      tasks.add(
        _CalendarTaskItem(
          title: leadCompany.isNotEmpty
              ? leadCompany
              : (leadName.isNotEmpty ? leadName : fu.subject),
          subtitle: [
            if (leadName.isNotEmpty) leadName,
            if (ownerName.isNotEmpty) 'Owner: $ownerName',
          ].join(' • '),
          notes: fu.remarks.trim().isNotEmpty ? fu.remarks.trim() : fu.subject,
          status: statusRaw.isNotEmpty ? statusRaw : fu.followupType,
          isCompleted: completed,
          isOverdue: fu.isOverdue,
        ),
      );
    }

    for (final lead in leads) {
      if (seenLeadIds.contains(lead.id)) continue;
      final s = lead.status.trim().toLowerCase();
      final completed = s == 'won' || s == 'lost' || s == 'completed';
      final overdue = !completed && isPastDate;
      tasks.add(
        _CalendarTaskItem(
          title: (lead.companyName != null && lead.companyName!.isNotEmpty)
              ? lead.companyName!
              : lead.name,
          subtitle: '${lead.name} • ${lead.assignedTo ?? 'Unassigned'}',
          notes: lead.followUpNotes ?? lead.notes,
          status: lead.status,
          isCompleted: completed,
          isOverdue: overdue,
        ),
      );
    }

    final pendingCount = tasks.where((t) => !t.isCompleted).length;

    return Dialog(
      backgroundColor: AppColors.surface,
      surfaceTintColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 24),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: 440,
          maxHeight: MediaQuery.of(context).size.height * 0.78,
        ),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Tasks on ${DateRangeBar.formatShort(date)}',
                          style: const TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w800,
                            color: AppColors.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '$pendingCount Pending • ${tasks.length} Total',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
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
              const SizedBox(height: 8),
              const Divider(),
              if (tasks.isEmpty)
                const Padding(
                  padding: EdgeInsets.symmetric(vertical: 32),
                  child: Center(
                    child: Text(
                      'No tasks or pending follow-ups for this date.',
                      style: TextStyle(
                        fontSize: 13,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ),
                )
              else
                Flexible(
                  child: ListView.separated(
                    shrinkWrap: true,
                    padding: const EdgeInsets.only(top: 6),
                    itemCount: tasks.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 8),
                    itemBuilder: (context, index) {
                      final t = tasks[index];
                      final badgeBg = t.isOverdue
                          ? AppColors.danger.withValues(alpha: 0.14)
                          : (t.isCompleted
                              ? AppColors.successBg
                              : AppColors.warningBg);
                      final badgeFg = t.isOverdue
                          ? AppColors.danger
                          : (t.isCompleted
                              ? AppColors.successText
                              : AppColors.warningText);
                      final badgeLabel = t.isOverdue
                          ? 'Overdue'
                          : (t.isCompleted ? 'Completed' : 'Pending (${t.status})');

                      return Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: t.isOverdue
                              ? AppColors.danger.withValues(alpha: 0.04)
                              : AppColors.background,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: t.isOverdue
                                ? AppColors.danger.withValues(alpha: 0.4)
                                : AppColors.border,
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    t.title,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 14,
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.textPrimary,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 3,
                                  ),
                                  decoration: BoxDecoration(
                                    color: badgeBg,
                                    borderRadius: BorderRadius.circular(20),
                                  ),
                                  child: Text(
                                    badgeLabel,
                                    style: TextStyle(
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w700,
                                      color: badgeFg,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Text(
                              t.subtitle,
                              style: const TextStyle(
                                fontSize: 12,
                                color: AppColors.textSecondary,
                              ),
                            ),
                            if (t.notes != null && t.notes!.isNotEmpty) ...[
                              const SizedBox(height: 4),
                              Text(
                                t.notes!,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 11.5,
                                  color: AppColors.textMuted,
                                ),
                              ),
                            ],
                          ],
                        ),
                      );
                    },
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CalendarTaskItem {
  const _CalendarTaskItem({
    required this.title,
    required this.subtitle,
    required this.status,
    required this.isCompleted,
    required this.isOverdue,
    this.notes,
  });

  final String title;
  final String subtitle;
  final String? notes;
  final String status;
  final bool isCompleted;
  final bool isOverdue;
}
