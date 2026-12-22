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
  bool _isProfileLoading = false;
  String? _errorMessage;
  String? _profileError;

  UserProfile get profile => _profile;
  bool get isAuthenticated => _isAuthenticated;
  bool get isLoading => _isLoading;
  bool get isProfileLoading => _isProfileLoading;
  String? get errorMessage => _errorMessage;
  String? get profileError => _profileError;
  String? get accessToken => _repository.accessToken;
  String? get refreshToken => _repository.refreshToken;
  bool get hasTokens => _repository.hasTokens;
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

  /// Fetches the authenticated user object from `GET /auth/users/me/`.
  /// Skips the network call when no JWT access token is present (e.g., demo login).
  Future<bool> loadCurrentUser() async {
    if (!_repository.hasTokens) {
      return false;
    }
    _isProfileLoading = true;
    _profileError = null;
    notifyListeners();
    try {
      final remote = await _repository.fetchCurrentUser();
      _profile = _profile.copyWith(
        id: remote.id.isNotEmpty ? remote.id : _profile.id,
        name: remote.name.isNotEmpty ? remote.name : _profile.name,
        firstName: remote.firstName,
        lastName: remote.lastName,
        email: remote.email.isNotEmpty ? remote.email : _profile.email,
        phone: remote.phone.isNotEmpty ? remote.phone : _profile.phone,
        role: remote.role.isNotEmpty ? remote.role : _profile.role,
        companyName: remote.companyName.isNotEmpty
            ? remote.companyName
            : _profile.companyName,
        isActive: remote.isActive,
        isStaff: remote.isStaff,
        isSuperuser: remote.isSuperuser,
        groups: remote.groups,
        groupNames: remote.groupNames,
        client: remote.client,
        clearClient: remote.client == null,
        isAdmin: remote.isAdmin,
        permissions: remote.permissions,
        avatarUrl: remote.avatarUrl,
      );
      AppLogger.i(
        'ProfileProvider.loadCurrentUser: loaded ${_profile.email} (id=${_profile.id})',
      );
      return true;
    } on ApiException catch (e) {
      _profileError = e.message;
      AppLogger.w('ProfileProvider.loadCurrentUser ApiException: ${e.message}');
      return false;
    } catch (e, st) {
      _profileError = 'Failed to load profile: $e';
      AppLogger.e('ProfileProvider.loadCurrentUser failed', e, st);
      return false;
    } finally {
      _isProfileLoading = false;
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

  /// Updates the authenticated user's profile via `PATCH /auth/users/me/`
  /// (`multipart/form-data`). Updates local state immediately with the
  /// server response (or submitted values if response body is empty).
  Future<bool> updateCurrentUserProfile({
    String? firstName,
    String? lastName,
    String? phone,
    Uint8List? profilePictureBytes,
    String profilePictureFilename = 'profile_picture.jpg',
  }) async {
    _isProfileLoading = true;
    _profileError = null;
    notifyListeners();
    try {
      if (_repository.hasTokens) {
        final updated = await _repository.updateCurrentUserProfile(
          firstName: firstName,
          lastName: lastName,
          phone: phone,
          profilePictureBytes: profilePictureBytes,
          profilePictureFilename: profilePictureFilename,
        );
        final nextFirst = updated.firstName.isNotEmpty
            ? updated.firstName
            : (firstName?.trim() ?? _profile.firstName);
        final nextLast = updated.lastName.isNotEmpty
            ? updated.lastName
            : (lastName?.trim() ?? _profile.lastName);
        final combinedName = [nextFirst, nextLast]
            .where((part) => part.isNotEmpty)
            .join(' ');
        _profile = _profile.copyWith(
          id: updated.id.isNotEmpty ? updated.id : _profile.id,
          name: combinedName.isNotEmpty
              ? combinedName
              : (updated.name.isNotEmpty ? updated.name : _profile.name),
          firstName: nextFirst,
          lastName: nextLast,
          email: updated.email.isNotEmpty ? updated.email : _profile.email,
          phone: updated.phone.isNotEmpty
              ? updated.phone
              : (phone?.trim() ?? _profile.phone),
          role: updated.role.isNotEmpty ? updated.role : _profile.role,
          companyName: updated.companyName.isNotEmpty
              ? updated.companyName
              : _profile.companyName,
          isActive: updated.isActive,
          isStaff: updated.isStaff,
          isSuperuser: updated.isSuperuser,
          groups: updated.groups.isNotEmpty ? updated.groups : _profile.groups,
          groupNames: updated.groupNames.isNotEmpty
              ? updated.groupNames
              : _profile.groupNames,
          client: updated.client ?? _profile.client,
          isAdmin: updated.isAdmin,
          permissions: updated.permissions.isNotEmpty
              ? updated.permissions
              : _profile.permissions,
          avatarUrl: updated.avatarUrl,
          avatarBytes: profilePictureBytes,
        );
      } else {
        final nextFirst = firstName?.trim() ?? _profile.firstName;
        final nextLast = lastName?.trim() ?? _profile.lastName;
        final combinedName = [nextFirst, nextLast]
            .where((part) => part.isNotEmpty)
            .join(' ');
        _profile = _profile.copyWith(
          firstName: nextFirst,
          lastName: nextLast,
          name: combinedName.isNotEmpty ? combinedName : _profile.name,
          phone: phone?.trim() ?? _profile.phone,
          avatarBytes: profilePictureBytes,
        );
      }
      AppLogger.i(
        'ProfileProvider.updateCurrentUserProfile: updated ${_profile.name} (${_profile.phone})',
      );
      return true;
    } on ApiException catch (e) {
      _profileError = e.message;
      AppLogger.w(
        'ProfileProvider.updateCurrentUserProfile ApiException: ${e.message}',
      );
      return false;
    } catch (e, st) {
      _profileError = 'Failed to update profile: $e';
      AppLogger.e('ProfileProvider.updateCurrentUserProfile failed', e, st);
      return false;
    } finally {
      _isProfileLoading = false;
      notifyListeners();
    }
  }

  void logout() {
    _repository.clearAuthTokens();
    _errorMessage = null;
    _profileError = null;
    _isAuthenticated = false;
    notifyListeners();
  }

  Future<Map<String, dynamic>> registerUser({
    required String email,
    required String password,
    required String phone,
    required String firstName,
    required String lastName,
  }) {
    AppLogger.i(
      'ProfileProvider.registerUser: registering ${email.trim()}',
    );
    return _repository.registerUser(
      email: email,
      password: password,
      phone: phone,
      firstName: firstName,
      lastName: lastName,
    );
  }

  Future<String?> requestPasswordReset({required String email}) {
    AppLogger.i(
      'ProfileProvider.requestPasswordReset: requesting reset for ${email.trim()}',
    );
    return _repository.requestPasswordReset(email: email);
  }

  Future<String?> confirmPasswordReset({
    required String uid,
    required String token,
    required String newPassword,
    required String reNewPassword,
  }) {
    AppLogger.i(
      'ProfileProvider.confirmPasswordReset: confirming reset for uid=${uid.trim()}',
    );
    return _repository.confirmPasswordReset(
      uid: uid,
      token: token,
      newPassword: newPassword,
      reNewPassword: reNewPassword,
    );
  }

  Future<EmailCheckStatus> checkEmailStatus({required String email}) {
    AppLogger.i(
      'ProfileProvider.checkEmailStatus: checking ${email.trim()}',
    );
    return _repository.checkEmailStatus(email: email);
  }

  Future<String?> sendEmailOtp({required String email}) {
    AppLogger.i(
      'ProfileProvider.sendEmailOtp: sending OTP to ${email.trim()}',
    );
    return _repository.sendEmailOtp(email: email);
  }

  Future<String?> verifyEmailOtp({
    required String email,
    required String otp,
  }) {
    AppLogger.i(
      'ProfileProvider.verifyEmailOtp: verifying OTP for ${email.trim()}',
    );
    return _repository.verifyEmailOtp(email: email, otp: otp);
  }

  Future<String?> changePassword({
    required String currentPassword,
    required String newPassword,
    required String reNewPassword,
  }) {
    AppLogger.i('ProfileProvider.changePassword: updating password');
    return _repository.changePassword(
      currentPassword: currentPassword,
      newPassword: newPassword,
      reNewPassword: reNewPassword,
    );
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
