import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import '../core/utils/app_logger.dart';
import '../models/user_profile.dart';
import '../services/api_client.dart';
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
    companyName: 'SalesPro',
    logoText: 'SalesPro',
    planName: 'Free Plan',
  );
  bool _isAuthenticated;
  bool _isLoading = false;
  String? _errorMessage;

  UserProfile get profile => _profile;
  bool get isAuthenticated => _isAuthenticated;
  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;
  String? get accessToken => _repository.accessToken;
  String? get refreshToken => _repository.refreshToken;
  Map<String, String> get authHeaders => _repository.authHeaders;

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
    _errorMessage = null;
    notifyListeners();
    try {
      if (forceAdmin == null) {
        AppLogger.i('ProfileProvider.login: calling JWT login API for ${email.trim()}');
        await _repository.loginWithJwt(email: email, password: password);
      } else {
        AppLogger.i('ProfileProvider.login: Quick Role demo login (forceAdmin=$forceAdmin)');
      }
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
      AppLogger.i('ProfileProvider.login: authenticated as ${_profile.email}');
      return true;
    } on ApiException catch (e) {
      _errorMessage = e.message;
      _isAuthenticated = false;
      AppLogger.w('ProfileProvider.login ApiException: ${e.message}');
      return false;
    } catch (e, st) {
      _errorMessage = 'Login error: $e';
      _isAuthenticated = false;
      AppLogger.e('ProfileProvider.login failed', e, st);
      return false;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  void logout() {
    _repository.clearAuthTokens();
    _errorMessage = null;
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

  void updateProfileImage({
    Uint8List? avatarBytes,
    String? avatarUrl,
    bool clear = false,
  }) {
    if (clear) {
      _profile = _profile.copyWith(clearAvatar: true);
    } else {
      _profile = _profile.copyWith(
        avatarBytes: avatarBytes,
        avatarUrl: avatarUrl,
      );
    }
    notifyListeners();
  }

  Future<bool> submitProfileUpdateForTlApproval({
    required String name,
    required String email,
    required String department,
    required String companyName,
  }) async {
    _isLoading = true;
    notifyListeners();
    try {
      final request = await _repository.submitProfileUpdateForTlApproval(
        currentUserName: _profile.name,
        name: name,
        email: email,
        department: department,
        companyName: companyName,
      );
      _profile = _profile.copyWith(pendingUpdate: request);
      return true;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }
}
