import 'dart:typed_data';

/// Employee record model matching the backend payload and My Employees views.
class EmployeeModel {
  const EmployeeModel({
    required this.id,
    required this.firstName,
    required this.lastName,
    required this.email,
    required this.phone,
    required this.isActive,
    required this.createdAt,
    this.role = 'Employee',
    this.branch = 'Branch 1',
    this.department,
    this.address,
    this.avatarUrl,
    this.avatarBytes,
  });

  final String id;
  final String firstName;
  final String lastName;
  final String email;
  final String phone;
  final bool isActive;
  final DateTime createdAt;
  final String role;
  final String branch;
  final String? department;
  final String? address;
  final String? avatarUrl;
  final Uint8List? avatarBytes;

  String get fullName => '$firstName $lastName'.trim();

  String get initials {
    final f = firstName.isNotEmpty ? firstName[0].toUpperCase() : '';
    final l = lastName.isNotEmpty ? lastName[0].toUpperCase() : '';
    final combined = '$f$l'.trim();
    return combined.isEmpty ? 'E' : combined;
  }

  factory EmployeeModel.fromJson(Map<String, dynamic> json) {
    return EmployeeModel(
      id: (json['id'] ?? '').toString(),
      firstName: (json['first_name'] ?? json['firstName'] ?? '').toString(),
      lastName: (json['last_name'] ?? json['lastName'] ?? '').toString(),
      email: (json['email'] ?? '').toString(),
      phone: (json['phone'] ?? json['phone_no'] ?? '').toString(),
      isActive: json['is_active'] == true ||
          json['isActive'] == true ||
          json['is_active']?.toString().toLowerCase() == 'yes',
      createdAt: DateTime.tryParse(
            (json['created_at'] ?? json['createdAt'] ?? '').toString(),
          ) ??
          DateTime.now(),
      role: (json['role'] ?? 'Employee').toString(),
      branch: (json['branch'] ?? 'Branch 1').toString(),
      department: json['department']?.toString(),
      address: json['address']?.toString(),
      avatarUrl:
          (json['profile_picture'] ?? json['avatar_url'] ?? json['avatarUrl'])
              ?.toString(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'first_name': firstName,
      'last_name': lastName,
      'email': email,
      'phone': phone,
      'is_active': isActive,
      'created_at': createdAt.toIso8601String(),
      'role': role,
      'branch': branch,
      'department': department,
      'address': address,
      'avatar_url': avatarUrl,
    };
  }

  EmployeeModel copyWith({
    String? id,
    String? firstName,
    String? lastName,
    String? email,
    String? phone,
    bool? isActive,
    DateTime? createdAt,
    String? role,
    String? branch,
    String? department,
    String? address,
    String? avatarUrl,
    Uint8List? avatarBytes,
    bool clearAvatar = false,
  }) {
    return EmployeeModel(
      id: id ?? this.id,
      firstName: firstName ?? this.firstName,
      lastName: lastName ?? this.lastName,
      email: email ?? this.email,
      phone: phone ?? this.phone,
      isActive: isActive ?? this.isActive,
      createdAt: createdAt ?? this.createdAt,
      role: role ?? this.role,
      branch: branch ?? this.branch,
      department: department ?? this.department,
      address: address ?? this.address,
      avatarUrl: clearAvatar ? null : (avatarUrl ?? this.avatarUrl),
      avatarBytes: clearAvatar ? null : (avatarBytes ?? this.avatarBytes),
    );
  }
}
