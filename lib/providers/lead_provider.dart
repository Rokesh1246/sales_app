import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../core/utils/app_logger.dart';
import '../models/followup_model.dart';
import '../models/lead_draft_model.dart';
import '../models/lead_form_field_model.dart';
import '../models/lead_model.dart';
import '../services/api_client.dart';
import '../services/location_service.dart';
import '../services/sales_repository.dart';

/// Manages Leads CRUD, search, multi-select delete, follow-ups, and Lead Settings.
class LeadProvider extends ChangeNotifier {
  LeadProvider(this._repository);

  final SalesRepository _repository;

  static const String _draftsStorageKey = 'sales_app_lead_drafts';

  List<LeadModel> _leads = const [];
  List<LeadDraftModel> _drafts = const [];
  List<LeadModel> _myLeads = const [];
  List<LeadModel> _teamLeads = const [];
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
  String? _customFieldsError;
  String? _leadsError;
  String? _selectedStatusFilter;

  String? get customFieldsError => _customFieldsError;
  String? get leadsError => _leadsError;
  String? get errorMessage => _leadsError;

  static const List<String> apiStatusFilters = [
    'new',
    'contacted',
    'qualified',
    'lost',
    'won',
  ];

  List<LeadModel> get leads => List.unmodifiable(_leads);
  List<LeadDraftModel> get drafts => List.unmodifiable(_drafts);
  List<LeadModel> get myLeads => List.unmodifiable(_myLeads);
  List<LeadModel> get teamLeads => List.unmodifiable(_teamLeads);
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
  DistanceCheckResult? get lastFollowUpDistanceCheck =>
      _repository.lastFollowUpDistanceCheck;
  String? get selectedStatusFilter => _selectedStatusFilter;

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

  Future<void> loadLeadsData({String? status, String? statusFilter}) async {
    final requestedStatus = status ?? statusFilter;
    if (requestedStatus != null) {
      final clean = requestedStatus.trim().toLowerCase();
      _selectedStatusFilter =
          (clean.isEmpty || clean == 'all') ? null : clean;
    }
    _isLoading = true;
    _leadsError = null;
    notifyListeners();
    try {
      await _refreshLeadsSafe(status: _selectedStatusFilter);
      _followUps = await _repository.fetchFollowUps();
      await _refreshFormFieldsSafe();
      _selectedIds.removeWhere(
        (id) => !_leads.any((lead) => lead.id == id),
      );
    } catch (e) {
      _leadsError = e.toString();
    } finally {
      _isLoading = false;
      notifyListeners();
      unawaited(loadDrafts());
    }
  }

  /// Queries `GET /leads/?status=<new|contacted|qualified|lost|won>` (or all if null).
  Future<void> setStatusFilter(String? status) async {
    final clean = status?.trim().toLowerCase();
    final nextFilter =
        (clean == null || clean.isEmpty || clean == 'all') ? null : clean;
    _selectedStatusFilter = nextFilter;
    _isLoading = true;
    _leadsError = null;
    notifyListeners();
    try {
      await _refreshLeadsSafe(status: _selectedStatusFilter);
      _selectedIds.removeWhere(
        (id) => !_leads.any((lead) => lead.id == id),
      );
    } catch (e) {
      _leadsError = e.toString();
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> loadDrafts() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_draftsStorageKey);
      if (raw == null || raw.trim().isEmpty) {
        _drafts = const [];
      } else {
        final decoded = jsonDecode(raw);
        if (decoded is List) {
          _drafts = decoded
              .whereType<Map>()
              .map(
                (item) => LeadDraftModel.fromJson(
                  Map<String, dynamic>.from(item),
                ),
              )
              .toList();
        }
      }
      notifyListeners();
    } catch (e) {
      AppLogger.w('LeadProvider.loadDrafts skipped/failed: $e');
    }
  }

  Future<void> _persistDrafts() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final encoded = jsonEncode(_drafts.map((d) => d.toJson()).toList());
      await prefs.setString(_draftsStorageKey, encoded);
    } catch (e) {
      AppLogger.w('LeadProvider._persistDrafts skipped/failed: $e');
    }
  }

  Future<LeadDraftModel> saveDraft(LeadDraftModel draft) async {
    final next = List<LeadDraftModel>.from(_drafts);
    final idx = next.indexWhere((d) => d.id == draft.id);
    if (idx != -1) {
      next[idx] = draft;
    } else {
      next.insert(0, draft);
    }
    _drafts = next;
    notifyListeners();
    await _persistDrafts();
    return draft;
  }

  Future<void> deleteDraft(String draftId) async {
    _drafts = _drafts.where((d) => d.id != draftId).toList();
    notifyListeners();
    await _persistDrafts();
  }

  Future<bool> loadMyLeads() async {
    _isLoading = true;
    _leadsError = null;
    notifyListeners();
    try {
      _myLeads = await _repository.fetchMyLeads();
      return true;
    } on ApiException catch (e) {
      _leadsError = e.message;
      AppLogger.w('LeadProvider.loadMyLeads ApiException: ${e.message}');
      return false;
    } catch (e, st) {
      _leadsError = 'Failed to load my leads: $e';
      AppLogger.e('LeadProvider.loadMyLeads failed', e, st);
      return false;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<bool> loadTeamLeads() async {
    _isLoading = true;
    _leadsError = null;
    notifyListeners();
    try {
      _teamLeads = await _repository.fetchTeamLeads();
      return true;
    } on ApiException catch (e) {
      _leadsError = e.message;
      AppLogger.w('LeadProvider.loadTeamLeads ApiException: ${e.message}');
      return false;
    } catch (e, st) {
      _leadsError = 'Failed to load team leads: $e';
      AppLogger.e('LeadProvider.loadTeamLeads failed', e, st);
      return false;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> _refreshLeadsSafe({String? status}) async {
    try {
      _leads = await _repository.fetchLeads(status: status);
      _leadsError = null;
    } on ApiException catch (e) {
      _leadsError = e.message;
      AppLogger.w('LeadProvider._refreshLeadsSafe: ${e.message}');
    } catch (e, st) {
      _leadsError = 'Failed to load leads: $e';
      AppLogger.e('LeadProvider._refreshLeadsSafe failed', e, st);
    }
  }

  Future<bool> loadCustomFields() async {
    _isLoading = true;
    _customFieldsError = null;
    notifyListeners();
    try {
      _formFields = await _repository.fetchLeadFormFields();
      return true;
    } on ApiException catch (e) {
      _customFieldsError = e.message;
      AppLogger.w('LeadProvider.loadCustomFields ApiException: ${e.message}');
      return false;
    } catch (e, st) {
      _customFieldsError = 'Failed to load custom fields: $e';
      AppLogger.e('LeadProvider.loadCustomFields failed', e, st);
      return false;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> _refreshFormFieldsSafe() async {
    try {
      _formFields = await _repository.fetchLeadFormFields();
      _customFieldsError = null;
    } on ApiException catch (e) {
      _customFieldsError = e.message;
      AppLogger.w('LeadProvider._refreshFormFieldsSafe: ${e.message}');
    } catch (e, st) {
      _customFieldsError = 'Failed to load custom fields: $e';
      AppLogger.e('LeadProvider._refreshFormFieldsSafe failed', e, st);
    }
  }

  void setFormFieldSearchQuery(String query) {
    _formFieldSearchQuery = query;
    notifyListeners();
  }

  Future<LeadFormFieldModel?> fetchFormFieldById(String id) async {
    _customFieldsError = null;
    try {
      return await _repository.fetchLeadFormFieldById(id);
    } on ApiException catch (e) {
      _customFieldsError = e.message;
      AppLogger.w('LeadProvider.fetchFormFieldById ApiException: ${e.message}');
      notifyListeners();
      return null;
    } catch (e, st) {
      _customFieldsError = 'Failed to fetch field: $e';
      AppLogger.e('LeadProvider.fetchFormFieldById failed', e, st);
      notifyListeners();
      return null;
    }
  }

  Future<bool> addFormField({
    required String name,
    String? groupName,
    required LeadFieldAnswerType answerType,
    required bool isRequired,
    required bool showOnLeadForm,
    String? fieldKey,
    int sortOrder = 10,
    List<CustomFieldOption> options = const [],
    int? clientId,
  }) async {
    _isSaving = true;
    _customFieldsError = null;
    notifyListeners();
    try {
      await _repository.createLeadFormField(
        name: name,
        groupName: groupName,
        answerType: answerType,
        isRequired: isRequired,
        showOnLeadForm: showOnLeadForm,
        fieldKey: fieldKey,
        sortOrder: sortOrder,
        options: options,
        clientId: clientId,
      );
      _formFields = await _repository.fetchLeadFormFields();
      return true;
    } on ApiException catch (e) {
      _customFieldsError = e.message;
      AppLogger.w('LeadProvider.addFormField ApiException: ${e.message}');
      return false;
    } catch (e, st) {
      _customFieldsError = 'Failed to create field: $e';
      AppLogger.e('LeadProvider.addFormField failed', e, st);
      return false;
    } finally {
      _isSaving = false;
      notifyListeners();
    }
  }

  Future<bool> updateFormField(LeadFormFieldModel updated) async {
    _isSaving = true;
    _customFieldsError = null;
    notifyListeners();
    try {
      await _repository.updateLeadFormField(updated);
      _formFields = await _repository.fetchLeadFormFields();
      return true;
    } on ApiException catch (e) {
      _customFieldsError = e.message;
      AppLogger.w('LeadProvider.updateFormField ApiException: ${e.message}');
      return false;
    } catch (e, st) {
      _customFieldsError = 'Failed to update field: $e';
      AppLogger.e('LeadProvider.updateFormField failed', e, st);
      return false;
    } finally {
      _isSaving = false;
      notifyListeners();
    }
  }

  Future<bool> toggleFormFieldActive(
    LeadFormFieldModel field,
    bool showOnLeadForm, {
    bool isArchived = false,
  }) async {
    _isSaving = true;
    _customFieldsError = null;
    notifyListeners();
    try {
      await _repository.updateLeadFormFieldStatus(
        field: field,
        isActive: showOnLeadForm,
        isArchived: isArchived,
      );
      _formFields = await _repository.fetchLeadFormFields();
      return true;
    } on ApiException catch (e) {
      _customFieldsError = e.message;
      AppLogger.w(
        'LeadProvider.toggleFormFieldActive ApiException: ${e.message}',
      );
      return false;
    } catch (e, st) {
      _customFieldsError = 'Failed to update field status: $e';
      AppLogger.e('LeadProvider.toggleFormFieldActive failed', e, st);
      return false;
    } finally {
      _isSaving = false;
      notifyListeners();
    }
  }

  Future<bool> deleteFormField(String id) async {
    _isSaving = true;
    _customFieldsError = null;
    notifyListeners();
    try {
      await _repository.deleteLeadFormField(id);
      _formFields = await _repository.fetchLeadFormFields();
      return true;
    } on ApiException catch (e) {
      _customFieldsError = e.message;
      AppLogger.w('LeadProvider.deleteFormField ApiException: ${e.message}');
      return false;
    } catch (e, st) {
      _customFieldsError = 'Failed to delete field: $e';
      AppLogger.e('LeadProvider.deleteFormField failed', e, st);
      return false;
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

  Future<CardScanResult?> scanBusinessCard({
    required Uint8List imageBytes,
    String filename = 'business_card.jpg',
  }) async {
    _leadsError = null;
    try {
      return await _repository.scanBusinessCard(
        imageBytes: imageBytes,
        filename: filename,
      );
    } on ApiException catch (e) {
      _leadsError = e.message;
      AppLogger.w('LeadProvider.scanBusinessCard ApiException: ${e.message}');
      notifyListeners();
      return null;
    } catch (e, st) {
      _leadsError = 'Failed to scan card: $e';
      AppLogger.e('LeadProvider.scanBusinessCard failed', e, st);
      notifyListeners();
      return null;
    }
  }

  Future<List<LeadFollowUpEntry>> loadLeadFollowUps(String leadId) async {
    _leadsError = null;
    try {
      final items = await _repository.fetchLeadFollowUps(leadId);
      final idx = _leads.indexWhere((l) => l.id == leadId);
      if (idx != -1) {
        final next = List<LeadModel>.from(_leads);
        next[idx] = next[idx].copyWith(
          followups: List<LeadFollowUpEntry>.unmodifiable(items),
        );
        _leads = next;
        notifyListeners();
      }
      return items;
    } on ApiException catch (e) {
      _leadsError = e.message;
      AppLogger.w('LeadProvider.loadLeadFollowUps ApiException: ${e.message}');
      notifyListeners();
      return const [];
    } catch (e, st) {
      _leadsError = 'Failed to load follow-ups: $e';
      AppLogger.e('LeadProvider.loadLeadFollowUps failed', e, st);
      notifyListeners();
      return const [];
    }
  }

  Future<LeadModel?> fetchLeadById(String id) async {
    _leadsError = null;
    try {
      final detail = await _repository.fetchLeadById(id);
      if (detail != null) {
        final idx = _leads.indexWhere((l) => l.id == detail.id);
        final next = List<LeadModel>.from(_leads);
        if (idx != -1) {
          next[idx] = detail;
        } else {
          next.add(detail);
        }
        _leads = next;
        notifyListeners();
      }
      return detail;
    } on ApiException catch (e) {
      _leadsError = e.message;
      AppLogger.w('LeadProvider.fetchLeadById ApiException: ${e.message}');
      notifyListeners();
      return null;
    } catch (e, st) {
      _leadsError = 'Failed to load lead details: $e';
      AppLogger.e('LeadProvider.fetchLeadById failed', e, st);
      notifyListeners();
      return null;
    }
  }

  Map<String, String> _mapCustomFieldKeysForApi(Map<String, String> values) {
    if (values.isEmpty) return const {};
    final mapped = <String, String>{};
    for (final entry in values.entries) {
      String apiKey = entry.key;
      for (final field in _formFields) {
        if (field.id == entry.key &&
            field.fieldKey != null &&
            field.fieldKey!.trim().isNotEmpty) {
          apiKey = field.fieldKey!.trim();
          break;
        }
      }
      mapped[apiKey] = entry.value;
    }
    return mapped;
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
    double? latitude,
    double? longitude,
    String? locationAddress,
    int? clientId,
  }) async {
    _isSaving = true;
    _leadsError = null;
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
        customFieldValues: _mapCustomFieldKeysForApi(customFieldValues),
        latitude: latitude,
        longitude: longitude,
        locationAddress: locationAddress,
        clientId: clientId,
      );
      _leads = await _repository.fetchLeads(status: _selectedStatusFilter);
      _followUps = await _repository.fetchFollowUps();
      return true;
    } on ApiException catch (e) {
      _leadsError = e.message;
      AppLogger.w('LeadProvider.addLead ApiException: ${e.message}');
      return false;
    } catch (e, st) {
      _leadsError = 'Failed to create lead: $e';
      AppLogger.e('LeadProvider.addLead failed', e, st);
      return false;
    } finally {
      _isSaving = false;
      notifyListeners();
    }
  }

  Future<bool> updateLead(LeadModel updated) async {
    _isSaving = true;
    _leadsError = null;
    notifyListeners();
    try {
      final apiReady = updated.copyWith(
        customFieldValues: _mapCustomFieldKeysForApi(updated.customFieldValues),
      );
      await _repository.updateLead(apiReady);
      _leads = await _repository.fetchLeads(status: _selectedStatusFilter);
      _followUps = await _repository.fetchFollowUps();
      return true;
    } on ApiException catch (e) {
      _leadsError = e.message;
      AppLogger.w('LeadProvider.updateLead ApiException: ${e.message}');
      return false;
    } catch (e, st) {
      _leadsError = 'Failed to update lead: $e';
      AppLogger.e('LeadProvider.updateLead failed', e, st);
      return false;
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
    String? latitude,
    String? longitude,
    String? locationAddress,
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
        latitude: latitude,
        longitude: longitude,
        locationAddress: locationAddress,
      );
      _leads = await _repository.fetchLeads(status: _selectedStatusFilter);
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
    _leadsError = null;
    notifyListeners();
    try {
      await _repository.deleteLeads(ids);
      _selectedIds.clear();
      _leads = await _repository.fetchLeads(status: _selectedStatusFilter);
      return ids.length;
    } on ApiException catch (e) {
      _leadsError = e.message;
      AppLogger.w('LeadProvider.deleteSelected ApiException: ${e.message}');
      return 0;
    } catch (e, st) {
      _leadsError = 'Failed to delete leads: $e';
      AppLogger.e('LeadProvider.deleteSelected failed', e, st);
      return 0;
    } finally {
      _isSaving = false;
      notifyListeners();
    }
  }

  Future<bool> deleteSingle(String id) async {
    _isSaving = true;
    _leadsError = null;
    notifyListeners();
    try {
      await _repository.deleteLeads([id]);
      _selectedIds.remove(id);
      _leads = await _repository.fetchLeads(status: _selectedStatusFilter);
      return true;
    } on ApiException catch (e) {
      _leadsError = e.message;
      AppLogger.w('LeadProvider.deleteSingle ApiException: ${e.message}');
      return false;
    } catch (e, st) {
      _leadsError = 'Failed to delete lead: $e';
      AppLogger.e('LeadProvider.deleteSingle failed', e, st);
      return false;
    } finally {
      _isSaving = false;
      notifyListeners();
    }
  }
}
