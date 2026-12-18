/// Supported answer input types for dynamic Lead Form fields.
enum LeadFieldAnswerType {
  text(label: 'Text', hint: 'Short text answer'),
  number(label: 'Number', hint: 'Numeric value'),
  longText(label: 'Long text', hint: 'Multi-line text'),
  email(label: 'Email', hint: 'Email address'),
  phone(label: 'Phone', hint: 'Phone number'),
  date(label: 'Date', hint: 'Calendar date');

  const LeadFieldAnswerType({
    required this.label,
    required this.hint,
  });

  final String label;
  final String hint;

  static LeadFieldAnswerType fromKey(String? raw) {
    final normalized = (raw ?? '').trim().toLowerCase();
    for (final value in LeadFieldAnswerType.values) {
      if (value.name.toLowerCase() == normalized ||
          value.label.toLowerCase() == normalized) {
        return value;
      }
    }
    return LeadFieldAnswerType.text;
  }
}

/// Configuration for a custom field shown on the Lead creation/edit form.
class LeadFormFieldModel {
  const LeadFormFieldModel({
    required this.id,
    required this.name,
    required this.answerType,
    required this.createdAt,
    this.groupName,
    this.isRequired = false,
    this.showOnLeadForm = true,
  });

  final String id;
  final String name;
  final String? groupName;
  final LeadFieldAnswerType answerType;
  final bool isRequired;
  final bool showOnLeadForm;
  final DateTime createdAt;

  String get normalizedGroupName => (groupName ?? '').trim();

  factory LeadFormFieldModel.fromJson(Map<String, dynamic> json) {
    return LeadFormFieldModel(
      id: (json['id'] ?? '').toString(),
      name: (json['field_name'] ?? json['name'] ?? '').toString(),
      groupName: (json['group_name'] ?? json['groupName'])?.toString(),
      answerType: LeadFieldAnswerType.fromKey(
        (json['answer_type'] ?? json['answerType'])?.toString(),
      ),
      isRequired: json['is_required'] == true || json['isRequired'] == true,
      showOnLeadForm:
          json['show_on_lead_form'] ?? json['showOnLeadForm'] ?? true,
      createdAt: DateTime.tryParse(
            (json['created_at'] ?? json['createdAt'] ?? '').toString(),
          ) ??
          DateTime.now(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'field_name': name,
      'group_name': groupName,
      'answer_type': answerType.name,
      'is_required': isRequired,
      'show_on_lead_form': showOnLeadForm,
      'created_at': createdAt.toIso8601String(),
    };
  }

  LeadFormFieldModel copyWith({
    String? id,
    String? name,
    String? groupName,
    bool clearGroupName = false,
    LeadFieldAnswerType? answerType,
    bool? isRequired,
    bool? showOnLeadForm,
    DateTime? createdAt,
  }) {
    return LeadFormFieldModel(
      id: id ?? this.id,
      name: name ?? this.name,
      groupName: clearGroupName ? null : (groupName ?? this.groupName),
      answerType: answerType ?? this.answerType,
      isRequired: isRequired ?? this.isRequired,
      showOnLeadForm: showOnLeadForm ?? this.showOnLeadForm,
      createdAt: createdAt ?? this.createdAt,
    );
  }
}
