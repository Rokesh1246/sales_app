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
class UserProfile {
  const UserProfile({
    required this.id,
    required this.name,
    required this.email,
    required this.role,
    required this.companyName,
    required this.logoText,
    this.phone = '+91 98401 00001',
    this.department = 'Sales & Operations',
    this.isAdmin = true,
    this.permissions = const ['manage_employees'],
    this.logoAssetPath,
    this.avatarUrl,
    this.avatarBytes,
    this.planName = 'Starter Plan',
    this.pendingUpdate,
  });

  final String id;
  final String name;
  final String email;
  final String phone;
  final String role;
  final String department;
  final String companyName;
  final String logoText;
  final bool isAdmin;
  final List<String> permissions;
  final String? logoAssetPath;
  final String? avatarUrl;
  final Uint8List? avatarBytes;
  final String planName;
  final PendingProfileUpdate? pendingUpdate;

  /// True when the signed-in user has Admin access to manage employees.
  bool get canManageEmployees =>
      isAdmin ||
      role.toLowerCase() == 'admin' ||
      permissions.contains('manage_employees');

  factory UserProfile.fromJson(Map<String, dynamic> json) {
    final role = (json['role'] ?? 'Employee').toString();
    final isAdminFlag = json['is_admin'] == true ||
        json['isAdmin'] == true ||
        role.toLowerCase() == 'admin';
    final rawPerms = json['permissions'];
    final perms = rawPerms is List
        ? rawPerms.map((e) => e.toString()).toList()
        : const <String>[];

    return UserProfile(
      id: (json['id'] ?? '').toString(),
      name: (json['name'] ?? '').toString(),
      email: (json['email'] ?? '').toString(),
      phone: (json['phone'] ?? '+91 98401 00001').toString(),
      role: role,
      department: (json['department'] ?? 'Sales & Operations').toString(),
      companyName:
          (json['company_name'] ?? json['companyName'] ?? 'SalesPro')
              .toString(),
      logoText: (json['logo_text'] ?? json['logoText'] ?? 'SalesPro').toString(),
      isAdmin: isAdminFlag,
      permissions: perms,
      logoAssetPath: json['logo_asset_path']?.toString(),
      avatarUrl: json['avatar_url']?.toString(),
      planName: (json['plan_name'] ?? 'Active Business Plan').toString(),
    );
  }

  UserProfile copyWith({
    String? id,
    String? name,
    String? email,
    String? phone,
    String? role,
    String? department,
    String? companyName,
    String? logoText,
    bool? isAdmin,
    List<String>? permissions,
    String? logoAssetPath,
    String? avatarUrl,
    Uint8List? avatarBytes,
    bool clearAvatar = false,
    String? planName,
    PendingProfileUpdate? pendingUpdate,
    bool clearPendingUpdate = false,
  }) {
    return UserProfile(
      id: id ?? this.id,
      name: name ?? this.name,
      email: email ?? this.email,
      phone: phone ?? this.phone,
      role: role ?? this.role,
      department: department ?? this.department,
      companyName: companyName ?? this.companyName,
      logoText: logoText ?? this.logoText,
      isAdmin: isAdmin ?? this.isAdmin,
      permissions: permissions ?? this.permissions,
      logoAssetPath: logoAssetPath ?? this.logoAssetPath,
      avatarUrl: clearAvatar ? null : (avatarUrl ?? this.avatarUrl),
      avatarBytes: clearAvatar ? null : (avatarBytes ?? this.avatarBytes),
      planName: planName ?? this.planName,
      pendingUpdate: clearPendingUpdate
          ? null
          : (pendingUpdate ?? this.pendingUpdate),
    );
  }
}
