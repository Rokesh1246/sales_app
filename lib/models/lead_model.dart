/// Embedded follow-up entry returned inside `GET /leads/{id}/` (`followups` array).
class LeadFollowUpEntry {
  const LeadFollowUpEntry({
    required this.id,
    required this.leadId,
    required this.followupType,
    required this.subject,
    required this.status,
    this.remarks,
    this.outcome,
    this.followupDate,
    this.completedAt,
    this.nextFollowupDate,
    this.sendParentEmails = false,
    this.latitude,
    this.longitude,
    this.locationAddress,
    this.createdByEmail,
    this.createdAt,
    this.updatedAt,
  });

  final String id;
  final String leadId;
  final String followupType;
  final String subject;
  final String status;
  final String? remarks;
  final String? outcome;
  final DateTime? followupDate;
  final DateTime? completedAt;
  final DateTime? nextFollowupDate;
  final bool sendParentEmails;
  final double? latitude;
  final double? longitude;
  final String? locationAddress;
  final String? createdByEmail;
  final DateTime? createdAt;
  final DateTime? updatedAt;

  factory LeadFollowUpEntry.fromJson(Map<String, dynamic> json) {
    final rawRemarks = json['remarks']?.toString().trim();
    final rawOutcome = json['outcome']?.toString().trim();
    final rawLoc = json['location_address']?.toString().trim();
    final rawEmail = json['created_by_email']?.toString().trim();
    return LeadFollowUpEntry(
      id: (json['id'] ?? '').toString(),
      leadId: (json['lead_id'] ?? '').toString(),
      followupType: (json['followup_type'] ?? 'call').toString(),
      subject: (json['subject'] ?? '').toString(),
      status: (json['status'] ?? 'pending').toString(),
      remarks: (rawRemarks == null || rawRemarks.isEmpty) ? null : rawRemarks,
      outcome: (rawOutcome == null || rawOutcome.isEmpty) ? null : rawOutcome,
      followupDate: DateTime.tryParse((json['followup_date'] ?? '').toString()),
      completedAt: DateTime.tryParse((json['completed_at'] ?? '').toString()),
      nextFollowupDate:
          DateTime.tryParse((json['next_followup_date'] ?? '').toString()),
      sendParentEmails: json['send_parent_emails'] == true,
      latitude: LeadModel._parseDouble(json['latitude']),
      longitude: LeadModel._parseDouble(json['longitude']),
      locationAddress: (rawLoc == null || rawLoc.isEmpty) ? null : rawLoc,
      createdByEmail: (rawEmail == null || rawEmail.isEmpty) ? null : rawEmail,
      createdAt: DateTime.tryParse((json['created_at'] ?? '').toString()),
      updatedAt: DateTime.tryParse((json['updated_at'] ?? '').toString()),
    );
  }
}

/// Lead model supporting full CRM capture, lead level, remarks,
/// follow-up details, geolocation, and `GET /leads/` API response objects.
class LeadModel {
  const LeadModel({
    required this.id,
    required this.name,
    required this.phone,
    required this.status,
    required this.source,
    required this.createdAt,
    this.leadLevel = 'Medium',
    this.companyName,
    this.email,
    this.address,
    this.assignedTo,
    this.nextFollowUpAt,
    this.followUpNotes,
    this.notes,
    this.customFieldValues = const {},
    this.clientId,
    this.userId,
    this.latitude,
    this.longitude,
    this.locationAddress,
    this.updatedAt,
    this.followups = const [],
  });

  final String id;

  /// Contact person name.
  final String name;
  final String phone;
  final String status;
  final String source;
  final DateTime createdAt;

  /// Priority level: 'High', 'Medium', or 'Low'.
  final String leadLevel;
  final String? companyName;
  final String? email;
  final String? address;
  final String? assignedTo;
  final DateTime? nextFollowUpAt;
  final String? followUpNotes;

  /// Last remark / general notes entered for this lead.
  final String? notes;

  /// Dynamic form field values keyed by [LeadFormFieldModel.id] or `field_key`.
  final Map<String, String> customFieldValues;

  final int? clientId;
  final int? userId;
  final double? latitude;
  final double? longitude;
  final String? locationAddress;
  final DateTime? updatedAt;
  final List<LeadFollowUpEntry> followups;

  static int? _parseInt(dynamic raw) {
    if (raw == null) return null;
    if (raw is int) return raw;
    return int.tryParse(raw.toString());
  }

  static double? _parseDouble(dynamic raw) {
    if (raw == null) return null;
    if (raw is num) return raw.toDouble();
    final str = raw.toString().trim();
    if (str.isEmpty) return null;
    return double.tryParse(str);
  }

  static String _normalizeStatus(String raw) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return 'New';
    final lower = trimmed.toLowerCase();
    return switch (lower) {
      'new' => 'New',
      'contacted' => 'Contacted',
      'qualified' => 'Qualified',
      'won' => 'Won',
      'lost' => 'Lost',
      _ => trimmed,
    };
  }

  factory LeadModel.fromJson(Map<String, dynamic> json) {
    final rawCustom = json['custom_fields'] ?? json['customFieldValues'];
    final parsedCustom = <String, String>{};
    if (rawCustom is Map) {
      for (final entry in rawCustom.entries) {
        final value = entry.value?.toString() ?? '';
        if (value.isNotEmpty) {
          parsedCustom[entry.key.toString()] = value;
        }
      }
    } else if (rawCustom is List) {
      for (final item in rawCustom) {
        if (item is Map) {
          final key =
              (item['field_key'] ?? item['field_label'] ?? item['id'] ?? '')
                  .toString()
                  .trim();
          final value = (item['value'] ?? '').toString();
          if (key.isNotEmpty && value.isNotEmpty) {
            parsedCustom[key] = value;
          }
        }
      }
    }
    final rawEmail = (json['customer_email'] ?? json['email'])?.toString().trim();
    final rawAddress = json['address']?.toString().trim();
    final rawLocAddress = json['location_address']?.toString().trim();
    final rawNotes = (json['remarks'] ?? json['notes'])?.toString().trim();

    final rawAssigned = json['assigned_to'] ?? json['assignedTo'];
    String? assignedTo;
    if (rawAssigned is Map) {
      assignedTo =
          (rawAssigned['name'] ?? rawAssigned['email'] ?? rawAssigned['id'])
              ?.toString();
    } else if (rawAssigned != null && rawAssigned.toString().isNotEmpty) {
      assignedTo = rawAssigned.toString();
    }

    final rawFollowups = json['followups'];
    final followups = rawFollowups is List
        ? rawFollowups
            .whereType<Map>()
            .map((e) => LeadFollowUpEntry.fromJson(Map<String, dynamic>.from(e)))
            .toList()
        : const <LeadFollowUpEntry>[];

    return LeadModel(
      id: (json['id'] ?? '').toString(),
      companyName:
          (json['company_name'] ?? json['companyName'] ?? json['company'])
              ?.toString(),
      name: (json['contact_name'] ??
              json['name'] ??
              json['client_name'] ??
              json['full_name'] ??
              '')
          .toString(),
      email: (rawEmail == null || rawEmail.isEmpty) ? null : rawEmail,
      phone: (json['phone'] ?? json['mobile'] ?? json['phone_number'] ?? '')
          .toString(),
      address: (rawAddress == null || rawAddress.isEmpty) ? null : rawAddress,
      notes: (rawNotes == null || rawNotes.isEmpty) ? null : rawNotes,
      leadLevel: _normalizeLabel(
        (json['lead_level'] ?? json['leadLevel'] ?? 'Medium').toString(),
        fallback: 'Medium',
      ),
      status: _normalizeStatus((json['status'] ?? 'New').toString()),
      source: (json['source'] ?? 'Manual').toString(),
      assignedTo: assignedTo,
      createdAt: DateTime.tryParse(
            (json['created_at'] ?? json['createdAt'] ?? '').toString(),
          ) ??
          DateTime.now(),
      nextFollowUpAt: DateTime.tryParse(
        (json['next_follow_up_at'] ??
                json['nextFollowUpAt'] ??
                json['next_followup'] ??
                '')
            .toString(),
      ),
      followUpNotes:
          (json['follow_up_notes'] ?? json['followUpNotes'])?.toString(),
      customFieldValues: parsedCustom,
      clientId: _parseInt(json['client_id']),
      userId: _parseInt(json['user_id']),
      latitude: _parseDouble(json['latitude']),
      longitude: _parseDouble(json['longitude']),
      locationAddress: (rawLocAddress == null || rawLocAddress.isEmpty)
          ? null
          : rawLocAddress,
      updatedAt: DateTime.tryParse((json['updated_at'] ?? '').toString()),
      followups: List<LeadFollowUpEntry>.unmodifiable(followups),
    );
  }

  static String _normalizeLabel(String raw, {required String fallback}) {
    final trimmed = raw.trim();
    if (trimmed.isEmpty) return fallback;
    return '${trimmed[0].toUpperCase()}${trimmed.substring(1).toLowerCase()}';
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'company_name': companyName,
      'contact_name': name,
      'name': name,
      'customer_email': email,
      'email': email,
      'phone': phone,
      'address': address,
      'latitude': latitude,
      'longitude': longitude,
      'location_address': locationAddress,
      'remarks': notes,
      'lead_level': leadLevel,
      'status': status,
      'source': source,
      'assigned_to': assignedTo,
      'client_id': clientId,
      'user_id': userId,
      'created_at': createdAt.toIso8601String(),
      if (updatedAt != null) 'updated_at': updatedAt!.toIso8601String(),
      'next_follow_up_at': nextFollowUpAt?.toIso8601String(),
      'follow_up_notes': followUpNotes,
      'custom_fields': customFieldValues,
    };
  }

  LeadModel copyWith({
    String? id,
    String? name,
    String? phone,
    String? status,
    String? source,
    DateTime? createdAt,
    String? leadLevel,
    String? companyName,
    String? email,
    String? address,
    String? assignedTo,
    DateTime? nextFollowUpAt,
    bool clearNextFollowUpAt = false,
    String? followUpNotes,
    String? notes,
    Map<String, String>? customFieldValues,
    int? clientId,
    int? userId,
    double? latitude,
    double? longitude,
    String? locationAddress,
    DateTime? updatedAt,
    List<LeadFollowUpEntry>? followups,
  }) {
    return LeadModel(
      id: id ?? this.id,
      name: name ?? this.name,
      phone: phone ?? this.phone,
      status: status ?? this.status,
      source: source ?? this.source,
      createdAt: createdAt ?? this.createdAt,
      leadLevel: leadLevel ?? this.leadLevel,
      companyName: companyName ?? this.companyName,
      email: email ?? this.email,
      address: address ?? this.address,
      assignedTo: assignedTo ?? this.assignedTo,
      nextFollowUpAt:
          clearNextFollowUpAt ? null : (nextFollowUpAt ?? this.nextFollowUpAt),
      followUpNotes: followUpNotes ?? this.followUpNotes,
      notes: notes ?? this.notes,
      customFieldValues: customFieldValues ?? this.customFieldValues,
      clientId: clientId ?? this.clientId,
      userId: userId ?? this.userId,
      latitude: latitude ?? this.latitude,
      longitude: longitude ?? this.longitude,
      locationAddress: locationAddress ?? this.locationAddress,
      updatedAt: updatedAt ?? this.updatedAt,
      followups: followups ?? this.followups,
    );
  }
}
