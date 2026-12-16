/// Signed-in user, role/permissions, and organization branding profile.
class UserProfile {
  const UserProfile({
    required this.id,
    required this.name,
    required this.email,
    required this.role,
    required this.companyName,
    required this.logoText,
    this.isAdmin = true,
    this.permissions = const ['manage_employees'],
    this.logoAssetPath,
    this.avatarUrl,
    this.planName = 'Starter Plan',
  });

  final String id;
  final String name;
  final String email;
  final String role;
  final String companyName;
  final String logoText;
  final bool isAdmin;
  final List<String> permissions;
  final String? logoAssetPath;
  final String? avatarUrl;
  final String planName;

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
      role: role,
      companyName: (json['company_name'] ?? json['companyName'] ?? 'SAAS')
          .toString(),
      logoText: (json['logo_text'] ?? json['logoText'] ?? 'SAAS').toString(),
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
    String? role,
    String? companyName,
    String? logoText,
    bool? isAdmin,
    List<String>? permissions,
    String? logoAssetPath,
    String? avatarUrl,
    String? planName,
  }) {
    return UserProfile(
      id: id ?? this.id,
      name: name ?? this.name,
      email: email ?? this.email,
      role: role ?? this.role,
      companyName: companyName ?? this.companyName,
      logoText: logoText ?? this.logoText,
      isAdmin: isAdmin ?? this.isAdmin,
      permissions: permissions ?? this.permissions,
      logoAssetPath: logoAssetPath ?? this.logoAssetPath,
      avatarUrl: avatarUrl ?? this.avatarUrl,
      planName: planName ?? this.planName,
    );
  }
}
