import 'package:material_ui/material_ui.dart';

import '../models/followup_model.dart';
import '../models/lead_form_field_model.dart';
import '../models/lead_model.dart';
import '../services/sales_repository.dart';

/// Manages Leads CRUD, search, multi-select delete, follow-ups, and Lead Settings.
class LeadProvider extends ChangeNotifier {
  LeadProvider(this._repository);

  final SalesRepository _repository;

  List<LeadModel> _leads = const [];
  List<FollowUpModel> _followUps = const [];
  List<LeadFormFieldModel> _formFields = const [];
  final Set<String> _selectedIds = <String>{};
  String _searchQuery = '';
  String _formFieldSearchQuery = '';
  DateTimeRange? _followUpDateRange;
  DateTime? _followUpSingleDate;
  String _followUpCompanyQuery = '';
  final List<String> _leadLevels = [
    'High',
    'Medium',
    'Low',
  ];
  final List<String> _leadStatuses = [
    'New',
    'Contacted',
    'Qualified',
    'Won',
    'Lost',
  ];
  final List<String> _leadSources = [
    'Website',
    'Referral',
    'Cold Call',
    'Walk-in',
    'Manual',
  ];
  bool _isLoading = false;
  bool _isSaving = false;

  List<LeadModel> get leads => List.unmodifiable(_leads);
  List<FollowUpModel> get followUps => List.unmodifiable(_followUps);
  List<LeadFormFieldModel> get formFields => List.unmodifiable(_formFields);
  List<LeadFormFieldModel> get activeFormFields =>
      _formFields.where((f) => f.showOnLeadForm).toList();
  String get formFieldSearchQuery => _formFieldSearchQuery;

  List<LeadFormFieldModel> get filteredFormFields {
    final query = _formFieldSearchQuery.trim().toLowerCase();
    if (query.isEmpty) return formFields;
    return _formFields.where((field) {
      return field.name.toLowerCase().contains(query) ||
          (field.groupName ?? '').toLowerCase().contains(query) ||
          field.answerType.label.toLowerCase().contains(query);
    }).toList();
  }
  List<FollowUpModel> get myFollowUps =>
      _followUps.where((item) => item.isMine).toList();
  List<FollowUpModel> get teamFollowUps =>
      _followUps.where((item) => !item.isMine).toList();

  DateTimeRange? get followUpDateRange => _followUpDateRange;
  DateTime? get followUpSingleDate => _followUpSingleDate;
  String get followUpCompanyQuery => _followUpCompanyQuery;

  bool get hasActiveFollowUpFilters =>
      _followUpDateRange != null ||
      _followUpSingleDate != null ||
      _followUpCompanyQuery.trim().isNotEmpty;

  List<FollowUpModel> get filteredMyFollowUps =>
      _applyFollowUpFilters(myFollowUps);

  List<FollowUpModel> get filteredTeamFollowUps =>
      _applyFollowUpFilters(teamFollowUps);

  List<FollowUpModel> get incompleteTeamFollowUps =>
      filteredTeamFollowUps.where((item) => !item.isCompleted).toList();

  Future<bool> sendFollowUpReminder(
    FollowUpModel followUp, {
    String? customMessage,
  }) async {
    _isSaving = true;
    notifyListeners();
    try {
      await _repository.sendFollowUpReminder(
        followUp,
        customMessage: customMessage,
      );
      _followUps = await _repository.fetchFollowUps();
      return true;
    } finally {
      _isSaving = false;
      notifyListeners();
    }
  }

  Future<int> sendBulkTeamReminders() async {
    final pending = incompleteTeamFollowUps;
    if (pending.isEmpty) return 0;
    _isSaving = true;
    notifyListeners();
    try {
      final sentCount = await _repository.sendBulkFollowUpReminders(pending);
      _followUps = await _repository.fetchFollowUps();
      return sentCount;
    } finally {
      _isSaving = false;
      notifyListeners();
    }
  }

  List<FollowUpModel> _applyFollowUpFilters(List<FollowUpModel> source) {
    final companyQuery = _followUpCompanyQuery.trim().toLowerCase();
    return source.where((item) {
      if (companyQuery.isNotEmpty) {
        final matchesCompany =
            item.companyName.toLowerCase().contains(companyQuery) ||
                item.leadName.toLowerCase().contains(companyQuery);
        if (!matchesCompany) return false;
      }

      if (_followUpDateRange != null) {
        final start = _normalizeDate(_followUpDateRange!.start);
        final end = _normalizeDate(_followUpDateRange!.end);
        final date = _normalizeDate(item.scheduledAt);
        if (date.isBefore(start) || date.isAfter(end)) return false;
      }

      if (_followUpSingleDate != null) {
        final target = _normalizeDate(_followUpSingleDate!);
        final next = item.nextFollowUpAt != null
            ? _normalizeDate(item.nextFollowUpAt!)
            : null;
        final scheduled = _normalizeDate(item.scheduledAt);
        if (next != target && scheduled != target) return false;
      }

      return true;
    }).toList();
  }

  static DateTime _normalizeDate(DateTime d) => DateTime(d.year, d.month, d.day);

  void setFollowUpDateRange(DateTimeRange? range) {
    _followUpDateRange = range;
    notifyListeners();
  }

  void setFollowUpSingleDate(DateTime? date) {
    _followUpSingleDate = date;
    notifyListeners();
  }

  void setFollowUpCompanyQuery(String query) {
    _followUpCompanyQuery = query;
    notifyListeners();
  }

  void applyFollowUpFilters({
    DateTimeRange? dateRange,
    DateTime? singleDate,
    required String companyQuery,
  }) {
    _followUpDateRange = dateRange;
    _followUpSingleDate = singleDate;
    _followUpCompanyQuery = companyQuery;
    notifyListeners();
  }

  void resetFollowUpFilters() {
    _followUpDateRange = null;
    _followUpSingleDate = null;
    _followUpCompanyQuery = '';
    notifyListeners();
  }

  String buildFollowUpsCsv({required bool mineOnly}) {
    final list = mineOnly ? filteredMyFollowUps : filteredTeamFollowUps;
    final buffer = StringBuffer(
      'Client Name,Company Name,Next Follow-up,Followed By,Client Email,Client Phone,Date,Remarks,Enquiry,Port,Credit Period\n',
    );
    for (final item in list) {
      buffer.writeln(
        '"${item.leadName}","${item.companyName}","${item.nextFollowUpAt?.toIso8601String() ?? ''}","${item.employeeName}","${item.clientEmail ?? ''}","${item.clientPhone ?? ''}","${item.scheduledAt.toIso8601String()}","${item.remarks ?? ''}","${item.enquiry ?? ''}","${item.port ?? ''}","${item.creditPeriod ?? ''}"',
      );
    }
    return buffer.toString();
  }

  Set<String> get selectedIds => Set.unmodifiable(_selectedIds);
  String get searchQuery => _searchQuery;
  bool get hasSelection => _selectedIds.isNotEmpty;
  List<String> get leadLevels => List.unmodifiable(_leadLevels);
  List<String> get leadStatuses => List.unmodifiable(_leadStatuses);
  List<String> get leadSources => List.unmodifiable(_leadSources);
  bool get isLoading => _isLoading;
  bool get isSaving => _isSaving;

  List<LeadModel> get filteredLeads {
    final query = _searchQuery.trim().toLowerCase();
    if (query.isEmpty) return _leads;
    return _leads.where((lead) {
      final matchesCustom = lead.customFieldValues.values.any(
        (v) => v.toLowerCase().contains(query),
      );
      return matchesCustom ||
          (lead.companyName ?? '').toLowerCase().contains(query) ||
          lead.name.toLowerCase().contains(query) ||
          (lead.email ?? '').toLowerCase().contains(query) ||
          lead.phone.toLowerCase().contains(query) ||
          (lead.notes ?? '').toLowerCase().contains(query);
    }).toList();
  }

  bool get isAllFilteredSelected {
    final list = filteredLeads;
    if (list.isEmpty) return false;
    return list.every((item) => _selectedIds.contains(item.id));
  }

  Future<void> loadLeadsData() async {
    _isLoading = true;
    notifyListeners();
    try {
      final results = await Future.wait([
        _repository.fetchLeads(),
        _repository.fetchFollowUps(),
        _repository.fetchLeadFormFields(),
      ]);
      _leads = results[0] as List<LeadModel>;
      _followUps = results[1] as List<FollowUpModel>;
      _formFields = results[2] as List<LeadFormFieldModel>;
      _selectedIds.removeWhere(
        (id) => !_leads.any((lead) => lead.id == id),
      );
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  void setFormFieldSearchQuery(String query) {
    _formFieldSearchQuery = query;
    notifyListeners();
  }

  Future<bool> addFormField({
    required String name,
    String? groupName,
    required LeadFieldAnswerType answerType,
    required bool isRequired,
    required bool showOnLeadForm,
  }) async {
    _isSaving = true;
    notifyListeners();
    try {
      await _repository.createLeadFormField(
        name: name,
        groupName: groupName,
        answerType: answerType,
        isRequired: isRequired,
        showOnLeadForm: showOnLeadForm,
      );
      _formFields = await _repository.fetchLeadFormFields();
      return true;
    } finally {
      _isSaving = false;
      notifyListeners();
    }
  }

  Future<bool> updateFormField(LeadFormFieldModel updated) async {
    _isSaving = true;
    notifyListeners();
    try {
      await _repository.updateLeadFormField(updated);
      _formFields = await _repository.fetchLeadFormFields();
      return true;
    } finally {
      _isSaving = false;
      notifyListeners();
    }
  }

  Future<bool> toggleFormFieldActive(
    LeadFormFieldModel field,
    bool showOnLeadForm,
  ) async {
    return updateFormField(field.copyWith(showOnLeadForm: showOnLeadForm));
  }

  Future<bool> deleteFormField(String id) async {
    _isSaving = true;
    notifyListeners();
    try {
      await _repository.deleteLeadFormField(id);
      _formFields = await _repository.fetchLeadFormFields();
      return true;
    } finally {
      _isSaving = false;
      notifyListeners();
    }
  }

  void setSearchQuery(String query) {
    _searchQuery = query;
    notifyListeners();
  }

  void toggleSelect(String id) {
    if (_selectedIds.contains(id)) {
      _selectedIds.remove(id);
    } else {
      _selectedIds.add(id);
    }
    notifyListeners();
  }

  void toggleSelectAll() {
    final list = filteredLeads;
    if (list.isEmpty) return;
    if (isAllFilteredSelected) {
      for (final item in list) {
        _selectedIds.remove(item.id);
      }
    } else {
      for (final item in list) {
        _selectedIds.add(item.id);
      }
    }
    notifyListeners();
  }

  Future<bool> addLead({
    required String companyName,
    required String contactName,
    required String phone,
    String? email,
    String? address,
    String? remarks,
    String leadLevel = 'Medium',
    DateTime? nextFollowUpAt,
    String? followUpNotes,
    String status = 'New',
    String assignedTo = 'Win Web',
    Map<String, String> customFieldValues = const {},
  }) async {
    _isSaving = true;
    notifyListeners();
    try {
      await _repository.createLead(
        companyName: companyName,
        contactName: contactName,
        phone: phone,
        email: email,
        address: address,
        remarks: remarks,
        leadLevel: leadLevel,
        nextFollowUpAt: nextFollowUpAt,
        followUpNotes: followUpNotes,
        status: status,
        assignedTo: assignedTo,
        customFieldValues: customFieldValues,
      );
      _leads = await _repository.fetchLeads();
      _followUps = await _repository.fetchFollowUps();
      return true;
    } finally {
      _isSaving = false;
      notifyListeners();
    }
  }

  Future<bool> updateLead(LeadModel updated) async {
    _isSaving = true;
    notifyListeners();
    try {
      await _repository.updateLead(updated);
      _leads = await _repository.fetchLeads();
      _followUps = await _repository.fetchFollowUps();
      return true;
    } finally {
      _isSaving = false;
      notifyListeners();
    }
  }

  Future<bool> scheduleLeadFollowUp({
    required LeadModel lead,
    required DateTime nextFollowUpAt,
    String? followUpNotes,
    String? status,
    String employeeName = 'Win Web',
    bool isReschedule = false,
  }) async {
    _isSaving = true;
    notifyListeners();
    try {
      await _repository.scheduleLeadFollowUp(
        lead: lead,
        nextFollowUpAt: nextFollowUpAt,
        followUpNotes: followUpNotes,
        status: status,
        employeeName: employeeName,
        isReschedule: isReschedule,
      );
      _leads = await _repository.fetchLeads();
      _followUps = await _repository.fetchFollowUps();
      return true;
    } finally {
      _isSaving = false;
      notifyListeners();
    }
  }

  Future<int> deleteSelected() async {
    if (_selectedIds.isEmpty) return 0;
    final ids = _selectedIds.toList();
    _isSaving = true;
    notifyListeners();
    try {
      await _repository.deleteLeads(ids);
      _selectedIds.clear();
      _leads = await _repository.fetchLeads();
      return ids.length;
    } finally {
      _isSaving = false;
      notifyListeners();
    }
  }

  Future<bool> deleteSingle(String id) async {
    _isSaving = true;
    notifyListeners();
    try {
      await _repository.deleteLeads([id]);
      _selectedIds.remove(id);
      _leads = await _repository.fetchLeads();
      return true;
    } finally {
      _isSaving = false;
      notifyListeners();
    }
  }
}
