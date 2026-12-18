/// Lead model supporting full CRM capture, lead level, remarks, and follow-up details.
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

  /// Dynamic form field values keyed by [LeadFormFieldModel.id].
  final Map<String, String> customFieldValues;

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
    }
    return LeadModel(
      id: (json['id'] ?? '').toString(),
      companyName:
          (json['company_name'] ?? json['companyName'])?.toString(),
      name: (json['contact_name'] ?? json['name'] ?? '').toString(),
      email: json['email']?.toString(),
      phone: (json['phone'] ?? '').toString(),
      address: json['address']?.toString(),
      notes: (json['remarks'] ?? json['notes'])?.toString(),
      leadLevel:
          (json['lead_level'] ?? json['leadLevel'] ?? 'Medium').toString(),
      status: (json['status'] ?? 'New').toString(),
      source: (json['source'] ?? 'Manual').toString(),
      assignedTo:
          (json['assigned_to'] ?? json['assignedTo'])?.toString(),
      createdAt: DateTime.tryParse(
            (json['created_at'] ?? json['createdAt'] ?? '').toString(),
          ) ??
          DateTime.now(),
      nextFollowUpAt: DateTime.tryParse(
        (json['next_follow_up_at'] ?? json['nextFollowUpAt'] ?? '').toString(),
      ),
      followUpNotes:
          (json['follow_up_notes'] ?? json['followUpNotes'])?.toString(),
      customFieldValues: parsedCustom,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'company_name': companyName,
      'contact_name': name,
      'email': email,
      'phone': phone,
      'address': address,
      'remarks': notes,
      'lead_level': leadLevel,
      'status': status,
      'source': source,
      'assigned_to': assignedTo,
      'created_at': createdAt.toIso8601String(),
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
    );
  }
}
