/// Option item for `select` type custom fields returned by `/custom-fields/`.
class CustomFieldOption {
  const CustomFieldOption({
    required this.label,
    required this.value,
  });

  final String label;
  final String value;

  factory CustomFieldOption.fromJson(Map<String, dynamic> json) {
    final val = (json['value'] ?? '').toString();
    final lbl = (json['label'] ?? val).toString();
    return CustomFieldOption(label: lbl, value: val);
  }

  Map<String, dynamic> toJson() => {'label': label, 'value': value};
}

/// Supported answer input types for dynamic Lead Form fields.
enum LeadFieldAnswerType {
  text(label: 'Text', hint: 'Short text answer'),
  number(label: 'Number', hint: 'Numeric value'),
  longText(label: 'Long text', hint: 'Multi-line text'),
  email(label: 'Email', hint: 'Email address'),
  phone(label: 'Phone', hint: 'Phone number'),
  date(label: 'Date', hint: 'Calendar date'),
  select(label: 'Select', hint: 'Dropdown selection');

  const LeadFieldAnswerType({
    required this.label,
    required this.hint,
  });

  final String label;
  final String hint;

  static LeadFieldAnswerType fromKey(String? raw) {
    final normalized = (raw ?? '').trim().toLowerCase();
    if (normalized == 'long_text' || normalized == 'textarea') {
      return LeadFieldAnswerType.longText;
    }
    if (normalized == 'dropdown' || normalized == 'choice') {
      return LeadFieldAnswerType.select;
    }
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
/// Supports both local fields and `GET /custom-fields/` API response objects.
class LeadFormFieldModel {
  const LeadFormFieldModel({
    required this.id,
    required this.name,
    required this.answerType,
    required this.createdAt,
    this.groupName,
    this.isRequired = false,
    this.showOnLeadForm = true,
    this.fieldKey,
    this.entityType = 'lead',
    this.clientId,
    this.placeholder,
    this.helpText,
    this.options = const [],
    this.validationRules = const {},
    this.defaultValue,
    this.isArchived = false,
    this.sortOrder = 0,
    this.updatedAt,
  });

  final String id;
  final String name;
  final String? groupName;
  final LeadFieldAnswerType answerType;
  final bool isRequired;
  final bool showOnLeadForm;
  final DateTime createdAt;
  final String? fieldKey;
  final String entityType;
  final int? clientId;
  final String? placeholder;
  final String? helpText;
  final List<CustomFieldOption> options;
  final Map<String, dynamic> validationRules;
  final dynamic defaultValue;
  final bool isArchived;
  final int sortOrder;
  final DateTime? updatedAt;

  String get normalizedGroupName => (groupName ?? '').trim();

  factory LeadFormFieldModel.fromJson(Map<String, dynamic> json) {
    final rawSection = (json['section_name'] ??
            json['group_name'] ??
            json['groupName'] ??
            '')
        .toString()
        .trim();
    final rawOptions = json['options'];
    final options = rawOptions is List
        ? rawOptions
            .whereType<Map>()
            .map((e) => CustomFieldOption.fromJson(Map<String, dynamic>.from(e)))
            .toList()
        : const <CustomFieldOption>[];
    final rawValidation = json['validation_rules'];
    final validationRules = rawValidation is Map
        ? Map<String, dynamic>.from(rawValidation)
        : const <String, dynamic>{};
    final isArchived = json['is_archived'] == true;
    final isActive = json.containsKey('is_active')
        ? json['is_active'] == true
        : (json['show_on_lead_form'] ?? json['showOnLeadForm'] ?? true) == true;
    final rawClientId = json['client_id'];
    final clientId = rawClientId is int
        ? rawClientId
        : (rawClientId != null ? int.tryParse(rawClientId.toString()) : null);
    final rawSortOrder = json['sort_order'];
    final sortOrder = rawSortOrder is int
        ? rawSortOrder
        : (rawSortOrder != null ? int.tryParse(rawSortOrder.toString()) ?? 0 : 0);

    return LeadFormFieldModel(
      id: (json['id'] ?? '').toString(),
      name: (json['field_label'] ?? json['field_name'] ?? json['name'] ?? '')
          .toString(),
      groupName: rawSection.isEmpty ? null : rawSection,
      answerType: LeadFieldAnswerType.fromKey(
        (json['field_type'] ?? json['answer_type'] ?? json['answerType'])
            ?.toString(),
      ),
      isRequired: json['is_required'] == true || json['isRequired'] == true,
      showOnLeadForm: isActive && !isArchived,
      createdAt: DateTime.tryParse(
            (json['created_at'] ?? json['createdAt'] ?? '').toString(),
          ) ??
          DateTime.now(),
      fieldKey: json['field_key']?.toString(),
      entityType: (json['entity_type'] ?? 'lead').toString(),
      clientId: clientId,
      placeholder: json['placeholder']?.toString(),
      helpText: json['help_text']?.toString(),
      options: List<CustomFieldOption>.unmodifiable(options),
      validationRules: Map<String, dynamic>.unmodifiable(validationRules),
      defaultValue: json['default_value'],
      isArchived: isArchived,
      sortOrder: sortOrder,
      updatedAt: DateTime.tryParse((json['updated_at'] ?? '').toString()),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'field_name': name,
      'field_label': name,
      'field_key': fieldKey,
      'entity_type': entityType,
      'client_id': clientId,
      'section_name': groupName ?? '',
      'group_name': groupName,
      'field_type': answerType.name,
      'answer_type': answerType.name,
      'placeholder': placeholder ?? '',
      'help_text': helpText ?? '',
      'options': options.map((o) => o.toJson()).toList(),
      'validation_rules': validationRules,
      'default_value': defaultValue,
      'is_required': isRequired,
      'is_active': showOnLeadForm,
      'is_archived': isArchived,
      'show_on_lead_form': showOnLeadForm,
      'sort_order': sortOrder,
      'created_at': createdAt.toIso8601String(),
      if (updatedAt != null) 'updated_at': updatedAt!.toIso8601String(),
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
    String? fieldKey,
    String? entityType,
    int? clientId,
    String? placeholder,
    String? helpText,
    List<CustomFieldOption>? options,
    Map<String, dynamic>? validationRules,
    dynamic defaultValue,
    bool? isArchived,
    int? sortOrder,
    DateTime? updatedAt,
  }) {
    return LeadFormFieldModel(
      id: id ?? this.id,
      name: name ?? this.name,
      groupName: clearGroupName ? null : (groupName ?? this.groupName),
      answerType: answerType ?? this.answerType,
      isRequired: isRequired ?? this.isRequired,
      showOnLeadForm: showOnLeadForm ?? this.showOnLeadForm,
      createdAt: createdAt ?? this.createdAt,
      fieldKey: fieldKey ?? this.fieldKey,
      entityType: entityType ?? this.entityType,
      clientId: clientId ?? this.clientId,
      placeholder: placeholder ?? this.placeholder,
      helpText: helpText ?? this.helpText,
      options: options ?? this.options,
      validationRules: validationRules ?? this.validationRules,
      defaultValue: defaultValue ?? this.defaultValue,
      isArchived: isArchived ?? this.isArchived,
      sortOrder: sortOrder ?? this.sortOrder,
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}
