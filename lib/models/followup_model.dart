/// Follow-up model matching the Lead Follow-Up List table & backend payload.
class FollowUpModel {
  const FollowUpModel({
    required this.id,
    required this.leadId,
    required this.leadName,
    required this.companyName,
    required this.employeeName,
    required this.scheduledAt,
    required this.status,
    required this.isMine,
    this.nextFollowUpAt,
    this.clientEmail,
    this.clientPhone,
    this.remarks,
    this.enquiry,
    this.port,
    this.creditPeriod,
  });

  final String id;
  final String leadId;

  /// Client Name
  final String leadName;
  final String companyName;
  final DateTime? nextFollowUpAt;

  /// Followed By
  final String employeeName;
  final String? clientEmail;
  final String? clientPhone;

  /// Follow-up Date
  final DateTime scheduledAt;
  final String status;
  final bool isMine;
  final String? remarks;
  final String? enquiry;
  final String? port;
  final String? creditPeriod;

  factory FollowUpModel.fromJson(Map<String, dynamic> json) {
    return FollowUpModel(
      id: (json['id'] ?? '').toString(),
      leadId: (json['lead_id'] ?? json['leadId'] ?? '').toString(),
      leadName: (json['client_name'] ?? json['leadName'] ?? '').toString(),
      companyName:
          (json['company_name'] ?? json['companyName'] ?? '').toString(),
      nextFollowUpAt: DateTime.tryParse(
        (json['next_followup'] ?? json['nextFollowUpAt'] ?? '').toString(),
      ),
      employeeName:
          (json['followed_by'] ?? json['employeeName'] ?? '').toString(),
      clientEmail: (json['client_email'] ?? json['clientEmail'])?.toString(),
      clientPhone: (json['client_phone'] ?? json['clientPhone'])?.toString(),
      scheduledAt: DateTime.tryParse(
            (json['date'] ?? json['scheduledAt'] ?? '').toString(),
          ) ??
          DateTime.now(),
      status: (json['status'] ?? 'Scheduled').toString(),
      isMine: json['is_mine'] == true || json['isMine'] == true,
      remarks: json['remarks']?.toString(),
      enquiry: json['enquiry']?.toString(),
      port: json['port']?.toString(),
      creditPeriod:
          (json['credit_period'] ?? json['creditPeriod'])?.toString(),
    );
  }
}
