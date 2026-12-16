import 'package:material_ui/material_ui.dart';

import '../models/user_profile.dart';
import '../services/sales_repository.dart';

/// Manages user authentication, signed-in profile, active plan name, and branding.
class ProfileProvider extends ChangeNotifier {
  ProfileProvider(this._repository, {bool initialAuthenticated = false})
      : _isAuthenticated = initialAuthenticated;

  final SalesRepository _repository;

  UserProfile _profile = const UserProfile(
    id: 'usr_001',
    name: 'Win Web',
    email: 'win@gmail.com',
    role: 'Admin',
    companyName: 'SAAS',
    logoText: 'SAAS',
    planName: 'Free Plan',
  );
  bool _isAuthenticated;
  bool _isLoading = false;

  UserProfile get profile => _profile;
  bool get isAuthenticated => _isAuthenticated;
  bool get isLoading => _isLoading;

  Future<void> loadProfile() async {
    _isLoading = true;
    notifyListeners();
    try {
      _profile = await _repository.fetchProfile();
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<bool> login({
    required String email,
    required String password,
    bool? forceAdmin,
  }) async {
    _isLoading = true;
    notifyListeners();
    try {
      final loaded = await _repository.fetchProfile();
      final trimmedEmail = email.trim();
      final isNonAdminExplicit = forceAdmin == false;
      _profile = loaded.copyWith(
        email: trimmedEmail.isEmpty ? loaded.email : trimmedEmail,
        name: isNonAdminExplicit ? 'Priya S' : loaded.name,
        role: isNonAdminExplicit ? 'Sales Executive' : loaded.role,
        isAdmin: isNonAdminExplicit ? false : loaded.isAdmin,
        permissions: isNonAdminExplicit ? const [] : loaded.permissions,
      );
      _isAuthenticated = true;
      return true;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  void logout() {
    _isAuthenticated = false;
    notifyListeners();
  }

  void setProfile(UserProfile profile) {
    _profile = profile;
    notifyListeners();
  }

  void updateActivePlan(String planName) {
    _profile = _profile.copyWith(planName: planName);
    notifyListeners();
  }

  void updateBranding({String? logoText, String? logoAssetPath}) {
    _profile = _profile.copyWith(
      logoText: logoText,
      logoAssetPath: logoAssetPath,
    );
    notifyListeners();
  }
}
