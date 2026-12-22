/// Child entry returned by `GET /list-mappings/{parentId}/` and
/// `GET /list-all-mappings/`.
class MappedChildEntry {
  const MappedChildEntry({
    required this.mappingId,
    required this.childId,
    required this.childName,
    this.startDate,
    this.endDate,
  });

  final String mappingId;
  final String childId;
  final String childName;
  final DateTime? startDate;
  final DateTime? endDate;

  factory MappedChildEntry.fromJson(Map<String, dynamic> json) {
    return MappedChildEntry(
      mappingId: (json['mapping_id'] ?? json['id'] ?? '').toString(),
      childId: (json['child_id'] ?? '').toString(),
      childName: (json['child_name'] ?? '').toString(),
      startDate: DateTime.tryParse((json['start_date'] ?? '').toString()),
      endDate: DateTime.tryParse((json['end_date'] ?? '').toString()),
    );
  }
}

/// Parent-to-child user hierarchy mapping for branch and team assignment.
class UserMappingModel {
  const UserMappingModel({
    required this.id,
    required this.parentUserId,
    required this.mappedUserIds,
    required this.updatedAt,
    this.branch,
    this.children = const [],
  });

  final String id;
  final String parentUserId;
  final List<String> mappedUserIds;
  final String? branch;
  final DateTime updatedAt;
  final List<MappedChildEntry> children;

  factory UserMappingModel.fromApiJson(Map<String, dynamic> json) {
    final parentId = (json['parent'] ?? json['parent_id'] ?? '').toString();
    final rawChildren = json['children'];
    final children = rawChildren is List
        ? rawChildren
            .whereType<Map>()
            .map((e) => MappedChildEntry.fromJson(Map<String, dynamic>.from(e)))
            .toList()
        : const <MappedChildEntry>[];
    final mappedIds = children
        .map((c) => c.childId)
        .where((id) => id.isNotEmpty)
        .toList();
    return UserMappingModel(
      id: 'map_$parentId',
      parentUserId: parentId,
      mappedUserIds: List<String>.unmodifiable(mappedIds),
      branch: json['branch']?.toString(),
      updatedAt: DateTime.tryParse((json['updated_at'] ?? '').toString()) ??
          DateTime.now(),
      children: List<MappedChildEntry>.unmodifiable(children),
    );
  }

  UserMappingModel copyWith({
    String? id,
    String? parentUserId,
    List<String>? mappedUserIds,
    String? branch,
    bool clearBranch = false,
    DateTime? updatedAt,
    List<MappedChildEntry>? children,
  }) {
    return UserMappingModel(
      id: id ?? this.id,
      parentUserId: parentUserId ?? this.parentUserId,
      mappedUserIds: mappedUserIds ?? this.mappedUserIds,
      branch: clearBranch ? null : (branch ?? this.branch),
      updatedAt: updatedAt ?? this.updatedAt,
      children: children ?? this.children,
    );
  }
}
