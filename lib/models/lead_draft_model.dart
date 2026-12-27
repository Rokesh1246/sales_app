/// Locally saved draft of a Lead form before submitting to `POST /leads/`.
class LeadDraftModel {
  const LeadDraftModel({
    required this.id,
    required this.updatedAt,
    this.companyName = '',
    this.contactName = '',
    this.email = '',
    this.phone = '',
    this.address = '',
    this.locationAddress = '',
    this.latitude = '',
    this.longitude = '',
    this.remarks = '',
    this.followUpNotes = '',
    this.leadLevel = 'Medium',
    this.status = 'New',
    this.nextFollowUpAt,
    this.customFieldValues = const {},
  });

  final String id;
  final DateTime updatedAt;
  final String companyName;
  final String contactName;
  final String email;
  final String phone;
  final String address;
  final String locationAddress;
  final String latitude;
  final String longitude;
  final String remarks;
  final String followUpNotes;
  final String leadLevel;
  final String status;
  final DateTime? nextFollowUpAt;
  final Map<String, String> customFieldValues;

  String get displayTitle {
    if (companyName.trim().isNotEmpty) return companyName.trim();
    if (contactName.trim().isNotEmpty) return contactName.trim();
    if (phone.trim().isNotEmpty) return phone.trim();
    if (email.trim().isNotEmpty) return email.trim();
    return 'Untitled Draft';
  }

  String get subtitle {
    final parts = <String>[
      if (companyName.trim().isNotEmpty && contactName.trim().isNotEmpty)
        contactName.trim(),
      if (phone.trim().isNotEmpty && displayTitle != phone.trim()) phone.trim(),
    ];
    return parts.isNotEmpty ? parts.join(' • ') : 'Tap to continue editing';
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'updated_at': updatedAt.toIso8601String(),
      'company_name': companyName,
      'contact_name': contactName,
      'email': email,
      'phone': phone,
      'address': address,
      'location_address': locationAddress,
      'latitude': latitude,
      'longitude': longitude,
      'remarks': remarks,
      'follow_up_notes': followUpNotes,
      'lead_level': leadLevel,
      'status': status,
      'next_follow_up_at': nextFollowUpAt?.toIso8601String(),
      'custom_field_values': customFieldValues,
    };
  }

  factory LeadDraftModel.fromJson(Map<String, dynamic> json) {
    final rawCustom = json['custom_field_values'];
    final customValues = <String, String>{};
    if (rawCustom is Map) {
      for (final entry in rawCustom.entries) {
        customValues[entry.key.toString()] = entry.value?.toString() ?? '';
      }
    }
    return LeadDraftModel(
      id: (json['id'] ?? '').toString(),
      updatedAt:
          DateTime.tryParse((json['updated_at'] ?? '').toString()) ??
              DateTime.now(),
      companyName: (json['company_name'] ?? '').toString(),
      contactName: (json['contact_name'] ?? '').toString(),
      email: (json['email'] ?? '').toString(),
      phone: (json['phone'] ?? '').toString(),
      address: (json['address'] ?? '').toString(),
      locationAddress: (json['location_address'] ?? '').toString(),
      latitude: (json['latitude'] ?? '').toString(),
      longitude: (json['longitude'] ?? '').toString(),
      remarks: (json['remarks'] ?? '').toString(),
      followUpNotes: (json['follow_up_notes'] ?? '').toString(),
      leadLevel: (json['lead_level'] ?? 'Medium').toString(),
      status: (json['status'] ?? 'New').toString(),
      nextFollowUpAt:
          DateTime.tryParse((json['next_follow_up_at'] ?? '').toString()),
      customFieldValues: Map<String, String>.unmodifiable(customValues),
    );
  }
}
