import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_routes.dart';
import '../../../core/widgets/app_dot_loader.dart';
import '../../../models/dashboard_summary.dart';
import '../../../providers/dashboard_provider.dart';
import '../../../providers/navigation_provider.dart';
import '../../../providers/profile_provider.dart';
import 'widgets/date_range_bar.dart';
import 'widgets/followup_calendar_card.dart';
import 'widgets/kpi_stat_card.dart';
import 'widgets/weekly_leads_chart_card.dart';

/// Home Dashboard screen showing:
/// 1. Top Date Range selector & Dashboard Overview
/// 2. Lead Follow-Ups Calendar
/// 3. Weekly Leads Review
class DashboardScreen extends StatelessWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final dashboard = context.watch<DashboardProvider>();
    final summary = dashboard.summary;
    final profile = context.watch<ProfileProvider>().profile;
    final nav = context.read<NavigationProvider>();

    return RefreshIndicator(
      color: AppColors.accentGreen,
      onRefresh: dashboard.loadDashboard,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
        children: [
          const DateRangeBar(),
          const SizedBox(height: 12),
          Row(
            children: [
              Container(
                width: 3.5,
                height: 15,
                decoration: BoxDecoration(
                  color: AppColors.accentGreen,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const SizedBox(width: 7),
              const Expanded(
                child: Text(
                  'Dashboard Overview',
                  style: TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
              if (dashboard.isLoading)
                const AppDotLoader(dotSize: 5, spacing: 3),
            ],
          ),
          const SizedBox(height: 8),
          if (dashboard.errorMessage != null &&
              dashboard.errorMessage!.isNotEmpty)
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: AppColors.danger.withValues(alpha: 0.4),
                ),
              ),
              child: Column(
                children: [
                  Text(
                    dashboard.errorMessage!,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: AppColors.danger,
                    ),
                  ),
                  const SizedBox(height: 10),
                  OutlinedButton.icon(
                    onPressed: dashboard.loadDashboard,
                    icon: const Icon(Icons.refresh_rounded, size: 17),
                    label: const Text('Retry'),
                  ),
                ],
              ),
            )
          else if (!dashboard.hasApiData && !dashboard.isLoading)
            Container(
              padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 16),
              decoration: BoxDecoration(
                color: AppColors.surface,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: AppColors.border),
              ),
              child: const Column(
                children: [
                  Icon(
                    Icons.cloud_off_rounded,
                    size: 28,
                    color: AppColors.textMuted,
                  ),
                  SizedBox(height: 8),
                  Text(
                    'No dashboard data available. Sign in to load live stats.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 13,
                      color: AppColors.textSecondary,
                    ),
                  ),
                ],
              ),
            )
          else ...[
            LayoutBuilder(
              builder: (context, constraints) {
                final crossAxisCount = constraints.maxWidth >= 600 ? 4 : 2;
                const spacing = 8.0;
                final itemWidth =
                    (constraints.maxWidth - (spacing * (crossAxisCount - 1))) /
                        crossAxisCount;

                final calendar = summary.followupsCalendar;
                final followUpFooter = calendar != null
                    ? '${calendar.missedCount} Missed • ${calendar.upcomingCount} Upcoming'
                    : 'Scheduled Today';

                final cards = [
                  KpiStatCard(
                    title: 'Total Users',
                    value: '${summary.totalUsers} Users',
                    percentText: summary.usersGrowthPercent > 0
                        ? '${summary.usersGrowthPercent.toStringAsFixed(1)}%'
                        : null,
                    footerText: '${summary.activeUsers} Active Users',
                    accentColor: AppColors.infoText,
                    badgeBackgroundColor: AppColors.infoBg,
                    icon: Icons.group_outlined,
                    onTap: profile.canManageEmployees
                        ? () => nav.selectSection(AppSection.employee)
                        : null,
                  ),
                  KpiStatCard(
                    title: 'Total Leads',
                    value: '${summary.totalLeads}',
                    percentText: summary.leadsGrowthPercent > 0
                        ? '${summary.leadsGrowthPercent.toStringAsFixed(1)}%'
                        : null,
                    footerText: '${summary.weeklyLeadsCount} This Week',
                    accentColor: AppColors.infoText,
                    badgeBackgroundColor: AppColors.infoBg,
                    icon: Icons.leaderboard_outlined,
                    onTap: () => nav.selectSection(AppSection.leads),
                  ),
                  KpiStatCard(
                    title: 'Today Leads Added',
                    value: '${summary.todayLeadsAdded}',
                    percentText: summary.todayLeadsGrowthPercent > 0
                        ? '${summary.todayLeadsGrowthPercent.toStringAsFixed(1)}%'
                        : null,
                    footerText: '${summary.monthlyLeadsCount} This Month',
                    accentColor: AppColors.successText,
                    badgeBackgroundColor: AppColors.successBg,
                    icon: Icons.person_add_alt_1_outlined,
                    onTap: () => nav.selectSection(AppSection.leads),
                  ),
                  KpiStatCard(
                    title: 'Today Follow Ups',
                    value: '${summary.todayFollowUps}',
                    percentText: summary.followUpsGrowthPercent > 0
                        ? '${summary.followUpsGrowthPercent.toStringAsFixed(1)}%'
                        : null,
                    footerText: followUpFooter,
                    accentColor: AppColors.warningText,
                    badgeBackgroundColor: AppColors.warningBg,
                    icon: Icons.event_available_outlined,
                    onTap: () =>
                        nav.selectSection(AppSection.myFollowupHistory),
                  ),
                ];

                return Wrap(
                  spacing: spacing,
                  runSpacing: spacing,
                  children: cards
                      .map((card) => SizedBox(width: itemWidth, child: card))
                      .toList(),
                );
              },
            ),
            if (summary.followupsCalendar != null) ...[
              const SizedBox(height: 12),
              _FollowupsSummaryStrip(summary: summary),
            ],
            const SizedBox(height: 16),
            const FollowUpCalendarCard(),
            const SizedBox(height: 22),
            const WeeklyLeadsChartCard(),
          ],
        ],
      ),
    );
  }
}

class _FollowupsSummaryStrip extends StatelessWidget {
  const _FollowupsSummaryStrip({required this.summary});

  final DashboardSummary summary;

  @override
  Widget build(BuildContext context) {
    final calendar = summary.followupsCalendar!;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        children: [
          Row(
            children: [
              _SummaryPill(
                label: 'Today',
                count: calendar.todayCount,
                bg: AppColors.infoBg,
                fg: AppColors.infoText,
              ),
              const SizedBox(width: 8),
              _SummaryPill(
                label: 'Missed',
                count: calendar.missedCount,
                bg: AppColors.danger.withValues(alpha: 0.1),
                fg: AppColors.danger,
              ),
              const SizedBox(width: 8),
              _SummaryPill(
                label: 'Upcoming',
                count: calendar.upcomingCount,
                bg: AppColors.successBg,
                fg: AppColors.successText,
              ),
            ],
          ),
          const SizedBox(height: 8),
          SizedBox(
            width: double.infinity,
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              spacing: 12,
              runSpacing: 4,
              children: [
                Text(
                  'Delegated: ${summary.delegatedLeadsCount}',
                  style: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textSecondary,
                  ),
                ),
                Text(
                  'Transferred: ${summary.transferredLeadsCount}',
                  style: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textSecondary,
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

class _SummaryPill extends StatelessWidget {
  const _SummaryPill({
    required this.label,
    required this.count,
    required this.bg,
    required this.fg,
  });

  final String label;
  final int count;
  final Color bg;
  final Color fg;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 6),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Column(
          children: [
            Text(
              '$count',
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w800,
                color: fg,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
                color: fg,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
