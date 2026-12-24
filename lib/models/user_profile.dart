import 'dart:typed_data';

/// Pending profile edit request awaiting Team Lead (TL) approval.
class PendingProfileUpdate {
  const PendingProfileUpdate({
    required this.name,
    required this.email,
    required this.department,
    required this.companyName,
    required this.requestedAt,
  });

  final String name;
  final String email;
  final String department;
  final String companyName;
  final DateTime requestedAt;
}

/// Signed-in user, role/permissions, and organization branding profile.
/// Supports the `GET /auth/users/me/` response object:
/// `id`, `email`, `phone`, `first_name`, `last_name`, `profile_picture`,
/// `is_active`, `is_staff`, `is_superuser`, `groups`, `group_names`, `client`.
class UserProfile {
  const UserProfile({
    required this.id,
    required this.name,
    required this.email,
    required this.role,
    required this.companyName,
    required this.logoText,
    this.firstName = '',
    this.lastName = '',
    this.phone = '+91 98401 00001',
    this.department = 'Sales & Operations',
    this.isActive = true,
    this.isStaff = false,
    this.isSuperuser = false,
    this.groups = const [],
    this.groupNames = const [],
    this.client,
    this.isAdmin = true,
    this.permissions = const ['manage_employees'],
    this.logoAssetPath,
    this.avatarUrl,
    this.avatarBytes,
    this.planName = 'Starter Plan',
    this.createdAt,
    this.pendingUpdate,
  });

  final String id;
  final String name;
  final String email;
  final String firstName;
  final String lastName;
  final String phone;
  final String role;
  final String department;
  final String companyName;
  final String logoText;
  final bool isActive;
  final bool isStaff;
  final bool isSuperuser;
  final List<int> groups;
  final List<String> groupNames;
  final String? client;
  final bool isAdmin;
  final List<String> permissions;
  final String? logoAssetPath;
  final String? avatarUrl;
  final Uint8List? avatarBytes;
  final String planName;
  final DateTime? createdAt;
  final PendingProfileUpdate? pendingUpdate;

  /// Returns `true` when [role] represents an Admin or Team Lead role.
  static bool isEmployeeManagerRole(String role) {
    final normalized = role
        .trim()
        .toLowerCase()
        .replaceAll(RegExp(r'[_-]+'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ');
    if (normalized.isEmpty) return false;
    return normalized == 'admin' ||
        normalized == 'super admin' ||
        normalized == 'superadmin' ||
        normalized == 'team lead' ||
        normalized == 'teamlead' ||
        normalized == 'tl' ||
        normalized.contains('admin') ||
        normalized.contains('team lead') ||
        normalized.contains('teamlead');
  }

  /// True when the signed-in user's role is Admin or Team Lead (or has
  /// explicit employee-management access) to show the Employee bottom tab.
  bool get canManageEmployees =>
      isAdmin ||
      isSuperuser ||
      isEmployeeManagerRole(role) ||
      permissions.contains('manage_employees') ||
      groupNames.any(isEmployeeManagerRole);

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'first_name': firstName,
      'last_name': lastName,
      'email': email,
      'phone': phone,
      'role': role,
      'department': department,
      'company_name': companyName,
      'logo_text': logoText,
      'is_active': isActive,
      'is_staff': isStaff,
      'is_superuser': isSuperuser,
      'groups': groups,
      'group_names': groupNames,
      if (client != null) 'client': client,
      'is_admin': isAdmin,
      'permissions': permissions,
      if (logoAssetPath != null) 'logo_asset_path': logoAssetPath,
      if (avatarUrl != null) 'profile_picture': avatarUrl,
      'plan_name': planName,
      if (createdAt != null) 'created_at': createdAt!.toIso8601String(),
    };
  }

  factory UserProfile.fromJson(Map<String, dynamic> json) {
    final firstName = (json['first_name'] ?? '').toString().trim();
    final lastName = (json['last_name'] ?? '').toString().trim();
    final combinedName =
        [firstName, lastName].where((part) => part.isNotEmpty).join(' ');
    final email = (json['email'] ?? '').toString();
    final rawName = (json['name'] ?? '').toString().trim();
    final displayName = combinedName.isNotEmpty
        ? combinedName
        : (rawName.isNotEmpty ? rawName : email);

    final isActive = json.containsKey('is_active')
        ? json['is_active'] == true
        : true;
    final isStaff = json['is_staff'] == true;
    final isSuperuser = json['is_superuser'] == true;

    final rawGroups = json['groups'];
    final groups = rawGroups is List
        ? rawGroups
            .map((e) => e is int ? e : int.tryParse(e.toString()))
            .whereType<int>()
            .toList()
        : const <int>[];

    final rawGroupNames = json['group_names'];
    final groupNames = rawGroupNames is List
        ? rawGroupNames
            .map((e) => e.toString().trim())
            .where((e) => e.isNotEmpty)
            .toList()
        : const <String>[];

    final rawClient = json['client'];
    String? clientLabel;
    String? clientCompany;
    if (rawClient is Map) {
      final mappedName =
          (rawClient['name'] ?? rawClient['company_name'] ?? '').toString().trim();
      final mappedId = (rawClient['id'] ?? '').toString().trim();
      if (mappedName.isNotEmpty) {
        clientLabel = mappedName;
        clientCompany = mappedName;
      } else if (mappedId.isNotEmpty) {
        clientLabel = mappedId;
      }
    } else if (rawClient != null) {
      final str = rawClient.toString().trim();
      if (str.isNotEmpty) {
        clientLabel = str;
        if (int.tryParse(str) == null) {
          clientCompany = str;
        }
      }
    }

    final explicitRole = (json['role'] ?? '').toString().trim();
    final role = explicitRole.isNotEmpty
        ? explicitRole
        : (groupNames.isNotEmpty
            ? groupNames.first
            : (isSuperuser
                ? 'Super Admin'
                : (isStaff ? 'Admin' : 'Staff')));

    final hasExplicitManagerRole = explicitRole.isNotEmpty
        ? isEmployeeManagerRole(explicitRole)
        : (isStaff || groupNames.any(isEmployeeManagerRole));

    final isAdminFlag = json['is_admin'] == true ||
        json['isAdmin'] == true ||
        isSuperuser ||
        hasExplicitManagerRole ||
        groupNames.any(isEmployeeManagerRole);

    final rawPerms = json['permissions'];
    final perms = rawPerms is List
        ? rawPerms.map((e) => e.toString()).toList()
        : (isAdminFlag ? const ['manage_employees'] : const <String>[]);

    final rawAvatar = json['profile_picture'] ?? json['avatar_url'];
    final avatarUrl = (rawAvatar == null || rawAvatar.toString().trim().isEmpty)
        ? null
        : rawAvatar.toString().trim();

    final rawCompany =
        (json['company_name'] ?? json['companyName'] ?? '').toString().trim();
    final companyName = rawCompany.isNotEmpty
        ? rawCompany
        : (clientCompany ?? 'SalesPro');

    final rawPhone = (json['phone'] ?? '').toString().trim();

    return UserProfile(
      id: (json['id'] ?? '').toString(),
      name: displayName,
      firstName: firstName,
      lastName: lastName,
      email: email,
      phone: rawPhone,
      role: role,
      department: (json['department'] ?? 'Sales & Operations').toString(),
      companyName: companyName,
      logoText: (json['logo_text'] ?? json['logoText'] ?? 'SalesPro').toString(),
      isActive: isActive,
      isStaff: isStaff,
      isSuperuser: isSuperuser,
      groups: List<int>.unmodifiable(groups),
      groupNames: List<String>.unmodifiable(groupNames),
      client: clientLabel,
      isAdmin: isAdminFlag,
      permissions: List<String>.unmodifiable(perms),
      logoAssetPath: json['logo_asset_path']?.toString(),
      avatarUrl: avatarUrl,
      planName: (json['plan_name'] ?? 'Active Business Plan').toString(),
      createdAt: DateTime.tryParse((json['created_at'] ?? '').toString()),
    );
  }

  UserProfile copyWith({
    String? id,
    String? name,
    String? firstName,
    String? lastName,
    String? email,
    String? phone,
    String? role,
    String? department,
    String? companyName,
    String? logoText,
    bool? isActive,
    bool? isStaff,
    bool? isSuperuser,
    List<int>? groups,
    List<String>? groupNames,
    String? client,
    bool clearClient = false,
    bool? isAdmin,
    List<String>? permissions,
    String? logoAssetPath,
    String? avatarUrl,
    Uint8List? avatarBytes,
    bool clearAvatar = false,
    String? planName,
    DateTime? createdAt,
    PendingProfileUpdate? pendingUpdate,
    bool clearPendingUpdate = false,
  }) {
    return UserProfile(
      id: id ?? this.id,
      name: name ?? this.name,
      firstName: firstName ?? this.firstName,
      lastName: lastName ?? this.lastName,
      email: email ?? this.email,
      phone: phone ?? this.phone,
      role: role ?? this.role,
      department: department ?? this.department,
      companyName: companyName ?? this.companyName,
      logoText: logoText ?? this.logoText,
      isActive: isActive ?? this.isActive,
      isStaff: isStaff ?? this.isStaff,
      isSuperuser: isSuperuser ?? this.isSuperuser,
      groups: groups ?? this.groups,
      groupNames: groupNames ?? this.groupNames,
      client: clearClient ? null : (client ?? this.client),
      isAdmin: isAdmin ?? this.isAdmin,
      permissions: permissions ?? this.permissions,
      logoAssetPath: logoAssetPath ?? this.logoAssetPath,
      avatarUrl: clearAvatar ? null : (avatarUrl ?? this.avatarUrl),
      avatarBytes: clearAvatar ? null : (avatarBytes ?? this.avatarBytes),
      planName: planName ?? this.planName,
      createdAt: createdAt ?? this.createdAt,
      pendingUpdate: clearPendingUpdate
          ? null
          : (pendingUpdate ?? this.pendingUpdate),
    );
  }
}
