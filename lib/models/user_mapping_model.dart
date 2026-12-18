/// Parent-to-child user hierarchy mapping for branch and team assignment.
class UserMappingModel {
  const UserMappingModel({
    required this.id,
    required this.parentUserId,
    required this.mappedUserIds,
    required this.updatedAt,
    this.branch,
  });

  final String id;
  final String parentUserId;
  final List<String> mappedUserIds;
  final String? branch;
  final DateTime updatedAt;

  UserMappingModel copyWith({
    String? id,
    String? parentUserId,
    List<String>? mappedUserIds,
    String? branch,
    bool clearBranch = false,
    DateTime? updatedAt,
  }) {
    return UserMappingModel(
      id: id ?? this.id,
      parentUserId: parentUserId ?? this.parentUserId,
      mappedUserIds: mappedUserIds ?? this.mappedUserIds,
      branch: clearBranch ? null : (branch ?? this.branch),
      updatedAt: updatedAt ?? this.updatedAt,
    );
  }
}
