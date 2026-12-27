/// Daily lead bucket item returned inside `leads_per_day` by `GET /dashboard/stats/`.
class DailyLeadCount {
  const DailyLeadCount({
    required this.day,
    required this.count,
  });

  final DateTime day;
  final int count;

  factory DailyLeadCount.fromJson(Map<String, dynamic> json) {
    final parsedDay = DateTime.tryParse((json['day'] ?? '').toString());
    final rawCount = json['count'];
    final count = rawCount is int
        ? rawCount
        : (int.tryParse(rawCount?.toString() ?? '') ?? 0);
    return DailyLeadCount(
      day: parsedDay ?? DateTime.now(),
      count: count,
    );
  }
}

/// Nested `lead` summary inside `followups_calendar` items.
class DashboardCalendarLead {
  const DashboardCalendarLead({
    required this.id,
    required this.name,
    required this.companyName,
    required this.phone,
  });

  final String id;
  final String name;
  final String companyName;
  final String phone;

  factory DashboardCalendarLead.fromJson(Map<String, dynamic> json) {
    return DashboardCalendarLead(
      id: (json['id'] ?? '').toString(),
      name: (json['name'] ?? '').toString(),
      companyName: (json['company_name'] ?? '').toString(),
      phone: (json['phone'] ?? '').toString(),
    );
  }
}

/// Nested `owner` summary inside `followups_calendar` items.
class DashboardCalendarOwner {
  const DashboardCalendarOwner({
    required this.id,
    required this.email,
    required this.firstName,
    required this.lastName,
    required this.isSelf,
    required this.isTeamMember,
  });

  final String id;
  final String email;
  final String firstName;
  final String lastName;
  final bool isSelf;
  final bool isTeamMember;

  String get displayName {
    final full =
        [firstName.trim(), lastName.trim()].where((e) => e.isNotEmpty).join(' ');
    return full.isNotEmpty ? full : email;
  }

  factory DashboardCalendarOwner.fromJson(Map<String, dynamic> json) {
    return DashboardCalendarOwner(
      id: (json['id'] ?? '').toString(),
      email: (json['email'] ?? '').toString(),
      firstName: (json['first_name'] ?? '').toString(),
      lastName: (json['last_name'] ?? '').toString(),
      isSelf: json['is_self'] == true,
      isTeamMember: json['is_team_member'] == true,
    );
  }
}

/// Calendar follow-up entry returned inside `followups_calendar.today/missed/upcoming`.
class DashboardCalendarFollowUp {
  const DashboardCalendarFollowUp({
    required this.id,
    required this.followupType,
    required this.subject,
    required this.remarks,
    required this.recordStatus,
    this.followupDate,
    this.nextFollowupDate,
    this.calendarDate,
    this.calendarSource,
    this.calendarAction,
    this.calendarStatus,
    this.isOverdue = false,
    this.lead,
    this.owner,
  });

  final String id;
  final String followupType;
  final String subject;
  final String remarks;
  final String recordStatus;
  final DateTime? followupDate;
  final DateTime? nextFollowupDate;
  final DateTime? calendarDate;
  final String? calendarSource;
  final String? calendarAction;
  final String? calendarStatus;
  final bool isOverdue;
  final DashboardCalendarLead? lead;
  final DashboardCalendarOwner? owner;

  factory DashboardCalendarFollowUp.fromJson(Map<String, dynamic> json) {
    final rawLead = json['lead'];
    final rawOwner = json['owner'];
    return DashboardCalendarFollowUp(
      id: (json['id'] ?? '').toString(),
      followupType: (json['followup_type'] ?? '').toString(),
      subject: (json['subject'] ?? '').toString(),
      remarks: (json['remarks'] ?? '').toString(),
      recordStatus: (json['record_status'] ?? '').toString(),
      followupDate: DateTime.tryParse((json['followup_date'] ?? '').toString()),
      nextFollowupDate:
          DateTime.tryParse((json['next_followup_date'] ?? '').toString()),
      calendarDate: DateTime.tryParse((json['calendar_date'] ?? '').toString()),
      calendarSource: json['calendar_source']?.toString(),
      calendarAction: json['calendar_action']?.toString(),
      calendarStatus: json['calendar_status']?.toString(),
      isOverdue: json['is_overdue'] == true,
      lead: rawLead is Map
          ? DashboardCalendarLead.fromJson(Map<String, dynamic>.from(rawLead))
          : null,
      owner: rawOwner is Map
          ? DashboardCalendarOwner.fromJson(Map<String, dynamic>.from(rawOwner))
          : null,
    );
  }
}

/// `followups_calendar` object returned by `GET /dashboard/stats/`.
class DashboardFollowupsCalendar {
  const DashboardFollowupsCalendar({
    this.today = const [],
    this.missed = const [],
    this.upcoming = const [],
    this.todayCount = 0,
    this.missedCount = 0,
    this.upcomingCount = 0,
  });

  final List<DashboardCalendarFollowUp> today;
  final List<DashboardCalendarFollowUp> missed;
  final List<DashboardCalendarFollowUp> upcoming;
  final int todayCount;
  final int missedCount;
  final int upcomingCount;

  List<DashboardCalendarFollowUp> get allItems => [
        ...today,
        ...missed,
        ...upcoming,
      ];

  factory DashboardFollowupsCalendar.fromJson(Map<String, dynamic> json) {
    List<DashboardCalendarFollowUp> parseList(dynamic raw) {
      if (raw is! List) return const [];
      return raw
          .whereType<Map>()
          .map(
            (e) => DashboardCalendarFollowUp.fromJson(
              Map<String, dynamic>.from(e),
            ),
          )
          .toList();
    }

    int parseInt(dynamic raw, int fallback) {
      if (raw is int) return raw;
      return int.tryParse(raw?.toString() ?? '') ?? fallback;
    }

    final today = parseList(json['today']);
    final missed = parseList(json['missed']);
    final upcoming = parseList(json['upcoming']);
    final summary = json['summary'] is Map
        ? Map<String, dynamic>.from(json['summary'] as Map)
        : const <String, dynamic>{};

    return DashboardFollowupsCalendar(
      today: List<DashboardCalendarFollowUp>.unmodifiable(today),
      missed: List<DashboardCalendarFollowUp>.unmodifiable(missed),
      upcoming: List<DashboardCalendarFollowUp>.unmodifiable(upcoming),
      todayCount: parseInt(summary['today_count'], today.length),
      missedCount: parseInt(summary['missed_count'], missed.length),
      upcomingCount: parseInt(summary['upcoming_count'], upcoming.length),
    );
  }
}

/// Summary metrics displayed on the Sales Dashboard.
/// Supports `GET /dashboard/stats/` API response payloads.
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
    this.scope,
    this.delegatedLeadsCount = 0,
    this.transferredLeadsCount = 0,
    this.leadsPerDay = const [],
    this.followupsCalendar,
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

  final String? scope;
  final int delegatedLeadsCount;
  final int transferredLeadsCount;
  final List<DailyLeadCount> leadsPerDay;
  final DashboardFollowupsCalendar? followupsCalendar;

  factory DashboardSummary.fromStatsJson(Map<String, dynamic> json) {
    int parseInt(dynamic raw) {
      if (raw is int) return raw;
      return int.tryParse(raw?.toString() ?? '') ?? 0;
    }

    final totalUsers = parseInt(json['total_users']);
    final activeUsers = parseInt(json['active_users']);
    final totalLeads = parseInt(json['total_leads']);
    final monthlyLeads = parseInt(json['monthly_leads']);
    final weeklyLeads = parseInt(json['weekly_leads']);
    final dailyLeads = parseInt(json['daily_leads']);
    final todayFollowUps = parseInt(json['today_followups']);
    final delegatedCount = parseInt(json['delegated_leads_count']);
    final transferredCount = parseInt(json['transferred_leads_count']);
    final rawScope = json['scope']?.toString().trim();

    final rawPerDay = json['leads_per_day'];
    final leadsPerDay = rawPerDay is List
        ? rawPerDay
            .whereType<Map>()
            .map((e) => DailyLeadCount.fromJson(Map<String, dynamic>.from(e)))
            .toList()
        : const <DailyLeadCount>[];

    final weeklyDayCounts = List<int>.filled(7, 0);
    for (final entry in leadsPerDay) {
      final idx = entry.day.weekday - 1;
      if (idx >= 0 && idx < 7) {
        weeklyDayCounts[idx] += entry.count;
      }
    }

    final rawCalendar = json['followups_calendar'];
    final followupsCalendar = rawCalendar is Map
        ? DashboardFollowupsCalendar.fromJson(
            Map<String, dynamic>.from(rawCalendar),
          )
        : null;

    final followUpCounts = <DateTime, int>{};
    if (followupsCalendar != null) {
      for (final item in followupsCalendar.allItems) {
        final dt = item.calendarDate ?? item.nextFollowupDate ?? item.followupDate;
        if (dt != null) {
          final key = DateTime(dt.year, dt.month, dt.day);
          followUpCounts[key] = (followUpCounts[key] ?? 0) + 1;
        }
      }
    }

    return DashboardSummary(
      totalUsers: totalUsers,
      activeUsers: activeUsers,
      usersGrowthPercent: 0.0,
      totalLeads: totalLeads,
      weeklyLeadsCount: weeklyLeads,
      leadsGrowthPercent: 0.0,
      todayLeadsAdded: dailyLeads,
      monthlyLeadsCount: monthlyLeads,
      todayLeadsGrowthPercent: 0.0,
      todayFollowUps: todayFollowUps,
      followUpsGrowthPercent: 0.0,
      thisWeekTotal: weeklyLeads,
      weeklyDayCounts: weeklyDayCounts,
      followUpCountsByDate: followUpCounts,
      scope: (rawScope == null || rawScope.isEmpty) ? null : rawScope,
      delegatedLeadsCount: delegatedCount,
      transferredLeadsCount: transferredCount,
      leadsPerDay: List<DailyLeadCount>.unmodifiable(leadsPerDay),
      followupsCalendar: followupsCalendar,
    );
  }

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
    String? scope,
    int? delegatedLeadsCount,
    int? transferredLeadsCount,
    List<DailyLeadCount>? leadsPerDay,
    DashboardFollowupsCalendar? followupsCalendar,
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
      scope: scope ?? this.scope,
      delegatedLeadsCount: delegatedLeadsCount ?? this.delegatedLeadsCount,
      transferredLeadsCount:
          transferredLeadsCount ?? this.transferredLeadsCount,
      leadsPerDay: leadsPerDay ?? this.leadsPerDay,
      followupsCalendar: followupsCalendar ?? this.followupsCalendar,
    );
  }
}
