/// Summary metrics displayed on the Sales Dashboard.
class DashboardSummary {
  const DashboardSummary({
    required this.totalUsers,
    required this.activeUsers,
    required this.usersGrowthPercent,
    required this.totalLeads,
    required this.weeklyLeadsCount,
    required this.leadsGrowthPercent,
    required this.todayLeadsAdded,
    required this.monthlyLeadsCount,
    required this.todayLeadsGrowthPercent,
    required this.todayFollowUps,
    required this.followUpsGrowthPercent,
    required this.thisWeekTotal,
    required this.weeklyDayCounts,
    required this.followUpCountsByDate,
  });

  final int totalUsers;
  final int activeUsers;
  final double usersGrowthPercent;

  final int totalLeads;
  final int weeklyLeadsCount;
  final double leadsGrowthPercent;

  final int todayLeadsAdded;
  final int monthlyLeadsCount;
  final double todayLeadsGrowthPercent;

  final int todayFollowUps;
  final double followUpsGrowthPercent;

  final int thisWeekTotal;

  /// Counts ordered Mon..Sun (7 entries).
  final List<int> weeklyDayCounts;

  /// Keyed by normalized date (year, month, day).
  final Map<DateTime, int> followUpCountsByDate;

  DashboardSummary copyWith({
    int? totalUsers,
    int? activeUsers,
    double? usersGrowthPercent,
    int? totalLeads,
    int? weeklyLeadsCount,
    double? leadsGrowthPercent,
    int? todayLeadsAdded,
    int? monthlyLeadsCount,
    double? todayLeadsGrowthPercent,
    int? todayFollowUps,
    double? followUpsGrowthPercent,
    int? thisWeekTotal,
    List<int>? weeklyDayCounts,
    Map<DateTime, int>? followUpCountsByDate,
  }) {
    return DashboardSummary(
      totalUsers: totalUsers ?? this.totalUsers,
      activeUsers: activeUsers ?? this.activeUsers,
      usersGrowthPercent: usersGrowthPercent ?? this.usersGrowthPercent,
      totalLeads: totalLeads ?? this.totalLeads,
      weeklyLeadsCount: weeklyLeadsCount ?? this.weeklyLeadsCount,
      leadsGrowthPercent: leadsGrowthPercent ?? this.leadsGrowthPercent,
      todayLeadsAdded: todayLeadsAdded ?? this.todayLeadsAdded,
      monthlyLeadsCount: monthlyLeadsCount ?? this.monthlyLeadsCount,
      todayLeadsGrowthPercent:
          todayLeadsGrowthPercent ?? this.todayLeadsGrowthPercent,
      todayFollowUps: todayFollowUps ?? this.todayFollowUps,
      followUpsGrowthPercent:
          followUpsGrowthPercent ?? this.followUpsGrowthPercent,
      thisWeekTotal: thisWeekTotal ?? this.thisWeekTotal,
      weeklyDayCounts: weeklyDayCounts ?? this.weeklyDayCounts,
      followUpCountsByDate: followUpCountsByDate ?? this.followUpCountsByDate,
    );
  }
}
