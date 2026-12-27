import 'package:material_ui/material_ui.dart';

import '../models/dashboard_summary.dart';
import '../models/lead_model.dart';
import '../services/sales_repository.dart';

/// Manages Dashboard KPI cards, date-range filtering, follow-up calendar, and weekly review.
class DashboardProvider extends ChangeNotifier {
  DashboardProvider(this._repository, {DateTime? initialDate})
      : _today = _normalize(initialDate ?? DateTime.now()),
        _selectedDate = _normalize(initialDate ?? DateTime.now()),
        _focusedMonth = DateTime(
          (initialDate ?? DateTime.now()).year,
          (initialDate ?? DateTime.now()).month,
        ),
        _selectedRange = DateTimeRange(
          start: _normalize(initialDate ?? DateTime.now())
              .subtract(const Duration(days: 6)),
          end: _normalize(initialDate ?? DateTime.now()),
        );

  final SalesRepository _repository;
  final DateTime _today;

  DashboardSummary _summary = const DashboardSummary(
    totalUsers: 0,
    activeUsers: 0,
    usersGrowthPercent: 0.0,
    totalLeads: 0,
    weeklyLeadsCount: 0,
    leadsGrowthPercent: 0.0,
    todayLeadsAdded: 0,
    monthlyLeadsCount: 0,
    todayLeadsGrowthPercent: 0.0,
    todayFollowUps: 0,
    followUpsGrowthPercent: 0.0,
    thisWeekTotal: 0,
    weeklyDayCounts: [0, 0, 0, 0, 0, 0, 0],
    followUpCountsByDate: {},
  );

  List<LeadModel> _allLeads = const [];
  DateTimeRange _selectedRange;
  DateTime _focusedMonth;
  DateTime _selectedDate;
  bool _isLoading = false;
  bool _hasApiData = false;
  String? _errorMessage;

  DashboardSummary get summary => _summary;
  List<LeadModel> get allLeads => List.unmodifiable(_allLeads);
  DateTimeRange get selectedRange => _selectedRange;
  DateTime get today => _today;
  DateTime get focusedMonth => _focusedMonth;
  DateTime get selectedDate => _selectedDate;
  bool get isLoading => _isLoading;
  bool get hasApiData => _hasApiData;
  String? get errorMessage => _errorMessage;

  /// Leads whose [createdAt] falls inside [selectedRange] (inclusive of start/end dates).
  List<LeadModel> get leadsInSelectedRange {
    final start = _normalize(_selectedRange.start);
    final end = _normalize(_selectedRange.end);
    return _allLeads.where((lead) {
      final created = _normalize(lead.createdAt);
      return !created.isBefore(start) && !created.isAfter(end);
    }).toList();
  }

  static DateTime _normalize(DateTime date) =>
      DateTime(date.year, date.month, date.day);

  Future<void> loadDashboard() async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();
    if (!_repository.hasTokens) {
      _hasApiData = false;
      _summary = const DashboardSummary(
        totalUsers: 0,
        activeUsers: 0,
        usersGrowthPercent: 0.0,
        totalLeads: 0,
        weeklyLeadsCount: 0,
        leadsGrowthPercent: 0.0,
        todayLeadsAdded: 0,
        monthlyLeadsCount: 0,
        todayLeadsGrowthPercent: 0.0,
        todayFollowUps: 0,
        followUpsGrowthPercent: 0.0,
        thisWeekTotal: 0,
        weeklyDayCounts: [0, 0, 0, 0, 0, 0, 0],
        followUpCountsByDate: {},
      );
      _allLeads = const [];
      _isLoading = false;
      notifyListeners();
      return;
    }
    try {
      final results = await Future.wait([
        _repository.fetchDashboardSummary(),
        _repository.fetchLeads(),
      ]);
      _summary = results[0] as DashboardSummary;
      _allLeads = results[1] as List<LeadModel>;
      _hasApiData = true;
    } catch (e) {
      _hasApiData = false;
      _errorMessage = e.toString();
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  void setDateRange(DateTime start, DateTime end) {
    final normalizedStart = _normalize(start);
    final normalizedEnd = _normalize(end);
    final ordered = normalizedStart.isAfter(normalizedEnd)
        ? DateTimeRange(start: normalizedEnd, end: normalizedStart)
        : DateTimeRange(start: normalizedStart, end: normalizedEnd);

    _selectedRange = ordered;
    _focusedMonth = DateTime(ordered.end.year, ordered.end.month);
    _selectedDate = ordered.end;
    notifyListeners();
  }

  void previousMonth() {
    _focusedMonth = DateTime(_focusedMonth.year, _focusedMonth.month - 1);
    notifyListeners();
  }

  void nextMonth() {
    _focusedMonth = DateTime(_focusedMonth.year, _focusedMonth.month + 1);
    notifyListeners();
  }

  void goToToday() {
    _focusedMonth = DateTime(_today.year, _today.month);
    _selectedDate = _today;
    notifyListeners();
  }

  void selectDate(DateTime date) {
    _selectedDate = _normalize(date);
    if (date.year != _focusedMonth.year || date.month != _focusedMonth.month) {
      _focusedMonth = DateTime(date.year, date.month);
    }
    notifyListeners();
  }

  int followUpCountFor(DateTime date) {
    return _summary.followUpCountsByDate[_normalize(date)] ?? 0;
  }

  /// Returns all leads whose [nextFollowUpAt] is scheduled on [date].
  List<LeadModel> leadsScheduledOn(DateTime date) {
    final target = _normalize(date);
    return _allLeads.where((lead) {
      final dt = lead.nextFollowUpAt;
      if (dt == null) return false;
      return _normalize(dt) == target;
    }).toList();
  }

  /// Returns API calendar follow-ups scheduled on [date] from
  /// `GET /dashboard/stats/` (`followups_calendar`).
  List<DashboardCalendarFollowUp> calendarFollowUpsOn(DateTime date) {
    final calendar = _summary.followupsCalendar;
    if (calendar == null) return const [];
    final target = _normalize(date);
    return calendar.allItems.where((item) {
      final dt = item.calendarDate ?? item.nextFollowupDate ?? item.followupDate;
      if (dt == null) return false;
      return _normalize(dt) == target;
    }).toList();
  }
}
