import 'dart:typed_data';

import 'package:material_ui/material_ui.dart';

import '../core/utils/app_logger.dart';
import '../models/user_profile.dart';
import '../services/api_client.dart';
import '../services/sales_repository.dart';

/// Manages user authentication, signed-in profile, active plan name, and branding.
class ProfileProvider extends ChangeNotifier {
  ProfileProvider(
    this._repository, {
    bool initialAuthenticated = false,
    UserProfile? initialProfile,
  }) : _isAuthenticated = initialAuthenticated {
    if (initialProfile != null) {
      _profile = initialProfile;
    }
    _repository.apiClient.onSessionExpired = _handleSessionExpired;
  }

  @override
  void dispose() {
    if (_repository.apiClient.onSessionExpired == _handleSessionExpired) {
      _repository.apiClient.onSessionExpired = null;
    }
    super.dispose();
  }

  void _handleSessionExpired() {
    _repository.clearAuthTokens();
    _errorMessage = 'Session expired. Please sign in again.';
    _profileError = null;
    _isAuthenticated = false;
    notifyListeners();
  }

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

  void _applyRemoteProfile(UserProfile remote) {
    _profile = _profile.copyWith(
      id: remote.id.isNotEmpty ? remote.id : _profile.id,
      name: remote.name.isNotEmpty ? remote.name : _profile.name,
      firstName: remote.firstName,
      lastName: remote.lastName,
      email: remote.email.isNotEmpty ? remote.email : _profile.email,
      phone: remote.phone.isNotEmpty ? remote.phone : _profile.phone,
      role: remote.role.isNotEmpty ? remote.role : _profile.role,
      department: remote.department,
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
      createdAt: remote.createdAt,
    );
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
      if (!_repository.hasTokens) {
        return false;
      }
      _applyRemoteProfile(remote);
      await _repository.persistSessionProfile(_profile);
      AppLogger.i(
        'ProfileProvider.loadCurrentUser: loaded ${_profile.email} '
        '(id=${_profile.id}, role=${_profile.role}, canManageEmployees=${_profile.canManageEmployees})',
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
        try {
          final remote = await _repository.fetchCurrentUser();
          _applyRemoteProfile(remote);
          _isAuthenticated = true;
          await _repository.persistSessionProfile(_profile);
          AppLogger.i(
            'ProfileProvider.login: authenticated as ${_profile.email} '
            '(role=${_profile.role}, canManageEmployees=${_profile.canManageEmployees})',
          );
          return true;
        } catch (e) {
          AppLogger.w(
            'ProfileProvider.login: /auth/users/me/ fetch skipped/failed ($e); using fallback profile',
          );
        }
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
      if (_repository.hasTokens) {
        await _repository.persistSessionProfile(_profile);
      }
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
      if (_repository.hasTokens) {
        await _repository.persistSessionProfile(_profile);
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

  Future<void> logout() async {
    AppLogger.i('ProfileProvider.logout: removing JWT tokens and signing out');
    final clearFuture = _repository.clearAuthTokens();
    _profile = const UserProfile(
      id: 'usr_001',
      name: 'Win Web',
      email: 'win@gmail.com',
      role: 'Admin',
      companyName: 'SalesPro',
      logoText: 'SalesPro',
      planName: 'Free Plan',
    );
    _errorMessage = null;
    _profileError = null;
    _isAuthenticated = false;
    notifyListeners();
    await clearFuture;
  }

  /// Registers a new user via `POST /auth/users/` (public, no auth header).
  /// Clears any prior login error before returning to [LoginScreen].
  Future<Map<String, dynamic>> registerUser({
    required String email,
    required String password,
    required String phone,
    required String firstName,
    required String lastName,
  }) async {
    final trimmedEmail = email.trim();
    AppLogger.i(
      'ProfileProvider.registerUser: registering $trimmedEmail',
    );
    final response = await _repository.registerUser(
      email: trimmedEmail,
      password: password,
      phone: phone.trim(),
      firstName: firstName.trim(),
      lastName: lastName.trim(),
    );
    _errorMessage = null;
    notifyListeners();
    return response;
  }

  Future<RegisterSendOtpResult> sendRegistrationOtp({required String email}) {
    AppLogger.i(
      'ProfileProvider.sendRegistrationOtp: sending OTP to ${email.trim()}',
    );
    return _repository.sendRegistrationOtp(email: email);
  }

  Future<VerifyEmailOtpResult> verifyRegistrationOtp({
    required String email,
    required String otp,
  }) {
    AppLogger.i(
      'ProfileProvider.verifyRegistrationOtp: verifying OTP for ${email.trim()}',
    );
    return _repository.verifyRegistrationOtp(email: email, otp: otp);
  }

  Future<RegisterEmailStatus> fetchRegistrationEmailStatus({
    required String email,
  }) {
    AppLogger.i(
      'ProfileProvider.fetchRegistrationEmailStatus: checking ${email.trim()}',
    );
    return _repository.fetchRegistrationEmailStatus(email: email);
  }

  Future<Map<String, dynamic>> completeRegistration({
    required String contactEmail,
    required String companyName,
    required String firstName,
    required String lastName,
    required String phone,
    required String industry,
    required String password,
  }) async {
    final trimmedEmail = contactEmail.trim();
    AppLogger.i(
      'ProfileProvider.completeRegistration: registering $trimmedEmail',
    );
    final response = await _repository.completeRegistration(
      contactEmail: trimmedEmail,
      companyName: companyName.trim(),
      firstName: firstName.trim(),
      lastName: lastName.trim(),
      phone: phone.trim(),
      industry: industry.trim(),
      password: password,
    );
    _errorMessage = null;
    notifyListeners();
    return response;
  }

  Future<String?> requestPasswordReset({required String email}) {
    AppLogger.i(
      'ProfileProvider.requestPasswordReset: requesting reset for ${email.trim()}',
    );
    return _repository.requestPasswordReset(email: email);
  }

  Future<RegisterSendOtpResult> sendPasswordResetOtp({required String email}) {
    AppLogger.i(
      'ProfileProvider.sendPasswordResetOtp: sending reset OTP to ${email.trim()}',
    );
    return _repository.sendPasswordResetOtp(email: email);
  }

  Future<String?> confirmPasswordReset({
    String? uid,
    String? token,
    String? email,
    String? otp,
    required String newPassword,
    required String reNewPassword,
  }) {
    AppLogger.i('ProfileProvider.confirmPasswordReset: submitting new password');
    return _repository.confirmPasswordReset(
      uid: uid,
      token: token,
      email: email,
      otp: otp,
      newPassword: newPassword,
      reNewPassword: reNewPassword,
    );
  }

  Future<String?> confirmPasswordResetOtp({
    required String email,
    required String otp,
    required String newPassword,
  }) {
    AppLogger.i(
      'ProfileProvider.confirmPasswordResetOtp: confirming reset for ${email.trim()}',
    );
    return _repository.confirmPasswordResetOtp(
      email: email,
      otp: otp,
      newPassword: newPassword,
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

  Future<VerifyEmailOtpResult> verifyEmailOtp({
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
