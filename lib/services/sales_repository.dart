import 'dart:typed_data';

import '../models/dashboard_summary.dart';
import '../models/employee_model.dart';
import '../models/followup_model.dart';
import '../models/lead_form_field_model.dart';
import '../models/lead_model.dart';
import '../models/notification_item.dart';
import '../models/user_mapping_model.dart';
import '../models/user_profile.dart';
import 'api_client.dart';
import 'auth_session_storage.dart';
import 'location_service.dart';

/// Repository/service abstraction for Sales CRM data backed by [ApiClient].
class SalesRepository {
  SalesRepository({
    ApiClient? apiClient,
    AuthSessionStorage? sessionStorage,
  }) : apiClient = apiClient ?? ApiClient(),
        sessionStorage = sessionStorage ?? MemoryAuthSessionStorage() {
    this.apiClient.onTokensUpdated = (tokens) {
      this.sessionStorage.saveTokens(
            accessToken: tokens.accessToken,
            refreshToken: tokens.refreshToken,
          );
    };
  }

  /// Last GPS proximity check computed from the follow-up API response.
  DistanceCheckResult? lastFollowUpDistanceCheck;

  final ApiClient apiClient;
  final AuthSessionStorage sessionStorage;

  static const String leadsEndpoint = '/leads/';
  static const Set<String> leadStatusQueryValues = {
    'new',
    'contacted',
    'qualified',
    'lost',
    'won',
  };

  String? get accessToken => apiClient.accessToken;
  String? get refreshToken => apiClient.refreshToken;
  bool get hasTokens => apiClient.hasTokens;
  Map<String, String> get authHeaders => apiClient.buildHeaders();

  Future<AuthTokens> loginWithJwt({
    required String email,
    required String password,
  }) {
    return apiClient.login(email: email, password: password);
  }

  Future<Map<String, dynamic>> registerUser({
    required String email,
    required String password,
    required String phone,
    required String firstName,
    required String lastName,
  }) {
    return apiClient.registerUser(
      email: email,
      password: password,
      phone: phone,
      firstName: firstName,
      lastName: lastName,
    );
  }

  Future<RegisterSendOtpResult> sendRegistrationOtp({required String email}) {
    return apiClient.sendRegistrationOtp(email: email);
  }

  Future<VerifyEmailOtpResult> verifyRegistrationOtp({
    required String email,
    required String otp,
  }) {
    return apiClient.verifyRegistrationOtp(email: email, otp: otp);
  }

  Future<RegisterEmailStatus> fetchRegistrationEmailStatus({
    required String email,
  }) {
    return apiClient.fetchRegistrationEmailStatus(email: email);
  }

  Future<Map<String, dynamic>> completeRegistration({
    required String contactEmail,
    required String companyName,
    required String firstName,
    required String lastName,
    required String phone,
    required String industry,
    required String password,
  }) {
    return apiClient.completeRegistration(
      contactEmail: contactEmail,
      companyName: companyName,
      firstName: firstName,
      lastName: lastName,
      phone: phone,
      industry: industry,
      password: password,
    );
  }

  Future<String?> requestPasswordReset({required String email}) {
    return apiClient.requestPasswordReset(email: email);
  }

  Future<RegisterSendOtpResult> sendPasswordResetOtp({required String email}) {
    return apiClient.sendPasswordResetOtp(email: email);
  }

  Future<String?> confirmPasswordReset({
    String? uid,
    String? token,
    String? email,
    String? otp,
    required String newPassword,
    required String reNewPassword,
  }) {
    return apiClient.confirmPasswordReset(
      uid: uid,
      token: token,
      email: email,
      otp: otp,
      newPassword: newPassword,
      reNewPassword: reNewPassword,
    );
  }

  Future<String?> confirmPasswordResetOtp({
    required String email,
    required String otp,
    required String newPassword,
  }) {
    return apiClient.confirmPasswordResetOtp(
      email: email,
      otp: otp,
      newPassword: newPassword,
    );
  }

  Future<EmailCheckStatus> checkEmailStatus({required String email}) {
    return apiClient.checkEmailStatus(email: email);
  }

  Future<String?> sendEmailOtp({required String email}) {
    return apiClient.sendEmailOtp(email: email);
  }

  Future<VerifyEmailOtpResult> verifyEmailOtp({
    required String email,
    required String otp,
  }) {
    return apiClient.verifyEmailOtp(email: email, otp: otp);
  }

  Future<String?> changePassword({
    required String currentPassword,
    required String newPassword,
    required String reNewPassword,
  }) {
    return apiClient.changePassword(
      currentPassword: currentPassword,
      newPassword: newPassword,
      reNewPassword: reNewPassword,
    );
  }

  Future<UserProfile> fetchCurrentUser() async {
    final json = await apiClient.fetchCurrentUser();
    return UserProfile.fromJson(json);
  }

  Future<UserProfile> updateCurrentUserProfile({
    String? firstName,
    String? lastName,
    String? phone,
    Uint8List? profilePictureBytes,
    String profilePictureFilename = 'profile_picture.jpg',
  }) async {
    final json = await apiClient.updateCurrentUserProfile(
      firstName: firstName,
      lastName: lastName,
      phone: phone,
      profilePictureBytes: profilePictureBytes,
      profilePictureFilename: profilePictureFilename,
    );
    return UserProfile.fromJson(json);
  }

  void setAuthTokens({
    required String accessToken,
    required String refreshToken,
  }) =>
      apiClient.setTokens(
        accessToken: accessToken,
        refreshToken: refreshToken,
      );

  Future<void> clearAuthTokens() async {
    apiClient.clearTokens();
    await sessionStorage.clear();
  }

  Future<void> persistSessionProfile(UserProfile profile) async {
    if (!apiClient.hasTokens) return;
    await sessionStorage.saveProfile(profile);
  }
  Future<UserProfile> fetchProfile() async {
    return const UserProfile(
      id: 'usr_001',
      name: 'Win Web',
      email: 'win@gmail.com',
      phone: '+91 98401 00001',
      role: 'Admin',
      department: 'Sales & Operations',
      companyName: 'SalesPro',
      logoText: 'SalesPro',
      isAdmin: true,
      permissions: ['manage_employees'],
      planName: 'Active Business Plan',
    );
  }

  Future<PendingProfileUpdate> submitProfileUpdateForTlApproval({
    required String currentUserName,
    required String name,
    required String email,
    required String department,
    required String companyName,
  }) async {
    final request = PendingProfileUpdate(
      name: name.trim(),
      email: email.trim(),
      department: department.trim(),
      companyName: companyName.trim(),
      requestedAt: DateTime.now(),
    );
    _ensureNotificationsStore().insert(
      0,
      NotificationItem(
        id: 'notif_${DateTime.now().microsecondsSinceEpoch}',
        title: 'Profile Update Sent for TL Approval',
        body:
            '$currentUserName requested profile changes (Name: ${request.name}, Email: ${request.email}). Waiting for Team Lead approval.',
        createdAt: DateTime.now(),
        category: NotificationCategory.team,
      ),
    );
    return request;
  }

  /// API-only employee list (no hardcoded mock employees).
  final List<EmployeeModel> _employeesStore = [];

  final List<UserMappingModel> _mappingsStore = [];

  Future<List<UserMappingModel>> fetchUserMappings() async {
    if (apiClient.hasTokens) {
      final items = await apiClient.fetchAllMappings();
      return items.map(UserMappingModel.fromApiJson).toList();
    }
    return List<UserMappingModel>.unmodifiable(_mappingsStore);
  }

  Future<UserMappingModel?> fetchParentMapping(String parentId) async {
    if (apiClient.hasTokens) {
      final json = await apiClient.fetchParentMappings(parentId);
      if (json.isEmpty) return null;
      return UserMappingModel.fromApiJson(json);
    }
    for (final m in _mappingsStore) {
      if (m.parentUserId == parentId) return m;
    }
    return null;
  }

  Future<UserMappingModel> saveUserMapping({
    required String parentUserId,
    required List<String> mappedUserIds,
    String? branch,
  }) async {
    final cleanedIds = mappedUserIds
        .where((id) => id != parentUserId)
        .toSet()
        .toList();
    if (apiClient.hasTokens) {
      final childInts = cleanedIds
          .map((id) => int.tryParse(id.trim()))
          .whereType<int>()
          .toList();
      await apiClient.mapParentChildren(
        parentId: parentUserId,
        childrenIds: childInts,
      );
    }
    final existingIdx = _mappingsStore.indexWhere(
      (m) => m.parentUserId == parentUserId,
    );
    if (existingIdx != -1) {
      final updated = _mappingsStore[existingIdx].copyWith(
        mappedUserIds: List<String>.unmodifiable(cleanedIds),
        branch: branch,
        clearBranch: branch == null,
        updatedAt: DateTime.now(),
      );
      _mappingsStore[existingIdx] = updated;
      return updated;
    }

    final created = UserMappingModel(
      id: 'map_${DateTime.now().microsecondsSinceEpoch}',
      parentUserId: parentUserId,
      mappedUserIds: List<String>.unmodifiable(cleanedIds),
      branch: branch,
      updatedAt: DateTime.now(),
    );
    _mappingsStore.insert(0, created);
    return created;
  }

  Future<void> unmapUserMapping({
    required String parentUserId,
    required List<String> childUserIds,
  }) async {
    if (apiClient.hasTokens) {
      final childInts = childUserIds
          .map((id) => int.tryParse(id.trim()))
          .whereType<int>()
          .toList();
      await apiClient.unmapParentChildren(
        parentId: parentUserId,
        childrenIds: childInts,
      );
    }
    final removeSet = childUserIds.toSet();
    final idx = _mappingsStore.indexWhere(
      (m) => m.parentUserId == parentUserId,
    );
    if (idx != -1) {
      final remaining = _mappingsStore[idx]
          .mappedUserIds
          .where((id) => !removeSet.contains(id))
          .toList();
      _mappingsStore[idx] = _mappingsStore[idx].copyWith(
        mappedUserIds: List<String>.unmodifiable(remaining),
        updatedAt: DateTime.now(),
      );
    }
  }

  Future<void> deleteUserMapping(String id) async {
    _mappingsStore.removeWhere((m) => m.id == id);
  }

  Future<List<EmployeeModel>> fetchEmployees() async {
    if (apiClient.hasTokens) {
      final rawList = await apiClient.fetchUsers();
      return rawList.map(EmployeeModel.fromJson).toList();
    }
    return const [];
  }

  Future<EmployeeModel> createEmployee({
    required String firstName,
    required String lastName,
    required String email,
    required String phone,
    required bool isActive,
    String? password,
    String role = 'Sales Executive',
    String? department,
    String? address,
    String? avatarUrl,
    Uint8List? avatarBytes,
  }) async {
    final cleanAvatar =
        avatarUrl?.trim().isEmpty ?? true ? null : avatarUrl!.trim();
    final cleanDept =
        department?.trim().isEmpty ?? true ? null : department!.trim();
    final cleanAddress =
        address?.trim().isEmpty ?? true ? null : address!.trim();

    if (apiClient.hasTokens) {
      final json = await apiClient.createEmployee(
        email: email,
        password: password ?? '',
        phone: phone,
        firstName: firstName,
        lastName: lastName,
        isActive: isActive,
        profilePictureBytes: avatarBytes,
      );
      final parsed = EmployeeModel.fromJson(json);
      final created = EmployeeModel(
        id: parsed.id.isNotEmpty
            ? parsed.id
            : 'emp_${DateTime.now().microsecondsSinceEpoch}',
        firstName:
            parsed.firstName.isNotEmpty ? parsed.firstName : firstName.trim(),
        lastName:
            parsed.lastName.isNotEmpty ? parsed.lastName : lastName.trim(),
        email: parsed.email.isNotEmpty ? parsed.email : email.trim(),
        phone: parsed.phone.isNotEmpty ? parsed.phone : phone.trim(),
        isActive: json.containsKey('is_active') ? parsed.isActive : isActive,
        createdAt: parsed.createdAt,
        role: role.trim().isEmpty ? 'Sales Executive' : role.trim(),
        department: cleanDept ?? parsed.department,
        address: cleanAddress ?? parsed.address,
        avatarUrl: parsed.avatarUrl ?? cleanAvatar,
        avatarBytes: avatarBytes,
      );
      return created;
    }

    final created = EmployeeModel(
      id: 'emp_${DateTime.now().microsecondsSinceEpoch}',
      firstName: firstName.trim(),
      lastName: lastName.trim(),
      email: email.trim(),
      phone: phone.trim(),
      isActive: isActive,
      createdAt: DateTime.now(),
      role: role.trim().isEmpty ? 'Sales Executive' : role.trim(),
      department: cleanDept,
      address: cleanAddress,
      avatarUrl: cleanAvatar,
      avatarBytes: avatarBytes,
    );
    _employeesStore.insert(0, created);
    return created;
  }

  Future<EmployeeModel> updateEmployee(EmployeeModel employee) async {
    final index = _employeesStore.indexWhere((e) => e.id == employee.id);
    if (index != -1) {
      _employeesStore[index] = employee;
    }
    return employee;
  }

  Future<void> deleteEmployees(List<String> ids) async {
    final idSet = ids.toSet();
    _employeesStore.removeWhere((e) => idSet.contains(e.id));
  }

  List<LeadModel>? _leadsStore;

  List<LeadModel> _ensureLeadsStore() {
    if (_leadsStore != null) return _leadsStore!;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    _leadsStore = [
      LeadModel(
        id: 'ld_101',
        name: 'Aravind',
        companyName: 'PortZo Cargo Pvt Ltd',
        email: 'aravind@portzocargo.com',
        phone: '+91 98401 11223',
        address: 'Anna Nagar West Extension, Chennai - 600101',
        leadLevel: 'High',
        status: 'Qualified',
        source: 'Website',
        assignedTo: 'Win Web',
        createdAt: today.add(const Duration(hours: 10, minutes: 30)),
        nextFollowUpAt: today.add(const Duration(hours: 16)),
        followUpNotes: 'Call back with revised FCL quotation.',
        notes: 'Requested sea freight quote for Chennai -> Singapore',
      ),
      LeadModel(
        id: 'ld_102',
        name: 'Meena',
        companyName: 'Global Trade Line',
        email: 'meena@globaltrade.in',
        phone: '+91 98402 33445',
        address: 'Guindy Industrial Estate, Chennai',
        leadLevel: 'Medium',
        status: 'New',
        source: 'Referral',
        assignedTo: 'Win Web',
        createdAt: today.add(const Duration(hours: 11, minutes: 15)),
        nextFollowUpAt: today.add(const Duration(days: 1, hours: 11)),
        followUpNotes: 'Share air cargo rate card.',
        notes: 'Air cargo pricing inquiry',
      ),
      LeadModel(
        id: 'ld_103',
        name: 'Karthik',
        companyName: 'Apex Freight Co',
        email: 'karthik@apexfreight.com',
        phone: '+91 98840 55667',
        address: 'Parrys Corner, Chennai',
        leadLevel: 'High',
        status: 'Contacted',
        source: 'Cold Call',
        assignedTo: 'Priya S',
        createdAt: today.subtract(const Duration(days: 1)),
        nextFollowUpAt: today,
        followUpNotes: 'Confirm demo slot with operations head.',
        notes: 'Follow up on customs clearance contract',
      ),
      LeadModel(
        id: 'ld_104',
        name: 'Suresh',
        companyName: 'Oceanic Movers',
        email: 'suresh@oceanicmovers.com',
        phone: '+91 97901 77889',
        address: 'Harbour Road, Tuticorin',
        leadLevel: 'Low',
        status: 'Won',
        source: 'Website',
        assignedTo: 'Arun Kumar',
        createdAt: today.subtract(const Duration(days: 2)),
        nextFollowUpAt: today.add(const Duration(days: 2)),
        notes: 'Monthly container booking confirmed',
      ),
      LeadModel(
        id: 'ld_105',
        name: 'Lakshmi',
        companyName: 'South Coast Shipping',
        email: 'lakshmi@southcoast.in',
        phone: '+91 94441 99001',
        address: 'Tiruppur Main Road, Coimbatore',
        leadLevel: 'Medium',
        status: 'Qualified',
        source: 'Walk-in',
        assignedTo: 'Meena Devi',
        createdAt: today.subtract(const Duration(days: 4)),
        nextFollowUpAt: today.subtract(const Duration(days: 1)),
        notes: 'Needs updated warehouse tariff sheet',
      ),
      LeadModel(
        id: 'ld_106',
        name: 'Vikram',
        companyName: 'Horizon Supply Chain',
        email: 'vikram@horizonsupply.com',
        phone: '+91 99400 22334',
        address: 'Whitefield, Bengaluru',
        leadLevel: 'Low',
        status: 'Contacted',
        source: 'Referral',
        assignedTo: 'Priya S',
        createdAt: today.subtract(const Duration(days: 9)),
        nextFollowUpAt: today.add(const Duration(days: 3)),
        notes: 'Scheduled quarterly logistics review',
      ),
    ];
    return _leadsStore!;
  }

  /// Fetches leads from `GET /leads/` with the JWT `Authorization` header.
  /// When [status] is one of `new`, `contacted`, `qualified`, `lost`, or `won`,
  /// sends `?status=<value>` as a query parameter.
  Future<List<LeadModel>> fetchLeads({String? status}) async {
    final normalizedStatus = _normalizeLeadStatusQuery(status);

    if (apiClient.hasTokens) {
      final items = await apiClient.fetchLeads(status: normalizedStatus);
      final fetched = items.map(LeadModel.fromJson).toList();
      if (normalizedStatus == null) {
        _leadsStore = fetched;
      }
      return List<LeadModel>.unmodifiable(fetched);
    }

    final store = _ensureLeadsStore();
    if (normalizedStatus == null) {
      return List<LeadModel>.unmodifiable(store);
    }
    return List<LeadModel>.unmodifiable(
      store.where(
        (lead) => lead.status.trim().toLowerCase() == normalizedStatus,
      ),
    );
  }

  static String? _normalizeLeadStatusQuery(String? status) {
    if (status == null) return null;
    final trimmed = status.trim().toLowerCase();
    if (trimmed.isEmpty || trimmed == 'all') return null;
    return leadStatusQueryValues.contains(trimmed) ? trimmed : trimmed;
  }

  Future<List<LeadModel>> fetchMyLeads() async {
    if (apiClient.hasTokens) {
      final items = await apiClient.fetchMyLeads();
      return items.map(LeadModel.fromJson).toList();
    }
    return List<LeadModel>.unmodifiable(_ensureLeadsStore());
  }

  Future<List<LeadModel>> fetchTeamLeads() async {
    if (apiClient.hasTokens) {
      final items = await apiClient.fetchTeamLeads();
      return items.map(LeadModel.fromJson).toList();
    }
    return List<LeadModel>.unmodifiable(_ensureLeadsStore());
  }

  Future<LeadModel?> fetchLeadById(String id) async {
    if (apiClient.hasTokens) {
      final json = await apiClient.fetchLead(id);
      return LeadModel.fromJson(json);
    }
    for (final lead in _ensureLeadsStore()) {
      if (lead.id == id) return lead;
    }
    return null;
  }

  Future<LeadModel> createLead({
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
    String source = 'Manual',
    String assignedTo = 'Win Web',
    Map<String, String> customFieldValues = const {},
    double? latitude,
    double? longitude,
    String? locationAddress,
    int? clientId,
  }) async {
    final cleanedCustomFields = <String, String>{};
    for (final entry in customFieldValues.entries) {
      final trimmed = entry.value.trim();
      if (trimmed.isNotEmpty) {
        cleanedCustomFields[entry.key] = trimmed;
      }
    }
    if (apiClient.hasTokens) {
      final json = await apiClient.createLead(
        companyName: companyName,
        name: contactName,
        phone: phone,
        customerEmail: email,
        address: address,
        latitude: latitude,
        longitude: longitude,
        locationAddress: locationAddress,
        remarks: remarks,
        customFields: cleanedCustomFields,
        clientId: clientId,
      );
      return LeadModel.fromJson(json);
    }

    final store = _ensureLeadsStore();
    final created = LeadModel(
      id: 'ld_${DateTime.now().microsecondsSinceEpoch}',
      companyName: companyName.trim(),
      name: contactName.trim(),
      email: email?.trim().isEmpty ?? true ? null : email!.trim(),
      phone: phone.trim(),
      address: address?.trim().isEmpty ?? true ? null : address!.trim(),
      notes: remarks?.trim().isEmpty ?? true ? null : remarks!.trim(),
      leadLevel: leadLevel,
      nextFollowUpAt: nextFollowUpAt,
      followUpNotes:
          followUpNotes?.trim().isEmpty ?? true ? null : followUpNotes!.trim(),
      status: status,
      source: source,
      assignedTo: assignedTo,
      createdAt: DateTime.now(),
      customFieldValues: Map<String, String>.unmodifiable(cleanedCustomFields),
      latitude: latitude,
      longitude: longitude,
      locationAddress: locationAddress,
      clientId: clientId,
    );
    store.insert(0, created);
    if (nextFollowUpAt != null) {
      _ensureFollowUpsStore().insert(
        0,
        FollowUpModel(
          id: 'fu_${DateTime.now().microsecondsSinceEpoch}',
          leadId: created.id,
          leadName: created.name,
          companyName: created.companyName ?? created.name,
          nextFollowUpAt: nextFollowUpAt,
          employeeName: assignedTo,
          clientEmail: created.email,
          clientPhone: created.phone,
          scheduledAt: DateTime.now(),
          status: 'Scheduled',
          isMine: true,
          remarks: created.followUpNotes ?? created.notes,
        ),
      );
    }
    return created;
  }

  Future<LeadModel> updateLead(LeadModel lead) async {
    if (apiClient.hasTokens) {
      final payload = <String, dynamic>{
        'name': lead.name.trim(),
        'phone': lead.phone.trim(),
        'status': lead.status.trim().toLowerCase(),
        if (lead.companyName != null && lead.companyName!.trim().isNotEmpty)
          'company_name': lead.companyName!.trim(),
        if (lead.email != null && lead.email!.trim().isNotEmpty)
          'customer_email': lead.email!.trim(),
        if (lead.address != null && lead.address!.trim().isNotEmpty)
          'address': lead.address!.trim(),
        if (lead.latitude != null) 'latitude': lead.latitude,
        if (lead.longitude != null) 'longitude': lead.longitude,
        if (lead.locationAddress != null &&
            lead.locationAddress!.trim().isNotEmpty)
          'location_address': lead.locationAddress!.trim(),
        if (lead.notes != null && lead.notes!.trim().isNotEmpty)
          'remarks': lead.notes!.trim(),
        if (lead.customFieldValues.isNotEmpty)
          'custom_fields': lead.customFieldValues,
      };
      final json = await apiClient.updateLead(lead.id, fields: payload);
      return json.isEmpty ? lead : LeadModel.fromJson(json);
    }
    final store = _ensureLeadsStore();
    final index = store.indexWhere((e) => e.id == lead.id);
    if (index != -1) {
      store[index] = lead;
    }
    return lead;
  }

  Future<LeadModel> scheduleLeadFollowUp({
    required LeadModel lead,
    required DateTime nextFollowUpAt,
    String? followUpNotes,
    String? status,
    String employeeName = 'Win Web',
    bool isReschedule = false,
    String followupType = 'call',
    String? subject,
    String outcome = '',
    DateTime? followupDate,
    String? latitude,
    String? longitude,
    String? locationAddress,
    bool sendParentEmails = true,
  }) async {
    final cleanNotes =
        followUpNotes?.trim().isEmpty ?? true ? null : followUpNotes!.trim();
    lastFollowUpDistanceCheck = null;
    if (apiClient.hasTokens) {
      final responseJson = await apiClient.createLeadFollowUp(
        leadId: lead.id,
        followupType: followupType,
        subject: (subject != null && subject.trim().isNotEmpty)
            ? subject.trim()
            : (isReschedule ? 'Rescheduled follow-up' : 'Follow-up call'),
        remarks: cleanNotes ?? '',
        status: (status ?? 'pending').toLowerCase(),
        outcome: outcome,
        followupDate: followupDate ?? nextFollowUpAt,
        nextFollowupDate: nextFollowUpAt,
        latitude: latitude ?? lead.latitude?.toString(),
        longitude: longitude ?? lead.longitude?.toString(),
        locationAddress: locationAddress ?? lead.locationAddress,
        sendParentEmails: sendParentEmails,
      );
      final respLat = double.tryParse(
            (responseJson['latitude'] ?? latitude ?? '').toString().trim(),
          );
      final respLng = double.tryParse(
            (responseJson['longitude'] ?? longitude ?? '').toString().trim(),
          );
      lastFollowUpDistanceCheck = LocationService.compareDistance(
        leadLat: lead.latitude,
        leadLng: lead.longitude,
        followUpLat: respLat,
        followUpLng: respLng,
      );
    } else {
      final sentLat = double.tryParse((latitude ?? '').trim());
      final sentLng = double.tryParse((longitude ?? '').trim());
      lastFollowUpDistanceCheck = LocationService.compareDistance(
        leadLat: lead.latitude,
        leadLng: lead.longitude,
        followUpLat: sentLat,
        followUpLng: sentLng,
      );
    }
    final updated = lead.copyWith(
      nextFollowUpAt: nextFollowUpAt,
      followUpNotes: cleanNotes,
      status: status ?? lead.status,
    );
    if (!apiClient.hasTokens) {
      await updateLead(updated);
    }

    _ensureFollowUpsStore().insert(
      0,
      FollowUpModel(
        id: 'fu_${DateTime.now().microsecondsSinceEpoch}',
        leadId: updated.id,
        leadName: updated.name,
        companyName: updated.companyName ?? updated.name,
        nextFollowUpAt: nextFollowUpAt,
        employeeName: employeeName,
        clientEmail: updated.email,
        clientPhone: updated.phone,
        scheduledAt: DateTime.now(),
        status: isReschedule ? 'Rescheduled' : 'Scheduled',
        isMine: true,
        remarks: cleanNotes ?? updated.notes,
      ),
    );
    return updated;
  }

  Future<CardScanResult> scanBusinessCard({
    required Uint8List imageBytes,
    String filename = 'business_card.jpg',
  }) {
    return apiClient.scanBusinessCard(
      imageBytes: imageBytes,
      filename: filename,
    );
  }

  Future<void> deleteLeads(List<String> ids) async {
    if (apiClient.hasTokens) {
      for (final id in ids) {
        await apiClient.deleteLead(id);
      }
      return;
    }
    final store = _ensureLeadsStore();
    final idSet = ids.toSet();
    store.removeWhere((e) => idSet.contains(e.id));
  }

  final List<LeadFormFieldModel> _leadFormFieldsStore = [];

  Future<List<LeadFormFieldModel>> fetchLeadFormFields() async {
    if (apiClient.hasTokens) {
      final items = await apiClient.fetchCustomFields();
      return items.map(LeadFormFieldModel.fromJson).toList();
    }
    return List<LeadFormFieldModel>.unmodifiable(_leadFormFieldsStore);
  }

  Future<LeadFormFieldModel?> fetchLeadFormFieldById(String id) async {
    if (apiClient.hasTokens) {
      final json = await apiClient.fetchCustomField(id);
      return LeadFormFieldModel.fromJson(json);
    }
    for (final field in _leadFormFieldsStore) {
      if (field.id == id) return field;
    }
    return null;
  }

  static String _toFieldKey(String label) {
    final normalized = label
        .trim()
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9]+'), '_')
        .replaceAll(RegExp(r'^_+|_+$'), '');
    return normalized.isEmpty ? 'field' : normalized;
  }

  static String _toApiFieldType(LeadFieldAnswerType answerType) {
    return switch (answerType) {
      LeadFieldAnswerType.longText => 'long_text',
      _ => answerType.name,
    };
  }

  Future<LeadFormFieldModel> createLeadFormField({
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
    final cleanGroup = groupName?.trim();
    if (apiClient.hasTokens) {
      final resolvedKey = (fieldKey != null && fieldKey.trim().isNotEmpty)
          ? fieldKey.trim()
          : _toFieldKey(name);
      final json = await apiClient.createCustomField(
        fieldKey: resolvedKey,
        fieldLabel: name,
        fieldType: _toApiFieldType(answerType),
        isRequired: isRequired,
        isActive: showOnLeadForm,
        sortOrder: sortOrder,
        sectionName: cleanGroup,
        options: options
            .map((o) => {'label': o.label, 'value': o.value})
            .toList(),
        clientId: clientId,
      );
      return LeadFormFieldModel.fromJson(json);
    }

    final created = LeadFormFieldModel(
      id: 'fld_${DateTime.now().microsecondsSinceEpoch}',
      name: name.trim(),
      groupName: (cleanGroup == null || cleanGroup.isEmpty) ? null : cleanGroup,
      answerType: answerType,
      isRequired: isRequired,
      showOnLeadForm: showOnLeadForm,
      createdAt: DateTime.now(),
      fieldKey: (fieldKey != null && fieldKey.trim().isNotEmpty)
          ? fieldKey.trim()
          : _toFieldKey(name),
      sortOrder: sortOrder,
      options: List<CustomFieldOption>.unmodifiable(options),
      clientId: clientId,
    );
    _leadFormFieldsStore.add(created);
    return created;
  }

  Future<LeadFormFieldModel> updateLeadFormField(
    LeadFormFieldModel field,
  ) async {
    if (apiClient.hasTokens) {
      final payload = <String, dynamic>{
        'field_label': field.name.trim(),
        'field_type': _toApiFieldType(field.answerType),
        'section_name': field.normalizedGroupName,
        'is_required': field.isRequired,
        'is_active': field.showOnLeadForm,
        'sort_order': field.sortOrder,
        if (field.answerType == LeadFieldAnswerType.select)
          'options': field.options.map((o) => o.toJson()).toList(),
      };
      final json = await apiClient.updateCustomField(field.id, fields: payload);
      return json.isEmpty ? field : LeadFormFieldModel.fromJson(json);
    }
    final index = _leadFormFieldsStore.indexWhere((f) => f.id == field.id);
    if (index != -1) {
      _leadFormFieldsStore[index] = field;
    }
    return field;
  }

  Future<LeadFormFieldModel> updateLeadFormFieldStatus({
    required LeadFormFieldModel field,
    required bool isActive,
    bool isArchived = false,
  }) async {
    if (apiClient.hasTokens) {
      final json = await apiClient.updateCustomFieldStatus(
        field.id,
        isActive: isActive,
        isArchived: isArchived,
      );
      if (json.isNotEmpty) {
        return LeadFormFieldModel.fromJson(json);
      }
      return field.copyWith(
        showOnLeadForm: isActive && !isArchived,
        isArchived: isArchived,
      );
    }
    final updated = field.copyWith(
      showOnLeadForm: isActive && !isArchived,
      isArchived: isArchived,
    );
    final index = _leadFormFieldsStore.indexWhere((f) => f.id == field.id);
    if (index != -1) {
      _leadFormFieldsStore[index] = updated;
    }
    return updated;
  }

  Future<LeadFormFieldModel?> deleteLeadFormField(String id) async {
    if (apiClient.hasTokens) {
      final archivedJson = await apiClient.deleteCustomField(id);
      return archivedJson == null
          ? null
          : LeadFormFieldModel.fromJson(archivedJson);
    }
    _leadFormFieldsStore.removeWhere((f) => f.id == id);
    return null;
  }

  List<FollowUpModel>? _followUpsStore;

  List<FollowUpModel> _ensureFollowUpsStore() {
    if (_followUpsStore != null) return _followUpsStore!;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    _followUpsStore = [
      FollowUpModel(
        id: 'fu_201',
        leadId: 'ld_101',
        leadName: 'Aravind',
        companyName: 'PortZo Cargo Pvt Ltd',
        nextFollowUpAt: today.add(const Duration(days: 2, hours: 11)),
        employeeName: 'Win Web',
        clientEmail: 'aravind@portzocargo.com',
        clientPhone: '+91 98401 11223',
        scheduledAt: today.add(const Duration(hours: 16)),
        status: 'Pending',
        isMine: true,
        remarks: 'Send revised sea freight quotation before 5 PM.',
        enquiry: 'Sea Freight (FCL)',
        port: 'Chennai -> Singapore',
        creditPeriod: '30 Days',
      ),
      FollowUpModel(
        id: 'fu_202',
        leadId: 'ld_102',
        leadName: 'Meena',
        companyName: 'Global Trade Line',
        nextFollowUpAt: today.add(const Duration(days: 1, hours: 11)),
        employeeName: 'Win Web',
        clientEmail: 'meena@globaltrade.in',
        clientPhone: '+91 98402 33445',
        scheduledAt: today.subtract(const Duration(days: 1, hours: -11)),
        status: 'Completed',
        isMine: true,
        remarks: 'Intro call completed; client asked for air cargo rates.',
        enquiry: 'Air Cargo',
        port: 'Chennai -> Dubai',
        creditPeriod: '15 Days',
      ),
      FollowUpModel(
        id: 'fu_203',
        leadId: 'ld_105',
        leadName: 'Lakshmi',
        companyName: 'South Coast Shipping',
        nextFollowUpAt: today.subtract(const Duration(days: 1)),
        employeeName: 'Meena Devi',
        clientEmail: 'lakshmi@southcoast.in',
        clientPhone: '+91 94441 99001',
        scheduledAt: today.subtract(const Duration(days: 2, hours: -15)),
        status: 'Pending',
        isMine: false,
        remarks: 'Shared warehouse tariff PDF on WhatsApp.',
        enquiry: 'Warehousing',
        port: 'Coimbatore -> Cochin',
        creditPeriod: 'Advance',
      ),
      FollowUpModel(
        id: 'fu_204',
        leadId: 'ld_103',
        leadName: 'Karthik',
        companyName: 'Apex Freight Co',
        nextFollowUpAt: today.add(const Duration(days: 1, hours: 14)),
        employeeName: 'Priya S',
        clientEmail: 'karthik@apexfreight.com',
        clientPhone: '+91 98840 55667',
        scheduledAt: today.add(const Duration(hours: 14)),
        status: 'Scheduled',
        isMine: false,
        remarks: 'Team demo on customs clearance workflow.',
        enquiry: 'Customs Clearance',
        port: 'Chennai -> Colombo',
        creditPeriod: '30 Days',
      ),
      FollowUpModel(
        id: 'fu_205',
        leadId: 'ld_104',
        leadName: 'Suresh',
        companyName: 'Oceanic Movers',
        nextFollowUpAt: today.add(const Duration(days: 5)),
        employeeName: 'Arun Kumar',
        clientEmail: 'suresh@oceanicmovers.com',
        clientPhone: '+91 97901 77889',
        scheduledAt: today.subtract(const Duration(days: 1, hours: -17)),
        status: 'Completed',
        isMine: false,
        remarks: 'Deal signed for 4 containers/month.',
        enquiry: 'Sea Freight (LCL)',
        port: 'Tuticorin -> Rotterdam',
        creditPeriod: '45 Days',
      ),
      FollowUpModel(
        id: 'fu_206',
        leadId: 'ld_106',
        leadName: 'Vikram',
        companyName: 'Horizon Supply Chain',
        nextFollowUpAt: today.add(const Duration(days: 4, hours: 10)),
        employeeName: 'Priya S',
        clientEmail: 'vikram@horizonsupply.com',
        clientPhone: '+91 99400 22334',
        scheduledAt: today.add(const Duration(days: 2, hours: 10)),
        status: 'Pending',
        isMine: false,
        remarks: 'Confirm quarterly logistics SLA terms.',
        enquiry: 'Breakbulk Cargo',
        port: 'Bengaluru -> Mumbai',
        creditPeriod: '30 Days',
      ),
    ];
    return _followUpsStore!;
  }

  Future<List<LeadFollowUpEntry>> fetchLeadFollowUps(String leadId) async {
    if (apiClient.hasTokens) {
      final items = await apiClient.fetchLeadFollowUps(leadId);
      return items.map(LeadFollowUpEntry.fromJson).toList();
    }
    for (final lead in _ensureLeadsStore()) {
      if (lead.id == leadId) return lead.followups;
    }
    return const [];
  }

  Future<List<FollowUpModel>> fetchFollowUps() async {
    return List<FollowUpModel>.unmodifiable(_ensureFollowUpsStore());
  }

  Future<FollowUpModel> sendFollowUpReminder(
    FollowUpModel followUp, {
    String? customMessage,
  }) async {
    final store = _ensureFollowUpsStore();
    final index = store.indexWhere((f) => f.id == followUp.id);
    final updated = followUp.copyWith(
      reminderSentAt: DateTime.now(),
      reminderCount: followUp.reminderCount + 1,
    );
    if (index != -1) {
      store[index] = updated;
    }

    final noteText = (customMessage ?? '').trim();
    final body = noteText.isNotEmpty
        ? 'Reminder sent to ${updated.employeeName} for ${updated.companyName} (${updated.leadName}): $noteText'
        : 'Reminder sent to ${updated.employeeName} for ${updated.companyName} (${updated.leadName}) — Status: ${updated.status}.';

    _ensureNotificationsStore().insert(
      0,
      NotificationItem(
        id: 'notif_${DateTime.now().microsecondsSinceEpoch}',
        title: 'Follow-Up Reminder Sent to ${updated.employeeName}',
        body: body,
        createdAt: DateTime.now(),
        category: NotificationCategory.team,
      ),
    );
    return updated;
  }

  Future<int> sendBulkFollowUpReminders(List<FollowUpModel> items) async {
    var sent = 0;
    for (final item in items) {
      if (!item.isCompleted) {
        await sendFollowUpReminder(item);
        sent++;
      }
    }
    return sent;
  }

  /// Transfers all leads and follow-ups assigned to [fromEmployeeName]
  /// over to [toEmployeeName] when an employee is deactivated or tasks are shared.
  Future<({int leadsUpdated, int followUpsUpdated})> reassignEmployeeTasks({
    required String fromEmployeeName,
    required String toEmployeeName,
    bool toIsCurrentUser = false,
  }) async {
    final fromNorm = fromEmployeeName.trim().toLowerCase();
    final targetName = toEmployeeName.trim();
    var leadsUpdated = 0;
    var followUpsUpdated = 0;

    final leads = _ensureLeadsStore();
    for (var i = 0; i < leads.length; i++) {
      final assigned = (leads[i].assignedTo ?? '').trim().toLowerCase();
      if (assigned == fromNorm) {
        leads[i] = leads[i].copyWith(assignedTo: targetName);
        leadsUpdated++;
      }
    }

    final followUps = _ensureFollowUpsStore();
    for (var i = 0; i < followUps.length; i++) {
      final owner = followUps[i].employeeName.trim().toLowerCase();
      if (owner == fromNorm) {
        followUps[i] = followUps[i].copyWith(
          employeeName: targetName,
          isMine: toIsCurrentUser,
        );
        followUpsUpdated++;
      }
    }

    return (leadsUpdated: leadsUpdated, followUpsUpdated: followUpsUpdated);
  }

  Future<DashboardSummary> fetchDashboardSummary() async {
    if (apiClient.hasTokens) {
      final json = await apiClient.fetchDashboardStats();
      return DashboardSummary.fromStatsJson(json);
    }
    return const DashboardSummary(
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
  }

  List<NotificationItem>? _notificationsStore;

  List<NotificationItem> _ensureNotificationsStore() {
    if (_notificationsStore != null) return _notificationsStore!;
    final now = DateTime.now();
    _notificationsStore = [
      NotificationItem(
        id: 'notif_1',
        title: '2 New Leads Added Today',
        body: 'Aravind Logistics and Meena Exports were added to your pipeline.',
        createdAt: now.subtract(const Duration(minutes: 12)),
        category: NotificationCategory.lead,
      ),
      NotificationItem(
        id: 'notif_2',
        title: 'Today Follow-Up Reminder',
        body: 'Aravind Logistics follow-up is scheduled for 4:00 PM today.',
        createdAt: now.subtract(const Duration(hours: 2)),
        category: NotificationCategory.followup,
      ),
    ];
    return _notificationsStore!;
  }

  Future<List<NotificationItem>> fetchNotifications() async {
    return List<NotificationItem>.unmodifiable(_ensureNotificationsStore());
  }
}
