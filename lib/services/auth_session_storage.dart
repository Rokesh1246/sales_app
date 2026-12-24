import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../core/utils/app_logger.dart';
import '../models/user_profile.dart';

/// Restored authentication tokens and cached user profile.
class StoredAuthSession {
  const StoredAuthSession({
    required this.accessToken,
    required this.refreshToken,
    this.profile,
  });

  final String accessToken;
  final String refreshToken;
  final UserProfile? profile;
}

/// Persistence interface for keeping the signed-in user logged in across
/// restarts until explicit sign-out or 401 token expiry.
abstract class AuthSessionStorage {
  Future<StoredAuthSession?> load();

  Future<void> saveTokens({
    required String accessToken,
    required String refreshToken,
  });

  Future<void> saveProfile(UserProfile profile);

  Future<void> clear();
}

/// In-memory session store used by default in tests.
class MemoryAuthSessionStorage implements AuthSessionStorage {
  String? _accessToken;
  String? _refreshToken;
  UserProfile? _profile;

  @override
  Future<StoredAuthSession?> load() async {
    final access = _accessToken;
    if (access == null || access.isEmpty) return null;
    return StoredAuthSession(
      accessToken: access,
      refreshToken: _refreshToken ?? '',
      profile: _profile,
    );
  }

  @override
  Future<void> saveTokens({
    required String accessToken,
    required String refreshToken,
  }) async {
    _accessToken = accessToken;
    _refreshToken = refreshToken;
  }

  @override
  Future<void> saveProfile(UserProfile profile) async {
    _profile = profile;
  }

  @override
  Future<void> clear() async {
    _accessToken = null;
    _refreshToken = null;
    _profile = null;
  }
}

/// Disk-backed session store powered by [SharedPreferences].
class SharedPreferencesAuthSessionStorage implements AuthSessionStorage {
  static const String _accessKey = 'auth_access_token';
  static const String _refreshKey = 'auth_refresh_token';
  static const String _profileKey = 'auth_user_profile_json';

  Future<SharedPreferences?> _prefs() async {
    try {
      return await SharedPreferences.getInstance();
    } catch (e) {
      AppLogger.w('AuthSessionStorage: SharedPreferences unavailable', e);
      return null;
    }
  }

  @override
  Future<StoredAuthSession?> load() async {
    final prefs = await _prefs();
    if (prefs == null) return null;
    final access = prefs.getString(_accessKey)?.trim() ?? '';
    if (access.isEmpty) return null;
    final refresh = prefs.getString(_refreshKey)?.trim() ?? '';
    UserProfile? profile;
    final rawProfile = prefs.getString(_profileKey);
    if (rawProfile != null && rawProfile.trim().isNotEmpty) {
      try {
        final decoded = jsonDecode(rawProfile);
        if (decoded is Map<String, dynamic>) {
          profile = UserProfile.fromJson(decoded);
        } else if (decoded is Map) {
          profile = UserProfile.fromJson(Map<String, dynamic>.from(decoded));
        }
      } catch (e) {
        AppLogger.w('AuthSessionStorage: failed to parse cached profile', e);
      }
    }
    return StoredAuthSession(
      accessToken: access,
      refreshToken: refresh,
      profile: profile,
    );
  }

  @override
  Future<void> saveTokens({
    required String accessToken,
    required String refreshToken,
  }) async {
    final prefs = await _prefs();
    if (prefs == null) return;
    await prefs.setString(_accessKey, accessToken);
    await prefs.setString(_refreshKey, refreshToken);
  }

  @override
  Future<void> saveProfile(UserProfile profile) async {
    final prefs = await _prefs();
    if (prefs == null) return;
    await prefs.setString(_profileKey, jsonEncode(profile.toJson()));
  }

  @override
  Future<void> clear() async {
    final prefs = await _prefs();
    if (prefs == null) return;
    await prefs.remove(_accessKey);
    await prefs.remove(_refreshKey);
    await prefs.remove(_profileKey);
    AppLogger.i('AuthSessionStorage: cleared saved tokens and profile');
  }
}
