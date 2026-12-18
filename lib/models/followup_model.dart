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
    this.reminderSentAt,
    this.reminderCount = 0,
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
  final DateTime? reminderSentAt;
  final int reminderCount;

  bool get isCompleted => status.trim().toLowerCase() == 'completed';

  bool get isOverdue {
    if (isCompleted) return false;
    final target = nextFollowUpAt ?? scheduledAt;
    final now = DateTime.now();
    final todayStart = DateTime(now.year, now.month, now.day);
    return target.isBefore(todayStart);
  }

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
      reminderSentAt: DateTime.tryParse(
        (json['reminder_sent_at'] ?? json['reminderSentAt'] ?? '').toString(),
      ),
      reminderCount: (json['reminder_count'] ?? json['reminderCount'] ?? 0) is int
          ? (json['reminder_count'] ?? json['reminderCount'] ?? 0) as int
          : int.tryParse(
                (json['reminder_count'] ?? json['reminderCount'] ?? '0')
                    .toString(),
              ) ??
              0,
    );
  }

  FollowUpModel copyWith({
    String? id,
    String? leadId,
    String? leadName,
    String? companyName,
    DateTime? nextFollowUpAt,
    String? employeeName,
    String? clientEmail,
    String? clientPhone,
    DateTime? scheduledAt,
    String? status,
    bool? isMine,
    String? remarks,
    String? enquiry,
    String? port,
    String? creditPeriod,
    DateTime? reminderSentAt,
    int? reminderCount,
  }) {
    return FollowUpModel(
      id: id ?? this.id,
      leadId: leadId ?? this.leadId,
      leadName: leadName ?? this.leadName,
      companyName: companyName ?? this.companyName,
      nextFollowUpAt: nextFollowUpAt ?? this.nextFollowUpAt,
      employeeName: employeeName ?? this.employeeName,
      clientEmail: clientEmail ?? this.clientEmail,
      clientPhone: clientPhone ?? this.clientPhone,
      scheduledAt: scheduledAt ?? this.scheduledAt,
      status: status ?? this.status,
      isMine: isMine ?? this.isMine,
      remarks: remarks ?? this.remarks,
      enquiry: enquiry ?? this.enquiry,
      port: port ?? this.port,
      creditPeriod: creditPeriod ?? this.creditPeriod,
      reminderSentAt: reminderSentAt ?? this.reminderSentAt,
      reminderCount: reminderCount ?? this.reminderCount,
    );
  }
}
