import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_routes.dart';
import '../../../core/widgets/app_dot_loader.dart';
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
          LayoutBuilder(
            builder: (context, constraints) {
              final crossAxisCount = constraints.maxWidth >= 600 ? 4 : 2;
              const spacing = 8.0;
              final itemWidth =
                  (constraints.maxWidth - (spacing * (crossAxisCount - 1))) /
                      crossAxisCount;

              final cards = [
                KpiStatCard(
                  title: 'Total Users',
                  value: '${summary.totalUsers} Users',
                  percentText:
                      '${summary.usersGrowthPercent.toStringAsFixed(1)}%',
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
                  percentText:
                      '${summary.leadsGrowthPercent.toStringAsFixed(1)}%',
                  footerText: '${summary.weeklyLeadsCount} This Week',
                  accentColor: AppColors.infoText,
                  badgeBackgroundColor: AppColors.infoBg,
                  icon: Icons.leaderboard_outlined,
                  onTap: () => nav.selectSection(AppSection.leads),
                ),
                KpiStatCard(
                  title: 'Today Leads Added',
                  value: '${summary.todayLeadsAdded}',
                  percentText:
                      '${summary.todayLeadsGrowthPercent.toStringAsFixed(1)}%',
                  footerText: '${summary.monthlyLeadsCount} This Month',
                  accentColor: AppColors.successText,
                  badgeBackgroundColor: AppColors.successBg,
                  icon: Icons.person_add_alt_1_outlined,
                  onTap: () => nav.selectSection(AppSection.leads),
                ),
                KpiStatCard(
                  title: 'Today Follow Ups',
                  value: '${summary.todayFollowUps}',
                  percentText:
                      '${summary.followUpsGrowthPercent.toStringAsFixed(1)}%',
                  footerText: 'From Total Leads',
                  accentColor: AppColors.warningText,
                  badgeBackgroundColor: AppColors.warningBg,
                  icon: Icons.event_available_outlined,
                  onTap: () => nav.selectSection(AppSection.myFollowupHistory),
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
          const SizedBox(height: 16),
          const FollowUpCalendarCard(),
          const SizedBox(height: 22),
          const WeeklyLeadsChartCard(),
        ],
      ),
    );
  }
}
