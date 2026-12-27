import 'dart:async';
import 'dart:convert';
import 'dart:typed_data';

import 'package:http/http.dart' as http;

import '../core/utils/app_logger.dart';

/// JWT access and refresh token pair returned by `/auth/jwt/create/`.
class AuthTokens {
  const AuthTokens({
    required this.accessToken,
    required this.refreshToken,
  });

  final String accessToken;
  final String refreshToken;

  factory AuthTokens.fromJson(Map<String, dynamic> json) {
    final access =
        (json['access'] ?? json['access_token'] ?? json['token'] ?? '')
            .toString();
    final refresh =
        (json['refresh'] ?? json['refresh_token'] ?? '').toString();
    if (access.isEmpty) {
      throw const ApiException('Access token missing in login response');
    }
    return AuthTokens(accessToken: access, refreshToken: refresh);
  }
}

/// Result returned by `GET /check-email/?email=...`.
class EmailCheckStatus {
  const EmailCheckStatus({
    required this.exists,
    required this.isSuperuser,
    required this.groupNames,
    required this.isVerified,
    required this.allowed,
  });

  final bool exists;
  final bool isSuperuser;
  final List<String> groupNames;
  final bool isVerified;
  final bool allowed;

  factory EmailCheckStatus.fromJson(Map<String, dynamic> json) {
    final rawGroups = json['group_names'];
    final groups = rawGroups is List
        ? rawGroups.map((e) => e.toString()).toList()
        : const <String>[];
    return EmailCheckStatus(
      exists: json['exists'] == true,
      isSuperuser: json['is_superuser'] == true,
      groupNames: List<String>.unmodifiable(groups),
      isVerified: json['is_verified'] == true,
      allowed: json['allowed'] == true,
    );
  }
}

/// Result returned by `POST /verify-email-otp/` and `POST /register/verify-otp/`.
class VerifyEmailOtpResult {
  const VerifyEmailOtpResult({
    this.status,
    this.message,
    this.email,
    this.uid,
    this.token,
    this.emailVerifiedForRegistration,
    this.completeWithinSeconds,
  });

  final String? status;
  final String? message;
  final String? email;
  final String? uid;
  final String? token;
  final bool? emailVerifiedForRegistration;
  final int? completeWithinSeconds;
}

/// Result returned by `POST /register/send-otp/`.
class RegisterSendOtpResult {
  const RegisterSendOtpResult({
    this.status,
    this.message,
    this.email,
    this.expiresInSeconds,
  });

  final String? status;
  final String? message;
  final String? email;
  final int? expiresInSeconds;

  factory RegisterSendOtpResult.fromJson(Map<String, dynamic> json) {
    final rawExpires = json['expires_in_seconds'];
    final parsedExpires = rawExpires is num
        ? rawExpires.toInt()
        : int.tryParse((rawExpires ?? '').toString());
    String? pick(dynamic value) {
      final text = value?.toString().trim() ?? '';
      return text.isEmpty ? null : text;
    }

    return RegisterSendOtpResult(
      status: pick(json['status']),
      message: pick(json['message'] ?? json['detail']),
      email: pick(json['email']),
      expiresInSeconds:
          (parsedExpires != null && parsedExpires > 0) ? parsedExpires : null,
    );
  }
}

/// Result returned by `GET /register/email-status/?email=<email>`.
class RegisterEmailStatus {
  const RegisterEmailStatus({
    this.status,
    this.message,
    this.email,
    required this.alreadyRegistered,
    required this.otpPending,
    required this.verifiedReadyToRegister,
  });

  final String? status;
  final String? message;
  final String? email;
  final bool alreadyRegistered;
  final bool otpPending;
  final bool verifiedReadyToRegister;

  factory RegisterEmailStatus.fromJson(Map<String, dynamic> json) {
    String? pick(dynamic value) {
      final text = value?.toString().trim() ?? '';
      return text.isEmpty ? null : text;
    }

    return RegisterEmailStatus(
      status: pick(json['status']),
      message: pick(json['message'] ?? json['detail']),
      email: pick(json['email']),
      alreadyRegistered: json['already_registered'] == true,
      otpPending: json['otp_pending'] == true,
      verifiedReadyToRegister: json['verified_ready_to_register'] == true,
    );
  }
}

/// Result returned by `POST /leads/scan-card/`.
class CardScanResult {
  const CardScanResult({
    this.name,
    this.phone,
    this.companyName,
    this.email,
    this.confidence = const {},
    this.warnings = const [],
    this.scanContext = const {},
  });

  final String? name;
  final String? phone;
  final String? companyName;
  final String? email;
  final Map<String, dynamic> confidence;
  final List<String> warnings;
  final Map<String, dynamic> scanContext;

  factory CardScanResult.fromJson(Map<String, dynamic> json) {
    final suggested = json['suggested_lead'] is Map
        ? Map<String, dynamic>.from(json['suggested_lead'] as Map)
        : const <String, dynamic>{};
    final confidence = json['confidence'] is Map
        ? Map<String, dynamic>.from(json['confidence'] as Map)
        : const <String, dynamic>{};
    final scanContext = json['scan_context'] is Map
        ? Map<String, dynamic>.from(json['scan_context'] as Map)
        : const <String, dynamic>{};
    final warnings = json['warnings'] is List
        ? (json['warnings'] as List).map((e) => e.toString()).toList()
        : const <String>[];

    String? pick(dynamic v) {
      final s = v?.toString().trim() ?? '';
      return s.isEmpty ? null : s;
    }

    return CardScanResult(
      name: pick(suggested['name']),
      phone: pick(suggested['phone']),
      companyName: pick(suggested['company_name']),
      email: pick(suggested['customer_email'] ?? suggested['email']),
      confidence: Map<String, dynamic>.unmodifiable(confidence),
      warnings: List<String>.unmodifiable(warnings),
      scanContext: Map<String, dynamic>.unmodifiable(scanContext),
    );
  }
}

/// Exception thrown when an API request fails.
class ApiException implements Exception {
  const ApiException(this.message, {this.statusCode});

  final String message;
  final int? statusCode;

  @override
  String toString() => message;
}

/// Centralized REST API client for `https://crm.freightengage.com`.
/// Handles JWT login (`/auth/jwt/create/`), token storage, `Authorization`
/// headers on subsequent requests, and automatic token refresh (`/auth/jwt/refresh/`).
class ApiClient {
  ApiClient({
    http.Client? client,
    this.baseUrl = defaultBaseUrl,
    this.authHeaderPrefix = 'Bearer',
  }) : _client = client ?? http.Client();

  static const String defaultBaseUrl = 'https://crm.freightengage.com';
  static const String jwtCreateEndpoint = '/auth/jwt/create/';
  static const String jwtRefreshEndpoint = '/auth/jwt/refresh/';
  static const String registerEndpoint = '/auth/users/';
  static const String resetPasswordEndpoint = '/auth/users/reset_password/';
  static const String resetPasswordConfirmEndpoint =
      '/auth/users/reset_password_confirm/';
  static const String passwordResetConfirmEndpoint = '/password-reset/confirm/';
  static const String sendEmailOtpEndpoint = '/send-email-otp/';
  static const String checkEmailEndpoint = '/check-email/';
  static const String verifyEmailOtpEndpoint = '/verify-email-otp/';
  static const String registerSendOtpEndpoint = '/register/send-otp/';
  static const String registerVerifyOtpEndpoint = '/register/verify-otp/';
  static const String registerEmailStatusEndpoint = '/register/email-status/';
  static const String registerCompleteEndpoint = '/register/complete/';
  static const String setPasswordEndpoint = '/auth/users/set_password/';
  static const String currentUserEndpoint = '/auth/users/me/';
  static const String usersEndpoint = '/users/';
  static const String customFieldsEndpoint = '/custom-fields/';
  static const String leadsEndpoint = '/leads/';
  static const String myLeadsEndpoint = '/leads/my-leads/';
  static const String teamLeadsEndpoint = '/leads/team-leads/';
  static const String mapParentChildrenEndpoint = '/map-parent-children/';
  static const String unmapParentChildrenEndpoint = '/unmap-parent-children/';
  static const String listMappingsEndpoint = '/list-mappings/';
  static const String listAllMappingsEndpoint = '/list-all-mappings/';
  static const String leadFollowUpsEndpoint = '/lead-followups/';
  static const String scanCardEndpoint = '/leads/scan-card/';
  static const String dashboardStatsEndpoint = '/dashboard/stats/';
  static const int maxScanCardBytes = 5 * 1024 * 1024;

  final http.Client _client;
  final String baseUrl;
  final String authHeaderPrefix;

  String? _accessToken;
  String? _refreshToken;

  /// Invoked whenever JWT tokens are acquired or refreshed.
  void Function(AuthTokens tokens)? onTokensUpdated;

  /// Invoked when a 401 unauthorized response indicates the session expired
  /// (and token refresh failed or was unavailable).
  void Function()? onSessionExpired;

  String? get accessToken => _accessToken;
  String? get refreshToken => _refreshToken;
  bool get hasTokens =>
      _accessToken != null && _accessToken!.isNotEmpty;

  void setTokens({
    required String accessToken,
    required String refreshToken,
  }) {
    _accessToken = accessToken;
    _refreshToken = refreshToken;
    if (accessToken.isNotEmpty) {
      onTokensUpdated?.call(
        AuthTokens(accessToken: accessToken, refreshToken: refreshToken),
      );
    }
  }

  void clearTokens() {
    _accessToken = null;
    _refreshToken = null;
  }

  void _notifySessionExpired() {
    final hadSession = hasTokens || (_refreshToken?.isNotEmpty ?? false);
    clearTokens();
    if (hadSession) {
      AppLogger.w('ApiClient: session expired (401) -> triggering logout');
      onSessionExpired?.call();
    }
  }

  Uri buildUri(String endpoint, {Map<String, dynamic>? queryParameters}) {
    final normalizedBase =
        baseUrl.endsWith('/') ? baseUrl.substring(0, baseUrl.length - 1) : baseUrl;
    final normalizedPath =
        endpoint.startsWith('/') ? endpoint : '/$endpoint';
    final uri = Uri.parse('$normalizedBase$normalizedPath');
    if (queryParameters == null || queryParameters.isEmpty) {
      return uri;
    }
    final cleanedParams = <String, String>{};
    for (final entry in queryParameters.entries) {
      final val = entry.value?.toString().trim() ?? '';
      if (val.isNotEmpty) {
        cleanedParams[entry.key] = val;
      }
    }
    if (cleanedParams.isEmpty) return uri;
    return uri.replace(
      queryParameters: {
        ...uri.queryParameters,
        ...cleanedParams,
      },
    );
  }

  /// Standard JSON headers, attaching `Authorization: <prefix> <accessToken>`
  /// whenever an access token is available.
  Map<String, String> buildHeaders({
    bool includeAuth = true,
    Map<String, String>? extra,
  }) {
    final headers = <String, String>{
      'Content-Type': 'application/json',
      'Accept': 'application/json',
    };
    if (includeAuth && _accessToken != null && _accessToken!.isNotEmpty) {
      headers['Authorization'] = '$authHeaderPrefix $_accessToken';
    }
    if (extra != null) {
      headers.addAll(extra);
    }
    return headers;
  }

  /// Authenticates with `POST /auth/jwt/create/` using `email` and `password`,
  /// and stores the returned `access` and `refresh` tokens for subsequent requests.
  Future<AuthTokens> login({
    required String email,
    required String password,
  }) async {
    final uri = buildUri(jwtCreateEndpoint);
    final headers = buildHeaders(includeAuth: false);
    final payload = {
      'email': email.trim(),
      'password': password,
    };

    AppLogger.i(
      'API REQUEST -> POST $uri\n'
      'Headers: $headers\n'
      'Body: ${jsonEncode({'email': email.trim(), 'password': '***'})}',
    );

    try {
      final response = await _client
          .post(
            uri,
            headers: headers,
            body: jsonEncode(payload),
          )
          .timeout(const Duration(seconds: 20));

      AppLogger.i(
        'API RESPONSE <- POST $uri\n'
        'Status: ${response.statusCode}\n'
        'Body: ${response.body}',
      );

      final decoded = _tryDecodeJson(response.body);
      if (response.statusCode >= 200 && response.statusCode < 300) {
        if (decoded is! Map<String, dynamic>) {
          throw ApiException(
            'Unexpected login response format',
            statusCode: response.statusCode,
          );
        }
        final tokens = AuthTokens.fromJson(decoded);
        _accessToken = tokens.accessToken;
        _refreshToken = tokens.refreshToken;
        onTokensUpdated?.call(tokens);
        AppLogger.i(
          'JWT tokens stored (access length: ${_accessToken?.length ?? 0}, '
          'refresh length: ${_refreshToken?.length ?? 0})',
        );
        return tokens;
      }

      final errMsg = _extractErrorMessage(decoded, response.statusCode);
      AppLogger.w('Login API failed (${response.statusCode}): $errMsg');
      throw ApiException(errMsg, statusCode: response.statusCode);
    } catch (e, st) {
      if (e is ApiException) rethrow;
      AppLogger.e('Login API network/exception for POST $uri', e, st);
      rethrow;
    }
  }

  /// Registers a new user via `POST /auth/users/` (public, no auth header).
  Future<Map<String, dynamic>> registerUser({
    required String email,
    required String password,
    required String phone,
    required String firstName,
    required String lastName,
  }) async {
    final uri = buildUri(registerEndpoint);
    final headers = buildHeaders(includeAuth: false);
    final payload = {
      'email': email.trim(),
      'password': password,
      'phone': phone.trim(),
      'first_name': firstName.trim(),
      'last_name': lastName.trim(),
    };

    AppLogger.i(
      'API REQUEST -> POST $uri\n'
      'Headers: $headers\n'
      'Body: ${jsonEncode({'email': email.trim(), 'password': '***', 'phone': phone.trim(), 'first_name': firstName.trim(), 'last_name': lastName.trim()})}',
    );

    try {
      final response = await _client
          .post(
            uri,
            headers: headers,
            body: jsonEncode(payload),
          )
          .timeout(const Duration(seconds: 20));

      AppLogger.i(
        'API RESPONSE <- POST $uri\n'
        'Status: ${response.statusCode}\n'
        'Body: ${response.body}',
      );

      final decoded = _tryDecodeJson(response.body);
      if (response.statusCode >= 200 && response.statusCode < 300) {
        if (decoded is Map<String, dynamic>) {
          return decoded;
        }
        return <String, dynamic>{};
      }

      final errMsg = _extractErrorMessage(decoded, response.statusCode);
      AppLogger.w('Register API failed (${response.statusCode}): $errMsg');
      throw ApiException(errMsg, statusCode: response.statusCode);
    } catch (e, st) {
      if (e is ApiException) rethrow;
      AppLogger.e('Register API network/exception for POST $uri', e, st);
      rethrow;
    }
  }

  /// #7: Sends a registration email OTP via `POST /register/send-otp/`
  /// (public, no auth header). Returns [RegisterSendOtpResult] including
  /// `expires_in_seconds`.
  Future<RegisterSendOtpResult> sendRegistrationOtp({
    required String email,
  }) async {
    final uri = buildUri(registerSendOtpEndpoint);
    final headers = buildHeaders(includeAuth: false);
    final payload = {'email': email.trim()};

    AppLogger.i(
      'API REQUEST -> POST $uri\n'
      'Headers: $headers\n'
      'Body: ${jsonEncode(payload)}',
    );

    try {
      final response = await _client
          .post(
            uri,
            headers: headers,
            body: jsonEncode(payload),
          )
          .timeout(const Duration(seconds: 20));

      AppLogger.i(
        'API RESPONSE <- POST $uri\n'
        'Status: ${response.statusCode}\n'
        'Body: ${response.body}',
      );

      final decoded = _tryDecodeJson(response.body);
      if (response.statusCode >= 200 && response.statusCode < 300) {
        if (decoded is Map<String, dynamic>) {
          final status = decoded['status']?.toString().trim().toLowerCase();
          if (status == 'error' || status == 'failed') {
            throw ApiException(
              _extractErrorMessage(decoded, response.statusCode),
              statusCode: response.statusCode,
            );
          }
          return RegisterSendOtpResult.fromJson(decoded);
        }
        return const RegisterSendOtpResult();
      }

      final errMsg = _extractErrorMessage(decoded, response.statusCode);
      AppLogger.w(
        'Register send OTP API failed (${response.statusCode}): $errMsg',
      );
      throw ApiException(errMsg, statusCode: response.statusCode);
    } on TimeoutException catch (e, st) {
      AppLogger.e('Register send OTP API timed out for POST $uri', e, st);
      throw const ApiException(
        'Request timed out. Please check your internet connection and try again.',
        statusCode: 408,
      );
    } catch (e, st) {
      if (e is ApiException) rethrow;
      AppLogger.e(
        'Register send OTP API network/exception for POST $uri',
        e,
        st,
      );
      rethrow;
    }
  }

  /// #8: Verifies a registration email OTP via `POST /register/verify-otp/`
  /// (public, no auth header). Returns [VerifyEmailOtpResult] including
  /// `email_verified_for_registration` and `complete_within_seconds`.
  Future<VerifyEmailOtpResult> verifyRegistrationOtp({
    required String email,
    required String otp,
  }) async {
    final uri = buildUri(registerVerifyOtpEndpoint);
    final headers = buildHeaders(includeAuth: false);
    final payload = {
      'email': email.trim(),
      'otp': otp.trim(),
    };

    AppLogger.i(
      'API REQUEST -> POST $uri\n'
      'Headers: $headers\n'
      'Body: ${jsonEncode(payload)}',
    );

    try {
      final response = await _client
          .post(
            uri,
            headers: headers,
            body: jsonEncode(payload),
          )
          .timeout(const Duration(seconds: 20));

      AppLogger.i(
        'API RESPONSE <- POST $uri\n'
        'Status: ${response.statusCode}\n'
        'Body: ${response.body}',
      );

      final decoded = _tryDecodeJson(response.body);
      if (response.statusCode >= 200 && response.statusCode < 300) {
        if (decoded is Map) {
          String? pick(dynamic value) {
            final text = value?.toString().trim() ?? '';
            return text.isEmpty ? null : text;
          }

          final status = pick(decoded['status']);
          if (status != null &&
              (status.toLowerCase() == 'error' ||
                  status.toLowerCase() == 'failed')) {
            throw ApiException(
              _extractErrorMessage(decoded, response.statusCode),
              statusCode: response.statusCode,
            );
          }

          final rawVerified = decoded['email_verified_for_registration'];
          final rawSeconds = decoded['complete_within_seconds'];
          final parsedSeconds = rawSeconds is num
              ? rawSeconds.toInt()
              : int.tryParse((rawSeconds ?? '').toString());

          return VerifyEmailOtpResult(
            status: status,
            message: pick(decoded['detail'] ?? decoded['message']),
            email: pick(decoded['email']),
            uid: pick(decoded['uid']),
            token: pick(decoded['token'] ?? decoded['reset_token']),
            emailVerifiedForRegistration:
                rawVerified is bool ? rawVerified : null,
            completeWithinSeconds:
                (parsedSeconds != null && parsedSeconds > 0)
                    ? parsedSeconds
                    : null,
          );
        }
        return const VerifyEmailOtpResult();
      }

      final errMsg = _extractErrorMessage(decoded, response.statusCode);
      AppLogger.w(
        'Register verify OTP API failed (${response.statusCode}): $errMsg',
      );
      throw ApiException(errMsg, statusCode: response.statusCode);
    } on TimeoutException catch (e, st) {
      AppLogger.e('Register verify OTP API timed out for POST $uri', e, st);
      throw const ApiException(
        'Request timed out. Please check your internet connection and try again.',
        statusCode: 408,
      );
    } catch (e, st) {
      if (e is ApiException) rethrow;
      AppLogger.e(
        'Register verify OTP API network/exception for POST $uri',
        e,
        st,
      );
      rethrow;
    }
  }

  /// #9: Checks registration email & OTP status via
  /// `GET /register/email-status/?email=<email>` (public, no auth header).
  Future<RegisterEmailStatus> fetchRegistrationEmailStatus({
    required String email,
  }) async {
    final uri = buildUri(
      registerEmailStatusEndpoint,
      queryParameters: {'email': email.trim()},
    );
    final headers = <String, String>{'Accept': 'application/json'};

    AppLogger.i(
      'API REQUEST -> GET $uri\n'
      'Headers: $headers',
    );

    try {
      final response = await _client
          .get(uri, headers: headers)
          .timeout(const Duration(seconds: 20));

      AppLogger.i(
        'API RESPONSE <- GET $uri\n'
        'Status: ${response.statusCode}\n'
        'Body: ${response.body}',
      );

      final decoded = _tryDecodeJson(response.body);
      if (response.statusCode >= 200 && response.statusCode < 300) {
        if (decoded is! Map<String, dynamic>) {
          throw ApiException(
            'Unexpected email status response format',
            statusCode: response.statusCode,
          );
        }
        final status = decoded['status']?.toString().trim().toLowerCase();
        if (status == 'error' || status == 'failed') {
          throw ApiException(
            _extractErrorMessage(decoded, response.statusCode),
            statusCode: response.statusCode,
          );
        }
        return RegisterEmailStatus.fromJson(decoded);
      }

      final errMsg = _extractErrorMessage(decoded, response.statusCode);
      AppLogger.w(
        'Register email status API failed (${response.statusCode}): $errMsg',
      );
      throw ApiException(errMsg, statusCode: response.statusCode);
    } on TimeoutException catch (e, st) {
      AppLogger.e(
        'Register email status API timed out for GET $uri',
        e,
        st,
      );
      throw const ApiException(
        'Email status check timed out. Please try again.',
        statusCode: 408,
      );
    } catch (e, st) {
      if (e is ApiException) rethrow;
      AppLogger.e(
        'Register email status API network/exception for GET $uri',
        e,
        st,
      );
      rethrow;
    }
  }

  /// #10: Completes user registration via `POST /register/complete/`
  /// (public, no auth header).
  Future<Map<String, dynamic>> completeRegistration({
    required String contactEmail,
    required String companyName,
    required String firstName,
    required String lastName,
    required String phone,
    required String industry,
    required String password,
  }) async {
    final uri = buildUri(registerCompleteEndpoint);
    final headers = buildHeaders(includeAuth: false);
    final payload = {
      'contact_email': contactEmail.trim(),
      'company_name': companyName.trim(),
      'first_name': firstName.trim(),
      'last_name': lastName.trim(),
      'phone': phone.trim(),
      'industry': industry.trim(),
      'password': password,
    };

    AppLogger.i(
      'API REQUEST -> POST $uri\n'
      'Headers: $headers\n'
      'Body: ${jsonEncode({'contact_email': contactEmail.trim(), 'company_name': companyName.trim(), 'first_name': firstName.trim(), 'last_name': lastName.trim(), 'phone': phone.trim(), 'industry': industry.trim(), 'password': '***'})}',
    );

    try {
      final response = await _client
          .post(
            uri,
            headers: headers,
            body: jsonEncode(payload),
          )
          .timeout(const Duration(seconds: 20));

      AppLogger.i(
        'API RESPONSE <- POST $uri\n'
        'Status: ${response.statusCode}\n'
        'Body: ${response.body}',
      );

      final decoded = _tryDecodeJson(response.body);
      if (response.statusCode >= 200 && response.statusCode < 300) {
        if (decoded is Map<String, dynamic>) {
          final status = decoded['status']?.toString().trim().toLowerCase();
          if (status == 'error' || status == 'failed') {
            throw ApiException(
              _extractErrorMessage(decoded, response.statusCode),
              statusCode: response.statusCode,
            );
          }
          return decoded;
        }
        return <String, dynamic>{};
      }

      final errMsg = _extractErrorMessage(decoded, response.statusCode);
      AppLogger.w(
        'Complete registration API failed (${response.statusCode}): $errMsg',
      );
      throw ApiException(errMsg, statusCode: response.statusCode);
    } on TimeoutException catch (e, st) {
      AppLogger.e(
        'Complete registration API timed out for POST $uri',
        e,
        st,
      );
      throw const ApiException(
        'Request timed out. Please check your internet connection and try again.',
        statusCode: 408,
      );
    } catch (e, st) {
      if (e is ApiException) rethrow;
      AppLogger.e(
        'Complete registration API network/exception for POST $uri',
        e,
        st,
      );
      rethrow;
    }
  }

  /// Refreshes the access token using `POST /auth/jwt/refresh/`.
  Future<AuthTokens> refreshAccessToken() async {
    final refresh = _refreshToken;
    if (refresh == null || refresh.isEmpty) {
      throw const ApiException('No refresh token available', statusCode: 401);
    }
    final uri = buildUri(jwtRefreshEndpoint);
    AppLogger.i('API REQUEST -> POST $uri (refreshing JWT access token)');
    final response = await _client
        .post(
          uri,
          headers: buildHeaders(includeAuth: false),
          body: jsonEncode({'refresh': refresh}),
        )
        .timeout(const Duration(seconds: 20));
    AppLogger.i(
      'API RESPONSE <- POST $uri\n'
      'Status: ${response.statusCode}\n'
      'Body: ${response.body}',
    );
    final decoded = _tryDecodeJson(response.body);
    if (response.statusCode >= 200 && response.statusCode < 300) {
      if (decoded is! Map<String, dynamic>) {
        throw ApiException(
          'Unexpected refresh response format',
          statusCode: response.statusCode,
        );
      }
      final nextAccess =
          (decoded['access'] ?? decoded['access_token'] ?? '').toString();
      final nextRefresh =
          (decoded['refresh'] ?? decoded['refresh_token'] ?? refresh)
              .toString();
      if (nextAccess.isEmpty) {
        throw ApiException(
          'Access token missing in refresh response',
          statusCode: response.statusCode,
        );
      }
      _accessToken = nextAccess;
      _refreshToken = nextRefresh;
      final refreshed =
          AuthTokens(accessToken: nextAccess, refreshToken: nextRefresh);
      onTokensUpdated?.call(refreshed);
      return refreshed;
    }

    if (response.statusCode == 401 || response.statusCode == 403) {
      _notifySessionExpired();
    }
    throw ApiException(
      _extractErrorMessage(decoded, response.statusCode),
      statusCode: response.statusCode,
    );
  }

  /// Requests a password reset email via `POST /auth/users/reset_password/`.
  /// Returns a server message if provided in the JSON body, or `null` for
  /// empty success responses (such as HTTP `204 No Content`).
  Future<String?> requestPasswordReset({required String email}) async {
    final uri = buildUri(resetPasswordEndpoint);
    final headers = buildHeaders(includeAuth: false);
    final payload = {'email': email.trim()};

    AppLogger.i(
      'API REQUEST -> POST $uri\n'
      'Headers: $headers\n'
      'Body: ${jsonEncode(payload)}',
    );

    try {
      final response = await _client
          .post(
            uri,
            headers: headers,
            body: jsonEncode(payload),
          )
          .timeout(const Duration(seconds: 20));

      AppLogger.i(
        'API RESPONSE <- POST $uri\n'
        'Status: ${response.statusCode}\n'
        'Body: ${response.body}',
      );

      final decoded = _tryDecodeJson(response.body);
      if (response.statusCode >= 200 && response.statusCode < 300) {
        if (decoded is Map) {
          final msg = decoded['detail'] ?? decoded['message'];
          if (msg != null && msg.toString().trim().isNotEmpty) {
            return msg.toString().trim();
          }
        }
        return null;
      }

      final errMsg = _extractErrorMessage(decoded, response.statusCode);
      AppLogger.w(
        'Password reset API failed (${response.statusCode}): $errMsg',
      );
      throw ApiException(errMsg, statusCode: response.statusCode);
    } catch (e, st) {
      if (e is ApiException) rethrow;
      AppLogger.e(
        'Password reset API network/exception for POST $uri',
        e,
        st,
      );
      rethrow;
    }
  }

  /// Sends a password reset OTP via `POST /auth/users/reset_password/`
  /// (public, no auth header). Parses `status`, `message`, `email`, and
  /// `expires_in_seconds` (e.g. `600`).
  Future<RegisterSendOtpResult> sendPasswordResetOtp({
    required String email,
  }) async {
    final uri = buildUri(resetPasswordEndpoint);
    final headers = buildHeaders(includeAuth: false);
    final payload = {'email': email.trim()};

    AppLogger.i(
      'API REQUEST -> POST $uri\n'
      'Headers: $headers\n'
      'Body: ${jsonEncode(payload)}',
    );

    try {
      final response = await _client
          .post(
            uri,
            headers: headers,
            body: jsonEncode(payload),
          )
          .timeout(const Duration(seconds: 20));

      AppLogger.i(
        'API RESPONSE <- POST $uri\n'
        'Status: ${response.statusCode}\n'
        'Body: ${response.body}',
      );

      final decoded = _tryDecodeJson(response.body);
      if (response.statusCode >= 200 && response.statusCode < 300) {
        if (decoded is Map<String, dynamic>) {
          final status = decoded['status']?.toString().trim().toLowerCase();
          if (status == 'error' || status == 'failed') {
            throw ApiException(
              _extractErrorMessage(decoded, response.statusCode),
              statusCode: response.statusCode,
            );
          }
          return RegisterSendOtpResult.fromJson(decoded);
        }
        return const RegisterSendOtpResult();
      }

      final errMsg = _extractErrorMessage(decoded, response.statusCode);
      AppLogger.w(
        'Password reset OTP API failed (${response.statusCode}): $errMsg',
      );
      throw ApiException(errMsg, statusCode: response.statusCode);
    } on TimeoutException catch (e, st) {
      AppLogger.e(
        'Password reset OTP API timed out for POST $uri',
        e,
        st,
      );
      throw const ApiException(
        'Request timed out. Please check your internet connection and try again.',
        statusCode: 408,
      );
    } catch (e, st) {
      if (e is ApiException) rethrow;
      AppLogger.e(
        'Password reset OTP API network/exception for POST $uri',
        e,
        st,
      );
      rethrow;
    }
  }

  /// Confirms a password reset via `POST /auth/users/reset_password_confirm/`
  /// (public, no auth header). Sends `uid`/`token` when returned by OTP
  /// verification, otherwise `email`/`otp`, along with `new_password` and
  /// `re_new_password`. Returns a server message if present, else `null` for
  /// empty success responses (such as HTTP `204 No Content`).
  Future<String?> confirmPasswordReset({
    String? uid,
    String? token,
    String? email,
    String? otp,
    required String newPassword,
    required String reNewPassword,
  }) async {
    final uri = buildUri(resetPasswordConfirmEndpoint);
    final headers = buildHeaders(includeAuth: false);
    final payload = <String, dynamic>{
      if (uid != null && uid.trim().isNotEmpty) 'uid': uid.trim(),
      if (token != null && token.trim().isNotEmpty) 'token': token.trim(),
      if (email != null && email.trim().isNotEmpty) 'email': email.trim(),
      if (otp != null && otp.trim().isNotEmpty) 'otp': otp.trim(),
      'new_password': newPassword,
      're_new_password': reNewPassword,
    };

    AppLogger.i(
      'API REQUEST -> POST $uri\n'
      'Headers: $headers\n'
      'Body: ${jsonEncode({if (payload.containsKey('uid')) 'uid': payload['uid'], if (payload.containsKey('token')) 'token': '***', if (payload.containsKey('email')) 'email': payload['email'], if (payload.containsKey('otp')) 'otp': '***', 'new_password': '***', 're_new_password': '***'})}',
    );

    try {
      final response = await _client
          .post(
            uri,
            headers: headers,
            body: jsonEncode(payload),
          )
          .timeout(const Duration(seconds: 20));

      AppLogger.i(
        'API RESPONSE <- POST $uri\n'
        'Status: ${response.statusCode}\n'
        'Body: ${response.body}',
      );

      final decoded = _tryDecodeJson(response.body);
      if (response.statusCode >= 200 && response.statusCode < 300) {
        if (decoded is Map) {
          final msg = decoded['detail'] ?? decoded['message'];
          if (msg != null && msg.toString().trim().isNotEmpty) {
            return msg.toString().trim();
          }
        }
        return null;
      }

      final errMsg = _extractErrorMessage(decoded, response.statusCode);
      AppLogger.w(
        'Password reset confirm API failed (${response.statusCode}): $errMsg',
      );
      throw ApiException(errMsg, statusCode: response.statusCode);
    } catch (e, st) {
      if (e is ApiException) rethrow;
      AppLogger.e(
        'Password reset confirm API network/exception for POST $uri',
        e,
        st,
      );
      rethrow;
    }
  }

  /// Confirms password reset with OTP via `POST /password-reset/confirm/`
  /// (public, no auth header). Sends `{"email", "otp", "new_password"}`.
  Future<String?> confirmPasswordResetOtp({
    required String email,
    required String otp,
    required String newPassword,
  }) async {
    final uri = buildUri(passwordResetConfirmEndpoint);
    final headers = buildHeaders(includeAuth: false);
    final payload = {
      'email': email.trim(),
      'otp': otp.trim(),
      'new_password': newPassword,
    };

    AppLogger.i(
      'API REQUEST -> POST $uri\n'
      'Headers: $headers\n'
      'Body: ${jsonEncode({'email': email.trim(), 'otp': '***', 'new_password': '***'})}',
    );

    try {
      final response = await _client
          .post(
            uri,
            headers: headers,
            body: jsonEncode(payload),
          )
          .timeout(const Duration(seconds: 20));

      AppLogger.i(
        'API RESPONSE <- POST $uri\n'
        'Status: ${response.statusCode}\n'
        'Body: ${response.body}',
      );

      final decoded = _tryDecodeJson(response.body);
      if (response.statusCode >= 200 && response.statusCode < 300) {
        if (decoded is Map) {
          final status = decoded['status']?.toString().trim().toLowerCase();
          if (status == 'error' || status == 'failed') {
            throw ApiException(
              _extractErrorMessage(decoded, response.statusCode),
              statusCode: response.statusCode,
            );
          }
          final msg = decoded['message'] ?? decoded['detail'];
          if (msg != null && msg.toString().trim().isNotEmpty) {
            return msg.toString().trim();
          }
        }
        return null;
      }

      final errMsg = _extractErrorMessage(decoded, response.statusCode);
      AppLogger.w(
        'Password reset confirm OTP API failed (${response.statusCode}): $errMsg',
      );
      throw ApiException(errMsg, statusCode: response.statusCode);
    } on TimeoutException catch (e, st) {
      AppLogger.e(
        'Password reset confirm OTP API timed out for POST $uri',
        e,
        st,
      );
      throw const ApiException(
        'Request timed out. Please check your internet connection and try again.',
        statusCode: 408,
      );
    } catch (e, st) {
      if (e is ApiException) rethrow;
      AppLogger.e(
        'Password reset confirm OTP API network/exception for POST $uri',
        e,
        st,
      );
      rethrow;
    }
  }

  /// Sends an email OTP via `POST /send-email-otp/` (public, no auth header).
  Future<String?> sendEmailOtp({required String email}) async {
    final uri = buildUri(sendEmailOtpEndpoint);
    final headers = buildHeaders(includeAuth: false);
    final payload = {'email': email.trim()};

    AppLogger.i(
      'API REQUEST -> POST $uri\n'
      'Headers: $headers\n'
      'Body: ${jsonEncode(payload)}',
    );

    try {
      final response = await _client
          .post(
            uri,
            headers: headers,
            body: jsonEncode(payload),
          )
          .timeout(const Duration(seconds: 20));

      AppLogger.i(
        'API RESPONSE <- POST $uri\n'
        'Status: ${response.statusCode}\n'
        'Body: ${response.body}',
      );

      final decoded = _tryDecodeJson(response.body);
      if (response.statusCode >= 200 && response.statusCode < 300) {
        if (decoded is Map) {
          final msg = decoded['message'] ?? decoded['detail'];
          if (msg != null && msg.toString().trim().isNotEmpty) {
            return msg.toString().trim();
          }
        }
        return null;
      }

      final errMsg = _extractErrorMessage(decoded, response.statusCode);
      AppLogger.w('Send email OTP API failed (${response.statusCode}): $errMsg');
      throw ApiException(errMsg, statusCode: response.statusCode);
    } catch (e, st) {
      if (e is ApiException) rethrow;
      AppLogger.e('Send email OTP API network/exception for POST $uri', e, st);
      rethrow;
    }
  }

  /// Checks email existence, verification, and access status via
  /// `GET /check-email/?email=<email>` (public, no auth header).
  Future<EmailCheckStatus> checkEmailStatus({required String email}) async {
    final trimmed = email.trim();
    final uri = buildUri(checkEmailEndpoint).replace(
      queryParameters: {'email': trimmed},
    );
    final headers = buildHeaders(includeAuth: false);

    AppLogger.i(
      'API REQUEST -> GET $uri\n'
      'Headers: $headers',
    );

    try {
      final response = await _client
          .get(uri, headers: headers)
          .timeout(const Duration(seconds: 20));

      AppLogger.i(
        'API RESPONSE <- GET $uri\n'
        'Status: ${response.statusCode}\n'
        'Body: ${response.body}',
      );

      final decoded = _tryDecodeJson(response.body);
      if (response.statusCode >= 200 && response.statusCode < 300) {
        if (decoded is! Map<String, dynamic>) {
          throw ApiException(
            'Unexpected email status response format',
            statusCode: response.statusCode,
          );
        }
        return EmailCheckStatus.fromJson(decoded);
      }

      final errMsg = _extractErrorMessage(decoded, response.statusCode);
      AppLogger.w('Check email API failed (${response.statusCode}): $errMsg');
      throw ApiException(errMsg, statusCode: response.statusCode);
    } catch (e, st) {
      if (e is ApiException) rethrow;
      AppLogger.e('Check email API network/exception for GET $uri', e, st);
      rethrow;
    }
  }

  /// Verifies the password reset / email OTP via `POST /verify-email-otp/`.
  /// Sends `{"email": email, "otp": otp}` and returns [VerifyEmailOtpResult]
  /// with optional `message`, `uid`, and `token`.
  Future<VerifyEmailOtpResult> verifyEmailOtp({
    required String email,
    required String otp,
  }) async {
    final uri = buildUri(verifyEmailOtpEndpoint);
    final headers = buildHeaders(includeAuth: false);
    final payload = {
      'email': email.trim(),
      'otp': otp.trim(),
    };

    AppLogger.i(
      'API REQUEST -> POST $uri\n'
      'Headers: $headers\n'
      'Body: ${jsonEncode(payload)}',
    );

    try {
      final response = await _client
          .post(
            uri,
            headers: headers,
            body: jsonEncode(payload),
          )
          .timeout(const Duration(seconds: 20));

      AppLogger.i(
        'API RESPONSE <- POST $uri\n'
        'Status: ${response.statusCode}\n'
        'Body: ${response.body}',
      );

      final decoded = _tryDecodeJson(response.body);
      if (response.statusCode >= 200 && response.statusCode < 300) {
        if (decoded is Map) {
          String? pick(dynamic value) {
            final text = value?.toString().trim() ?? '';
            return text.isEmpty ? null : text;
          }

          final status = pick(decoded['status']);
          if (status != null &&
              (status.toLowerCase() == 'error' ||
                  status.toLowerCase() == 'failed')) {
            throw ApiException(
              _extractErrorMessage(decoded, response.statusCode),
              statusCode: response.statusCode,
            );
          }

          final rawVerified = decoded['email_verified_for_registration'];
          final rawSeconds = decoded['complete_within_seconds'];
          final parsedSeconds = rawSeconds is num
              ? rawSeconds.toInt()
              : int.tryParse((rawSeconds ?? '').toString());

          return VerifyEmailOtpResult(
            status: status,
            message: pick(decoded['detail'] ?? decoded['message']),
            email: pick(decoded['email']),
            uid: pick(decoded['uid']),
            token: pick(decoded['token'] ?? decoded['reset_token']),
            emailVerifiedForRegistration:
                rawVerified is bool ? rawVerified : null,
            completeWithinSeconds:
                (parsedSeconds != null && parsedSeconds > 0)
                    ? parsedSeconds
                    : null,
          );
        }
        return const VerifyEmailOtpResult();
      }

      final errMsg = _extractErrorMessage(decoded, response.statusCode);
      AppLogger.w(
        'Verify email OTP API failed (${response.statusCode}): $errMsg',
      );
      throw ApiException(errMsg, statusCode: response.statusCode);
    } catch (e, st) {
      if (e is ApiException) rethrow;
      AppLogger.e(
        'Verify email OTP API network/exception for POST $uri',
        e,
        st,
      );
      rethrow;
    }
  }

  /// Changes the signed-in user's password via `POST /auth/users/set_password/`.
  /// Attaches the JWT `Authorization` header (with auto-refresh retry on 401)
  /// and sends `current_password`, `new_password`, and `re_new_password`.
  Future<String?> changePassword({
    required String currentPassword,
    required String newPassword,
    required String reNewPassword,
  }) async {
    final uri = buildUri(setPasswordEndpoint);
    final payload = {
      'current_password': currentPassword,
      'new_password': newPassword,
      're_new_password': reNewPassword,
    };

    AppLogger.i(
      'API REQUEST -> POST $uri\n'
      'Auth attached: $hasTokens\n'
      'Body: ${jsonEncode({'current_password': '***', 'new_password': '***', 're_new_password': '***'})}',
    );

    try {
      final response = await post(setPasswordEndpoint, body: payload);

      AppLogger.i(
        'API RESPONSE <- POST $uri\n'
        'Status: ${response.statusCode}\n'
        'Body: ${response.body}',
      );

      final decoded = _tryDecodeJson(response.body);
      if (response.statusCode >= 200 && response.statusCode < 300) {
        if (decoded is Map) {
          final msg = decoded['detail'] ?? decoded['message'];
          if (msg != null && msg.toString().trim().isNotEmpty) {
            return msg.toString().trim();
          }
        }
        return null;
      }

      final errMsg = _extractErrorMessage(decoded, response.statusCode);
      AppLogger.w(
        'Change password API failed (${response.statusCode}): $errMsg',
      );
      throw ApiException(errMsg, statusCode: response.statusCode);
    } catch (e, st) {
      if (e is ApiException) rethrow;
      AppLogger.e(
        'Change password API network/exception for POST $uri',
        e,
        st,
      );
      rethrow;
    }
  }

  /// Fetches the signed-in user's profile via `GET /auth/users/me/`.
  /// Normalizes relative `profile_picture` paths against [baseUrl].
  Future<Map<String, dynamic>> fetchCurrentUser() async {
    final uri = buildUri(currentUserEndpoint);
    AppLogger.i(
      'API REQUEST -> GET $uri (Auth attached: $hasTokens)',
    );

    try {
      final response = await get(currentUserEndpoint);
      AppLogger.i(
        'API RESPONSE <- GET $uri\n'
        'Status: ${response.statusCode}\n'
        'Body: ${response.body}',
      );

      final decoded = _tryDecodeJson(response.body);
      if (response.statusCode >= 200 && response.statusCode < 300) {
        if (decoded is! Map<String, dynamic>) {
          throw ApiException(
            'Unexpected profile response format',
            statusCode: response.statusCode,
          );
        }
        final result = Map<String, dynamic>.from(decoded);
        final rawPic = result['profile_picture'];
        if (rawPic is String) {
          final trimmed = rawPic.trim();
          if (trimmed.startsWith('/')) {
            result['profile_picture'] = buildUri(trimmed).toString();
          }
        }
        return result;
      }

      final errMsg = _extractErrorMessage(decoded, response.statusCode);
      AppLogger.w(
        'Current user API failed (${response.statusCode}): $errMsg',
      );
      throw ApiException(errMsg, statusCode: response.statusCode);
    } catch (e, st) {
      if (e is ApiException) rethrow;
      AppLogger.e(
        'Current user API network/exception for GET $uri',
        e,
        st,
      );
      rethrow;
    }
  }

  /// Updates the signed-in user's profile via `PATCH /auth/users/me/`
  /// using `multipart/form-data` with the JWT `Authorization` header.
  /// Sends provided fields (`first_name`, `last_name`, `phone`) and optional
  /// `profile_picture` file bytes.
  Future<Map<String, dynamic>> updateCurrentUserProfile({
    String? firstName,
    String? lastName,
    String? phone,
    Uint8List? profilePictureBytes,
    String profilePictureFilename = 'profile_picture.jpg',
  }) async {
    final uri = buildUri(currentUserEndpoint);
    final logFields = <String, String>{
      if (firstName != null) 'first_name': firstName.trim(),
      if (lastName != null) 'last_name': lastName.trim(),
      if (phone != null) 'phone': phone.trim(),
      if (profilePictureBytes != null && profilePictureBytes.isNotEmpty)
        'profile_picture': '<file:${profilePictureBytes.length} bytes>',
    };

    AppLogger.i(
      'API REQUEST -> PATCH $uri (multipart/form-data, Auth attached: $hasTokens)\n'
      'Fields: ${jsonEncode(logFields)}',
    );

    try {
      final response = await _sendMultipartWithAuthRetry(
        method: 'PATCH',
        uri: uri,
        createRequest: (headers) {
          final request = http.MultipartRequest('PATCH', uri);
          request.headers.addAll(headers);
          if (firstName != null) {
            request.fields['first_name'] = firstName.trim();
          }
          if (lastName != null) {
            request.fields['last_name'] = lastName.trim();
          }
          if (phone != null) {
            request.fields['phone'] = phone.trim();
          }
          if (profilePictureBytes != null && profilePictureBytes.isNotEmpty) {
            request.files.add(
              http.MultipartFile.fromBytes(
                'profile_picture',
                profilePictureBytes,
                filename: profilePictureFilename,
              ),
            );
          }
          return request;
        },
      );

      AppLogger.i(
        'API RESPONSE <- PATCH $uri\n'
        'Status: ${response.statusCode}\n'
        'Body: ${response.body}',
      );

      final decoded = _tryDecodeJson(response.body);
      if (response.statusCode >= 200 && response.statusCode < 300) {
        if (decoded is! Map<String, dynamic>) {
          return <String, dynamic>{};
        }
        final result = Map<String, dynamic>.from(decoded);
        final rawPic = result['profile_picture'];
        if (rawPic is String) {
          final trimmed = rawPic.trim();
          if (trimmed.startsWith('/')) {
            result['profile_picture'] = buildUri(trimmed).toString();
          }
        }
        return result;
      }

      final errMsg = _extractErrorMessage(decoded, response.statusCode);
      AppLogger.w(
        'Profile update API failed (${response.statusCode}): $errMsg',
      );
      throw ApiException(errMsg, statusCode: response.statusCode);
    } catch (e, st) {
      if (e is ApiException) rethrow;
      AppLogger.e(
        'Profile update API network/exception for PATCH $uri',
        e,
        st,
      );
      rethrow;
    }
  }

  /// Creates an employee via `POST /users/` using `multipart/form-data`
  /// with the JWT `Authorization` header.
  Future<Map<String, dynamic>> createEmployee({
    required String email,
    required String password,
    required String phone,
    required String firstName,
    required String lastName,
    required bool isActive,
    Uint8List? profilePictureBytes,
    String profilePictureFilename = 'profile.jpg',
  }) async {
    final uri = buildUri(usersEndpoint);
    final logFields = <String, String>{
      'email': email.trim(),
      'password': '***',
      'phone': phone.trim(),
      'first_name': firstName.trim(),
      'last_name': lastName.trim(),
      'is_active': isActive ? 'true' : 'false',
      if (profilePictureBytes != null && profilePictureBytes.isNotEmpty)
        'profile_picture': '<file:${profilePictureBytes.length} bytes>',
    };

    AppLogger.i(
      'API REQUEST -> POST $uri (multipart/form-data, Auth attached: $hasTokens)\n'
      'Fields: ${jsonEncode(logFields)}',
    );

    try {
      final response = await _sendMultipartWithAuthRetry(
        method: 'POST',
        uri: uri,
        createRequest: (headers) {
          final request = http.MultipartRequest('POST', uri);
          request.headers.addAll(headers);
          request.fields['email'] = email.trim();
          request.fields['password'] = password;
          request.fields['phone'] = phone.trim();
          request.fields['first_name'] = firstName.trim();
          request.fields['last_name'] = lastName.trim();
          request.fields['is_active'] = isActive ? 'true' : 'false';
          if (profilePictureBytes != null && profilePictureBytes.isNotEmpty) {
            request.files.add(
              http.MultipartFile.fromBytes(
                'profile_picture',
                profilePictureBytes,
                filename: profilePictureFilename,
              ),
            );
          }
          return request;
        },
      );

      AppLogger.i(
        'API RESPONSE <- POST $uri\n'
        'Status: ${response.statusCode}\n'
        'Body: ${response.body}',
      );

      final decoded = _tryDecodeJson(response.body);
      if (response.statusCode >= 200 && response.statusCode < 300) {
        if (decoded is! Map<String, dynamic>) {
          return <String, dynamic>{};
        }
        final result = Map<String, dynamic>.from(decoded);
        final rawPic = result['profile_picture'];
        if (rawPic is String) {
          final trimmed = rawPic.trim();
          if (trimmed.startsWith('/')) {
            result['profile_picture'] = buildUri(trimmed).toString();
          }
        }
        return result;
      }

      final errMsg = _extractErrorMessage(decoded, response.statusCode);
      AppLogger.w(
        'Create employee API failed (${response.statusCode}): $errMsg',
      );
      throw ApiException(errMsg, statusCode: response.statusCode);
    } catch (e, st) {
      if (e is ApiException) rethrow;
      AppLogger.e(
        'Create employee API network/exception for POST $uri',
        e,
        st,
      );
      rethrow;
    }
  }

  /// Fetches the employee/user directory via `GET /users/`
  /// with the JWT `Authorization` header.
  Future<List<Map<String, dynamic>>> fetchUsers() async {
    final uri = buildUri(usersEndpoint);
    AppLogger.i('API REQUEST -> GET $uri (Auth attached: $hasTokens)');

    try {
      final response = await get(usersEndpoint);
      AppLogger.i(
        'API RESPONSE <- GET $uri\n'
        'Status: ${response.statusCode}\n'
        'Body: ${response.body}',
      );

      final decoded = _tryDecodeJson(response.body);
      if (response.statusCode >= 200 && response.statusCode < 300) {
        final rawList = decoded is List
            ? decoded
            : (decoded is Map<String, dynamic>
                ? (decoded['results'] ??
                    decoded['users'] ??
                    decoded['data'] ??
                    const [])
                : const []);
        if (rawList is! List) {
          throw ApiException('Unexpected employee list response format');
        }
        return rawList.whereType<Map>().map((raw) {
          final item = Map<String, dynamic>.from(raw);
          final rawPic = item['profile_picture'];
          if (rawPic is String) {
            final trimmed = rawPic.trim();
            if (trimmed.startsWith('/')) {
              item['profile_picture'] = buildUri(trimmed).toString();
            }
          }
          return item;
        }).toList();
      }

      final errMsg = _extractErrorMessage(decoded, response.statusCode);
      AppLogger.w(
        'Employee list API failed (${response.statusCode}): $errMsg',
      );
      throw ApiException(errMsg, statusCode: response.statusCode);
    } catch (e, st) {
      if (e is ApiException) rethrow;
      AppLogger.e(
        'Employee list API network/exception for GET $uri',
        e,
        st,
      );
      rethrow;
    }
  }

  /// Fetches custom field definitions via `GET /custom-fields/` with the
  /// JWT `Authorization` header. Supports both raw array and paginated
  /// `{"results": [...]}` responses.
  Future<List<Map<String, dynamic>>> fetchCustomFields() async {
    final uri = buildUri(customFieldsEndpoint);
    AppLogger.i(
      'API REQUEST -> GET $uri (Auth attached: $hasTokens)',
    );

    try {
      final response = await get(customFieldsEndpoint);
      AppLogger.i(
        'API RESPONSE <- GET $uri\n'
        'Status: ${response.statusCode}\n'
        'Body: ${response.body}',
      );

      final decoded = _tryDecodeJson(response.body);
      if (response.statusCode >= 200 && response.statusCode < 300) {
        final List<dynamic> items;
        if (decoded is List) {
          items = decoded;
        } else if (decoded is Map && decoded['results'] is List) {
          items = decoded['results'] as List<dynamic>;
        } else {
          items = const [];
        }
        return items
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList();
      }

      final errMsg = _extractErrorMessage(decoded, response.statusCode);
      AppLogger.w(
        'Custom fields API failed (${response.statusCode}): $errMsg',
      );
      throw ApiException(errMsg, statusCode: response.statusCode);
    } catch (e, st) {
      if (e is ApiException) rethrow;
      AppLogger.e(
        'Custom fields API network/exception for GET $uri',
        e,
        st,
      );
      rethrow;
    }
  }

  /// Creates a custom field definition via `POST /custom-fields/` with the
  /// JWT `Authorization` header. Superusers may pass [clientId].
  Future<Map<String, dynamic>> createCustomField({
    required String fieldKey,
    required String fieldLabel,
    required String fieldType,
    String entityType = 'lead',
    bool isRequired = false,
    bool isActive = true,
    int sortOrder = 10,
    String? sectionName,
    List<Map<String, dynamic>> options = const [],
    int? clientId,
  }) async {
    final uri = buildUri(customFieldsEndpoint);
    final payload = <String, dynamic>{
      'entity_type': entityType,
      'field_key': fieldKey.trim(),
      'field_label': fieldLabel.trim(),
      'field_type': fieldType.trim(),
      'is_required': isRequired,
      'is_active': isActive,
      'sort_order': sortOrder,
      if (sectionName != null && sectionName.trim().isNotEmpty)
        'section_name': sectionName.trim(),
      if (options.isNotEmpty) 'options': options,
      'client_id': ?clientId,
    };

    AppLogger.i(
      'API REQUEST -> POST $uri (Auth attached: $hasTokens)\n'
      'Body: ${jsonEncode(payload)}',
    );

    try {
      final response = await post(customFieldsEndpoint, body: payload);
      AppLogger.i(
        'API RESPONSE <- POST $uri\n'
        'Status: ${response.statusCode}\n'
        'Body: ${response.body}',
      );

      final decoded = _tryDecodeJson(response.body);
      if (response.statusCode >= 200 && response.statusCode < 300) {
        if (decoded is Map<String, dynamic>) {
          return decoded;
        }
        return <String, dynamic>{};
      }

      final errMsg = _extractErrorMessage(decoded, response.statusCode);
      AppLogger.w(
        'Create custom field API failed (${response.statusCode}): $errMsg',
      );
      throw ApiException(errMsg, statusCode: response.statusCode);
    } catch (e, st) {
      if (e is ApiException) rethrow;
      AppLogger.e(
        'Create custom field API network/exception for POST $uri',
        e,
        st,
      );
      rethrow;
    }
  }

  /// Fetches a single custom field definition via `GET /custom-fields/{id}/`
  /// with the JWT `Authorization` header.
  Future<Map<String, dynamic>> fetchCustomField(String id) async {
    final endpoint = '$customFieldsEndpoint${id.trim()}/';
    final uri = buildUri(endpoint);
    AppLogger.i(
      'API REQUEST -> GET $uri (Auth attached: $hasTokens)',
    );

    try {
      final response = await get(endpoint);
      AppLogger.i(
        'API RESPONSE <- GET $uri\n'
        'Status: ${response.statusCode}\n'
        'Body: ${response.body}',
      );

      final decoded = _tryDecodeJson(response.body);
      if (response.statusCode >= 200 && response.statusCode < 300) {
        if (decoded is! Map<String, dynamic>) {
          throw ApiException(
            'Unexpected custom field response format',
            statusCode: response.statusCode,
          );
        }
        return decoded;
      }

      final errMsg = _extractErrorMessage(decoded, response.statusCode);
      AppLogger.w(
        'Get custom field API failed (${response.statusCode}): $errMsg',
      );
      throw ApiException(errMsg, statusCode: response.statusCode);
    } catch (e, st) {
      if (e is ApiException) rethrow;
      AppLogger.e(
        'Get custom field API network/exception for GET $uri',
        e,
        st,
      );
      rethrow;
    }
  }

  /// Updates a custom field definition via `PATCH /custom-fields/{id}/`
  /// with the JWT `Authorization` header.
  Future<Map<String, dynamic>> updateCustomField(
    String id, {
    required Map<String, dynamic> fields,
  }) async {
    final endpoint = '$customFieldsEndpoint${id.trim()}/';
    final uri = buildUri(endpoint);
    AppLogger.i(
      'API REQUEST -> PATCH $uri (Auth attached: $hasTokens)\n'
      'Body: ${jsonEncode(fields)}',
    );

    try {
      final response = await patch(endpoint, body: fields);
      AppLogger.i(
        'API RESPONSE <- PATCH $uri\n'
        'Status: ${response.statusCode}\n'
        'Body: ${response.body}',
      );

      final decoded = _tryDecodeJson(response.body);
      if (response.statusCode >= 200 && response.statusCode < 300) {
        if (decoded is Map<String, dynamic>) {
          return decoded;
        }
        return <String, dynamic>{};
      }

      final errMsg = _extractErrorMessage(decoded, response.statusCode);
      AppLogger.w(
        'Update custom field API failed (${response.statusCode}): $errMsg',
      );
      throw ApiException(errMsg, statusCode: response.statusCode);
    } catch (e, st) {
      if (e is ApiException) rethrow;
      AppLogger.e(
        'Update custom field API network/exception for PATCH $uri',
        e,
        st,
      );
      rethrow;
    }
  }

  /// Deletes or archives a custom field definition via
  /// `DELETE /custom-fields/{id}/` with the JWT `Authorization` header.
  /// Returns `null` for `204 No Content` (deleted), or the archived field
  /// JSON object for `200 OK`.
  Future<Map<String, dynamic>?> deleteCustomField(String id) async {
    final endpoint = '$customFieldsEndpoint${id.trim()}/';
    final uri = buildUri(endpoint);
    AppLogger.i(
      'API REQUEST -> DELETE $uri (Auth attached: $hasTokens)',
    );

    try {
      final response = await delete(endpoint);
      AppLogger.i(
        'API RESPONSE <- DELETE $uri\n'
        'Status: ${response.statusCode}\n'
        'Body: ${response.body}',
      );

      final decoded = _tryDecodeJson(response.body);
      if (response.statusCode >= 200 && response.statusCode < 300) {
        if (decoded is Map<String, dynamic>) {
          return decoded;
        }
        return null;
      }

      final errMsg = _extractErrorMessage(decoded, response.statusCode);
      AppLogger.w(
        'Delete custom field API failed (${response.statusCode}): $errMsg',
      );
      throw ApiException(errMsg, statusCode: response.statusCode);
    } catch (e, st) {
      if (e is ApiException) rethrow;
      AppLogger.e(
        'Delete custom field API network/exception for DELETE $uri',
        e,
        st,
      );
      rethrow;
    }
  }

  /// Updates a custom field's active/archived flags via
  /// `PATCH /custom-fields/{id}/status/` with the JWT `Authorization` header.
  Future<Map<String, dynamic>> updateCustomFieldStatus(
    String id, {
    required bool isActive,
    bool isArchived = false,
  }) async {
    final endpoint = '$customFieldsEndpoint${id.trim()}/status/';
    final uri = buildUri(endpoint);
    final payload = {
      'is_active': isActive,
      'is_archived': isArchived,
    };
    AppLogger.i(
      'API REQUEST -> PATCH $uri (Auth attached: $hasTokens)\n'
      'Body: ${jsonEncode(payload)}',
    );

    try {
      final response = await patch(endpoint, body: payload);
      AppLogger.i(
        'API RESPONSE <- PATCH $uri\n'
        'Status: ${response.statusCode}\n'
        'Body: ${response.body}',
      );

      final decoded = _tryDecodeJson(response.body);
      if (response.statusCode >= 200 && response.statusCode < 300) {
        if (decoded is Map<String, dynamic>) {
          return decoded;
        }
        return <String, dynamic>{};
      }

      final errMsg = _extractErrorMessage(decoded, response.statusCode);
      AppLogger.w(
        'Custom field status API failed (${response.statusCode}): $errMsg',
      );
      throw ApiException(errMsg, statusCode: response.statusCode);
    } catch (e, st) {
      if (e is ApiException) rethrow;
      AppLogger.e(
        'Custom field status API network/exception for PATCH $uri',
        e,
        st,
      );
      rethrow;
    }
  }

  /// Fetches leads via `GET /leads/` (optional `?status=...` filter) with
  /// the JWT `Authorization` header. Supports both paginated `results` and
  /// raw array responses.
  Future<List<Map<String, dynamic>>> fetchLeads({String? status}) async {
    final trimmedStatus = status?.trim().toLowerCase();
    final queryParams =
        (trimmedStatus != null &&
                trimmedStatus.isNotEmpty &&
                trimmedStatus != 'all')
            ? <String, String>{'status': trimmedStatus}
            : null;
    final uri = buildUri(leadsEndpoint, queryParameters: queryParams);
    AppLogger.i(
      'API REQUEST -> GET $uri (Auth attached: $hasTokens)',
    );

    try {
      final response = await get(
        leadsEndpoint,
        queryParameters: queryParams,
      );
      AppLogger.i(
        'API RESPONSE <- GET $uri\n'
        'Status: ${response.statusCode}\n'
        'Body: ${response.body}',
      );

      final decoded = _tryDecodeJson(response.body);
      if (response.statusCode >= 200 && response.statusCode < 300) {
        final List<dynamic> items;
        if (decoded is List) {
          items = decoded;
        } else if (decoded is Map) {
          final candidate =
              decoded['results'] ?? decoded['data'] ?? decoded['leads'];
          items = candidate is List ? candidate : const [];
        } else {
          items = const [];
        }
        return items
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList();
      }

      final errMsg = _extractErrorMessage(decoded, response.statusCode);
      AppLogger.w('List leads API failed (${response.statusCode}): $errMsg');
      throw ApiException(errMsg, statusCode: response.statusCode);
    } catch (e, st) {
      if (e is ApiException) rethrow;
      AppLogger.e('List leads API network/exception for GET $uri', e, st);
      rethrow;
    }
  }

  /// Creates a lead via `POST /leads/` with the JWT `Authorization` header.
  /// Superusers may pass [clientId].
  Future<Map<String, dynamic>> createLead({
    required String companyName,
    required String name,
    required String phone,
    String? customerEmail,
    String? address,
    double? latitude,
    double? longitude,
    String? locationAddress,
    String? remarks,
    Map<String, dynamic> customFields = const {},
    int? clientId,
  }) async {
    final uri = buildUri(leadsEndpoint);
    final payload = <String, dynamic>{
      'company_name': companyName.trim(),
      'name': name.trim(),
      'phone': phone.trim(),
      if (customerEmail != null && customerEmail.trim().isNotEmpty)
        'customer_email': customerEmail.trim(),
      if (address != null && address.trim().isNotEmpty)
        'address': address.trim(),
      'latitude': ?latitude,
      'longitude': ?longitude,
      if (locationAddress != null && locationAddress.trim().isNotEmpty)
        'location_address': locationAddress.trim(),
      if (remarks != null && remarks.trim().isNotEmpty)
        'remarks': remarks.trim(),
      if (customFields.isNotEmpty) 'custom_fields': customFields,
      'client_id': ?clientId,
    };

    AppLogger.i(
      'API REQUEST -> POST $uri (Auth attached: $hasTokens)\n'
      'Body: ${jsonEncode(payload)}',
    );

    try {
      final response = await post(leadsEndpoint, body: payload);
      AppLogger.i(
        'API RESPONSE <- POST $uri\n'
        'Status: ${response.statusCode}\n'
        'Body: ${response.body}',
      );

      final decoded = _tryDecodeJson(response.body);
      if (response.statusCode >= 200 && response.statusCode < 300) {
        if (decoded is Map<String, dynamic>) {
          return decoded;
        }
        return <String, dynamic>{};
      }

      final errMsg = _extractErrorMessage(decoded, response.statusCode);
      AppLogger.w('Create lead API failed (${response.statusCode}): $errMsg');
      throw ApiException(errMsg, statusCode: response.statusCode);
    } catch (e, st) {
      if (e is ApiException) rethrow;
      AppLogger.e('Create lead API network/exception for POST $uri', e, st);
      rethrow;
    }
  }

  /// Fetches a single lead (including embedded `followups`) via
  /// `GET /leads/{id}/` with the JWT `Authorization` header.
  Future<Map<String, dynamic>> fetchLead(String id) async {
    final endpoint = '$leadsEndpoint${id.trim()}/';
    final uri = buildUri(endpoint);
    AppLogger.i(
      'API REQUEST -> GET $uri (Auth attached: $hasTokens)',
    );

    try {
      final response = await get(endpoint);
      AppLogger.i(
        'API RESPONSE <- GET $uri\n'
        'Status: ${response.statusCode}\n'
        'Body: ${response.body}',
      );

      final decoded = _tryDecodeJson(response.body);
      if (response.statusCode >= 200 && response.statusCode < 300) {
        if (decoded is! Map<String, dynamic>) {
          throw ApiException(
            'Unexpected lead detail response format',
            statusCode: response.statusCode,
          );
        }
        return decoded;
      }

      final errMsg = _extractErrorMessage(decoded, response.statusCode);
      AppLogger.w('Get lead API failed (${response.statusCode}): $errMsg');
      throw ApiException(errMsg, statusCode: response.statusCode);
    } catch (e, st) {
      if (e is ApiException) rethrow;
      AppLogger.e('Get lead API network/exception for GET $uri', e, st);
      rethrow;
    }
  }

  /// Updates a lead via `PATCH /leads/{id}/` with the JWT `Authorization` header.
  Future<Map<String, dynamic>> updateLead(
    String id, {
    required Map<String, dynamic> fields,
  }) async {
    final endpoint = '$leadsEndpoint${id.trim()}/';
    final uri = buildUri(endpoint);
    AppLogger.i(
      'API REQUEST -> PATCH $uri (Auth attached: $hasTokens)\n'
      'Body: ${jsonEncode(fields)}',
    );

    try {
      final response = await patch(endpoint, body: fields);
      AppLogger.i(
        'API RESPONSE <- PATCH $uri\n'
        'Status: ${response.statusCode}\n'
        'Body: ${response.body}',
      );

      final decoded = _tryDecodeJson(response.body);
      if (response.statusCode >= 200 && response.statusCode < 300) {
        if (decoded is Map<String, dynamic>) {
          return decoded;
        }
        return <String, dynamic>{};
      }

      final errMsg = _extractErrorMessage(decoded, response.statusCode);
      AppLogger.w('Update lead API failed (${response.statusCode}): $errMsg');
      throw ApiException(errMsg, statusCode: response.statusCode);
    } catch (e, st) {
      if (e is ApiException) rethrow;
      AppLogger.e('Update lead API network/exception for PATCH $uri', e, st);
      rethrow;
    }
  }

  /// Deletes a lead via `DELETE /leads/{id}/` with the JWT `Authorization` header.
  Future<void> deleteLead(String id) async {
    final endpoint = '$leadsEndpoint${id.trim()}/';
    final uri = buildUri(endpoint);
    AppLogger.i(
      'API REQUEST -> DELETE $uri (Auth attached: $hasTokens)',
    );

    try {
      final response = await delete(endpoint);
      AppLogger.i(
        'API RESPONSE <- DELETE $uri\n'
        'Status: ${response.statusCode}\n'
        'Body: ${response.body}',
      );

      if (response.statusCode >= 200 && response.statusCode < 300) {
        return;
      }

      final decoded = _tryDecodeJson(response.body);
      final errMsg = _extractErrorMessage(decoded, response.statusCode);
      AppLogger.w('Delete lead API failed (${response.statusCode}): $errMsg');
      throw ApiException(errMsg, statusCode: response.statusCode);
    } catch (e, st) {
      if (e is ApiException) rethrow;
      AppLogger.e('Delete lead API network/exception for DELETE $uri', e, st);
      rethrow;
    }
  }

  /// Scans a business card image via `POST /leads/scan-card/`
  /// (`multipart/form-data`, field name `image`, max 5 MB) with the JWT
  /// `Authorization` header.
  Future<CardScanResult> scanBusinessCard({
    required Uint8List imageBytes,
    String filename = 'business_card.jpg',
  }) async {
    if (imageBytes.isEmpty) {
      throw const ApiException('Please select a valid card image.');
    }
    if (imageBytes.length > maxScanCardBytes) {
      throw const ApiException('Image exceeds the 5 MB limit.');
    }

    final uri = buildUri(scanCardEndpoint);
    AppLogger.i(
      'API REQUEST -> POST $uri (multipart/form-data, image=${imageBytes.length} bytes, Auth attached: $hasTokens)',
    );

    try {
      final response = await _sendMultipartWithAuthRetry(
        method: 'POST',
        uri: uri,
        createRequest: (headers) {
          final request = http.MultipartRequest('POST', uri);
          request.headers.addAll(headers);
          request.files.add(
            http.MultipartFile.fromBytes(
              'image',
              imageBytes,
              filename: filename,
            ),
          );
          return request;
        },
      );

      AppLogger.i(
        'API RESPONSE <- POST $uri\n'
        'Status: ${response.statusCode}\n'
        'Body: ${response.body}',
      );

      final decoded = _tryDecodeJson(response.body);
      if (response.statusCode >= 200 && response.statusCode < 300) {
        if (decoded is! Map<String, dynamic>) {
          throw ApiException(
            'Unexpected scan card response format',
            statusCode: response.statusCode,
          );
        }
        return CardScanResult.fromJson(decoded);
      }

      final errMsg = response.statusCode == 503
          ? ((decoded is Map &&
                  (decoded['detail'] ?? decoded['message']) != null)
              ? (decoded['detail'] ?? decoded['message']).toString()
              : 'Card scanner service is temporarily unavailable. Please try again later.')
          : _extractErrorMessage(decoded, response.statusCode);
      AppLogger.w('Scan card API failed (${response.statusCode}): $errMsg');
      throw ApiException(errMsg, statusCode: response.statusCode);
    } catch (e, st) {
      if (e is ApiException) rethrow;
      AppLogger.e('Scan card API network/exception for POST $uri', e, st);
      rethrow;
    }
  }

  /// Fetches dashboard statistics via `GET /dashboard/stats/` with the JWT
  /// `Authorization` header.
  Future<Map<String, dynamic>> fetchDashboardStats() async {
    final uri = buildUri(dashboardStatsEndpoint);
    AppLogger.i('API REQUEST -> GET $uri (Auth attached: $hasTokens)');

    try {
      final response = await get(dashboardStatsEndpoint);
      AppLogger.i(
        'API RESPONSE <- GET $uri\n'
        'Status: ${response.statusCode}\n'
        'Body: ${response.body}',
      );

      final decoded = _tryDecodeJson(response.body);
      if (response.statusCode >= 200 && response.statusCode < 300) {
        if (decoded is! Map<String, dynamic>) {
          throw ApiException(
            'Unexpected dashboard stats response format',
            statusCode: response.statusCode,
          );
        }
        return decoded;
      }

      final errMsg = _extractErrorMessage(decoded, response.statusCode);
      AppLogger.w(
        'Dashboard stats API failed (${response.statusCode}): $errMsg',
      );
      throw ApiException(errMsg, statusCode: response.statusCode);
    } catch (e, st) {
      if (e is ApiException) rethrow;
      AppLogger.e(
        'Dashboard stats API network/exception for GET $uri',
        e,
        st,
      );
      rethrow;
    }
  }

  /// Fetches the signed-in user's own leads via `GET /leads/my-leads/`
  /// with the JWT `Authorization` header.
  Future<List<Map<String, dynamic>>> fetchMyLeads() async {
    return _fetchLeadsList(myLeadsEndpoint, label: 'My leads');
  }

  /// Fetches the signed-in user's team leads via `GET /leads/team-leads/`
  /// with the JWT `Authorization` header.
  Future<List<Map<String, dynamic>>> fetchTeamLeads() async {
    return _fetchLeadsList(teamLeadsEndpoint, label: 'Team leads');
  }

  Future<List<Map<String, dynamic>>> _fetchLeadsList(
    String endpoint, {
    required String label,
  }) async {
    final uri = buildUri(endpoint);
    AppLogger.i('API REQUEST -> GET $uri (Auth attached: $hasTokens)');

    try {
      final response = await get(endpoint);
      AppLogger.i(
        'API RESPONSE <- GET $uri\n'
        'Status: ${response.statusCode}\n'
        'Body: ${response.body}',
      );

      final decoded = _tryDecodeJson(response.body);
      if (response.statusCode >= 200 && response.statusCode < 300) {
        final List<dynamic> items;
        if (decoded is List) {
          items = decoded;
        } else if (decoded is Map && decoded['results'] is List) {
          items = decoded['results'] as List<dynamic>;
        } else {
          items = const [];
        }
        return items
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList();
      }

      final errMsg = _extractErrorMessage(decoded, response.statusCode);
      AppLogger.w('$label API failed (${response.statusCode}): $errMsg');
      throw ApiException(errMsg, statusCode: response.statusCode);
    } catch (e, st) {
      if (e is ApiException) rethrow;
      AppLogger.e('$label API network/exception for GET $uri', e, st);
      rethrow;
    }
  }

  /// Maps child users to a parent user via `POST /map-parent-children/`
  /// with the JWT `Authorization` header.
  /// Payload format: `{"parent_id": "4", "children_ids": [5, 6, 7]}`.
  Future<Map<String, dynamic>> mapParentChildren({
    required String parentId,
    required List<int> childrenIds,
  }) async {
    final uri = buildUri(mapParentChildrenEndpoint);
    final payload = {
      'parent_id': parentId.trim(),
      'children_ids': childrenIds,
    };

    AppLogger.i(
      'API REQUEST -> POST $uri (Auth attached: $hasTokens)\n'
      'Body: ${jsonEncode(payload)}',
    );

    try {
      final response = await post(mapParentChildrenEndpoint, body: payload);
      AppLogger.i(
        'API RESPONSE <- POST $uri\n'
        'Status: ${response.statusCode}\n'
        'Body: ${response.body}',
      );

      final decoded = _tryDecodeJson(response.body);
      if (response.statusCode >= 200 && response.statusCode < 300) {
        if (decoded is Map<String, dynamic>) {
          return decoded;
        }
        return <String, dynamic>{};
      }

      final errMsg = _extractErrorMessage(decoded, response.statusCode);
      AppLogger.w('Map users API failed (${response.statusCode}): $errMsg');
      throw ApiException(errMsg, statusCode: response.statusCode);
    } catch (e, st) {
      if (e is ApiException) rethrow;
      AppLogger.e('Map users API network/exception for POST $uri', e, st);
      rethrow;
    }
  }

  /// Unmaps child users from a parent user via `POST /unmap-parent-children/`
  /// with the JWT `Authorization` header.
  /// Payload format: `{"parent_id": "4", "children_ids": [5, 6, 7]}`.
  Future<Map<String, dynamic>> unmapParentChildren({
    required String parentId,
    required List<int> childrenIds,
  }) async {
    final uri = buildUri(unmapParentChildrenEndpoint);
    final payload = {
      'parent_id': parentId.trim(),
      'children_ids': childrenIds,
    };

    AppLogger.i(
      'API REQUEST -> POST $uri (Auth attached: $hasTokens)\n'
      'Body: ${jsonEncode(payload)}',
    );

    try {
      final response = await post(unmapParentChildrenEndpoint, body: payload);
      AppLogger.i(
        'API RESPONSE <- POST $uri\n'
        'Status: ${response.statusCode}\n'
        'Body: ${response.body}',
      );

      final decoded = _tryDecodeJson(response.body);
      if (response.statusCode >= 200 && response.statusCode < 300) {
        if (decoded is Map<String, dynamic>) {
          return decoded;
        }
        return <String, dynamic>{};
      }

      final errMsg = _extractErrorMessage(decoded, response.statusCode);
      AppLogger.w('Unmap users API failed (${response.statusCode}): $errMsg');
      throw ApiException(errMsg, statusCode: response.statusCode);
    } catch (e, st) {
      if (e is ApiException) rethrow;
      AppLogger.e('Unmap users API network/exception for POST $uri', e, st);
      rethrow;
    }
  }

  /// Fetches mappings for a single parent via `GET /list-mappings/{parentId}/`
  /// with the JWT `Authorization` header.
  Future<Map<String, dynamic>> fetchParentMappings(String parentId) async {
    final endpoint = '$listMappingsEndpoint${parentId.trim()}/';
    final uri = buildUri(endpoint);
    AppLogger.i('API REQUEST -> GET $uri (Auth attached: $hasTokens)');

    try {
      final response = await get(endpoint);
      AppLogger.i(
        'API RESPONSE <- GET $uri\n'
        'Status: ${response.statusCode}\n'
        'Body: ${response.body}',
      );

      final decoded = _tryDecodeJson(response.body);
      if (response.statusCode >= 200 && response.statusCode < 300) {
        if (decoded is Map<String, dynamic>) {
          return decoded;
        }
        return <String, dynamic>{};
      }

      final errMsg = _extractErrorMessage(decoded, response.statusCode);
      AppLogger.w(
        'List parent mappings API failed (${response.statusCode}): $errMsg',
      );
      throw ApiException(errMsg, statusCode: response.statusCode);
    } catch (e, st) {
      if (e is ApiException) rethrow;
      AppLogger.e(
        'List parent mappings API network/exception for GET $uri',
        e,
        st,
      );
      rethrow;
    }
  }

  /// Fetches all parent-child mappings via `GET /list-all-mappings/`
  /// with the JWT `Authorization` header. Safely handles array, paginated
  /// `results`, or single-object responses.
  Future<List<Map<String, dynamic>>> fetchAllMappings() async {
    final uri = buildUri(listAllMappingsEndpoint);
    AppLogger.i('API REQUEST -> GET $uri (Auth attached: $hasTokens)');

    try {
      final response = await get(listAllMappingsEndpoint);
      AppLogger.i(
        'API RESPONSE <- GET $uri\n'
        'Status: ${response.statusCode}\n'
        'Body: ${response.body}',
      );

      final decoded = _tryDecodeJson(response.body);
      if (response.statusCode >= 200 && response.statusCode < 300) {
        if (decoded is List) {
          return decoded
              .whereType<Map>()
              .map((e) => Map<String, dynamic>.from(e))
              .toList();
        }
        if (decoded is Map && decoded['results'] is List) {
          return (decoded['results'] as List)
              .whereType<Map>()
              .map((e) => Map<String, dynamic>.from(e))
              .toList();
        }
        if (decoded is Map &&
            (decoded.containsKey('parent') ||
                decoded.containsKey('parent_id'))) {
          return [Map<String, dynamic>.from(decoded)];
        }
        return const [];
      }

      final errMsg = _extractErrorMessage(decoded, response.statusCode);
      AppLogger.w(
        'List all mappings API failed (${response.statusCode}): $errMsg',
      );
      throw ApiException(errMsg, statusCode: response.statusCode);
    } catch (e, st) {
      if (e is ApiException) rethrow;
      AppLogger.e(
        'List all mappings API network/exception for GET $uri',
        e,
        st,
      );
      rethrow;
    }
  }

  /// Creates a lead follow-up via `POST /lead-followups/` with the JWT
  /// `Authorization` header. Sends `latitude` and `longitude` as strings.
  Future<Map<String, dynamic>> createLeadFollowUp({
    required String leadId,
    required String subject,
    required DateTime followupDate,
    String followupType = 'call',
    String remarks = '',
    String status = 'pending',
    String outcome = '',
    DateTime? nextFollowupDate,
    String? latitude,
    String? longitude,
    String? locationAddress,
    bool sendParentEmails = true,
  }) async {
    final uri = buildUri(leadFollowUpsEndpoint);
    final payload = <String, dynamic>{
      'lead_id': leadId.trim(),
      'followup_type': followupType.trim(),
      'subject': subject.trim(),
      'remarks': remarks.trim(),
      'status': status.trim().toLowerCase(),
      'outcome': outcome.trim(),
      'followup_date': followupDate.toUtc().toIso8601String(),
      if (nextFollowupDate != null)
        'next_followup_date': nextFollowupDate.toUtc().toIso8601String(),
      if (latitude != null && latitude.trim().isNotEmpty)
        'latitude': latitude.trim(),
      if (longitude != null && longitude.trim().isNotEmpty)
        'longitude': longitude.trim(),
      if (locationAddress != null && locationAddress.trim().isNotEmpty)
        'location_address': locationAddress.trim(),
      'send_parent_emails': sendParentEmails,
    };

    AppLogger.i(
      'API REQUEST -> POST $uri (Auth attached: $hasTokens)\n'
      'Body: ${jsonEncode(payload)}',
    );

    try {
      final response = await post(leadFollowUpsEndpoint, body: payload);
      AppLogger.i(
        'API RESPONSE <- POST $uri\n'
        'Status: ${response.statusCode}\n'
        'Body: ${response.body}',
      );

      final decoded = _tryDecodeJson(response.body);
      if (response.statusCode >= 200 && response.statusCode < 300) {
        if (decoded is Map<String, dynamic>) {
          return decoded;
        }
        return <String, dynamic>{};
      }

      final errMsg = _extractErrorMessage(decoded, response.statusCode);
      AppLogger.w(
        'Create followup API failed (${response.statusCode}): $errMsg',
      );
      throw ApiException(errMsg, statusCode: response.statusCode);
    } catch (e, st) {
      if (e is ApiException) rethrow;
      AppLogger.e(
        'Create followup API network/exception for POST $uri',
        e,
        st,
      );
      rethrow;
    }
  }

  /// Fetches follow-ups for a lead via `GET /lead-followups?lead={leadId}`
  /// with the JWT `Authorization` header.
  Future<List<Map<String, dynamic>>> fetchLeadFollowUps(String leadId) async {
    final endpoint =
        '/lead-followups?lead=${Uri.encodeQueryComponent(leadId.trim())}';
    final uri = buildUri(endpoint);
    AppLogger.i('API REQUEST -> GET $uri (Auth attached: $hasTokens)');

    try {
      final response = await get(endpoint);
      AppLogger.i(
        'API RESPONSE <- GET $uri\n'
        'Status: ${response.statusCode}\n'
        'Body: ${response.body}',
      );

      final decoded = _tryDecodeJson(response.body);
      if (response.statusCode >= 200 && response.statusCode < 300) {
        final List<dynamic> items;
        if (decoded is List) {
          items = decoded;
        } else if (decoded is Map && decoded['results'] is List) {
          items = decoded['results'] as List<dynamic>;
        } else {
          items = const [];
        }
        return items
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList();
      }

      final errMsg = _extractErrorMessage(decoded, response.statusCode);
      AppLogger.w('List followups API failed (${response.statusCode}): $errMsg');
      throw ApiException(errMsg, statusCode: response.statusCode);
    } catch (e, st) {
      if (e is ApiException) rethrow;
      AppLogger.e('List followups API network/exception for GET $uri', e, st);
      rethrow;
    }
  }

  Future<http.Response> get(
    String endpoint, {
    Map<String, dynamic>? queryParameters,
  }) {
    final uri = buildUri(endpoint, queryParameters: queryParameters);
    return _sendWithAuthRetry(
      method: 'GET',
      uri: uri,
      request: (headers) => _client.get(uri, headers: headers),
    );
  }

  Future<http.Response> post(String endpoint, {Object? body}) {
    final uri = buildUri(endpoint);
    final encoded = body == null || body is String ? body : jsonEncode(body);
    return _sendWithAuthRetry(
      method: 'POST',
      uri: uri,
      request: (headers) => _client.post(uri, headers: headers, body: encoded),
    );
  }

  Future<http.Response> put(String endpoint, {Object? body}) {
    final uri = buildUri(endpoint);
    final encoded = body == null || body is String ? body : jsonEncode(body);
    return _sendWithAuthRetry(
      method: 'PUT',
      uri: uri,
      request: (headers) => _client.put(uri, headers: headers, body: encoded),
    );
  }

  Future<http.Response> patch(String endpoint, {Object? body}) {
    final uri = buildUri(endpoint);
    final encoded = body == null || body is String ? body : jsonEncode(body);
    return _sendWithAuthRetry(
      method: 'PATCH',
      uri: uri,
      request: (headers) => _client.patch(uri, headers: headers, body: encoded),
    );
  }

  Future<http.Response> delete(String endpoint) {
    final uri = buildUri(endpoint);
    return _sendWithAuthRetry(
      method: 'DELETE',
      uri: uri,
      request: (headers) => _client.delete(uri, headers: headers),
    );
  }

  Future<http.Response> _sendWithAuthRetry({
    required String method,
    required Uri uri,
    required Future<http.Response> Function(Map<String, String> headers) request,
  }) async {
    final headers = buildHeaders(includeAuth: true);
    AppLogger.i(
      'API REQUEST -> $method $uri\n'
      'Auth attached: ${headers.containsKey('Authorization')}',
    );
    var response = await request(headers).timeout(const Duration(seconds: 20));
    AppLogger.i(
      'API RESPONSE <- $method $uri\n'
      'Status: ${response.statusCode}\n'
      'Body: ${response.body}',
    );
    if (response.statusCode == 401) {
      if (_refreshToken != null && _refreshToken!.isNotEmpty) {
        await refreshAccessToken();
        final refreshedHeaders = buildHeaders(includeAuth: true);
        AppLogger.i('API RETRY -> $method $uri with refreshed token');
        response = await request(refreshedHeaders).timeout(
          const Duration(seconds: 20),
        );
        AppLogger.i(
          'API RETRY RESPONSE <- $method $uri\n'
          'Status: ${response.statusCode}\n'
          'Body: ${response.body}',
        );
        if (response.statusCode == 401) {
          _notifySessionExpired();
        }
      } else {
        _notifySessionExpired();
      }
    }
    return response;
  }

  Future<http.Response> _sendMultipartWithAuthRetry({
    required String method,
    required Uri uri,
    required http.MultipartRequest Function(Map<String, String> headers)
        createRequest,
  }) async {
    Map<String, String> multipartHeaders() {
      final headers = <String, String>{'Accept': 'application/json'};
      if (_accessToken != null && _accessToken!.isNotEmpty) {
        headers['Authorization'] = '$authHeaderPrefix $_accessToken';
      }
      return headers;
    }

    final initialHeaders = multipartHeaders();
    AppLogger.d(
      'API MULTIPART REQUEST -> $method $uri (Auth attached: ${initialHeaders.containsKey('Authorization')})',
    );
    var streamed = await _client
        .send(createRequest(initialHeaders))
        .timeout(const Duration(seconds: 30));
    var response = await http.Response.fromStream(streamed);
    AppLogger.d('API MULTIPART RESPONSE <- $method $uri (${response.statusCode})');

    if (response.statusCode == 401) {
      if (_refreshToken != null && _refreshToken!.isNotEmpty) {
        await refreshAccessToken();
        final refreshedHeaders = multipartHeaders();
        AppLogger.d('API MULTIPART RETRY -> $method $uri with refreshed token');
        streamed = await _client
            .send(createRequest(refreshedHeaders))
            .timeout(const Duration(seconds: 30));
        response = await http.Response.fromStream(streamed);
        AppLogger.d(
          'API MULTIPART RETRY RESPONSE <- $method $uri (${response.statusCode})',
        );
        if (response.statusCode == 401) {
          _notifySessionExpired();
        }
      } else {
        _notifySessionExpired();
      }
    }
    return response;
  }

  /// Safely decodes a JSON response body and throws [ApiException] if non-2xx.
  dynamic decodeJsonResponse(http.Response response) {
    final decoded = _tryDecodeJson(response.body);
    if (response.statusCode >= 200 && response.statusCode < 300) {
      return decoded;
    }
    throw ApiException(
      _extractErrorMessage(decoded, response.statusCode),
      statusCode: response.statusCode,
    );
  }

  static dynamic _tryDecodeJson(String body) {
    if (body.trim().isEmpty) return null;
    try {
      return jsonDecode(body);
    } catch (_) {
      return null;
    }
  }

  static String _extractErrorMessage(dynamic decoded, int statusCode) {
    if (decoded is Map) {
      if (decoded['detail'] != null &&
          decoded['detail'].toString().trim().isNotEmpty) {
        return decoded['detail'].toString().trim();
      }
      if (decoded['message'] != null &&
          decoded['message'].toString().trim().isNotEmpty) {
        return decoded['message'].toString().trim();
      }
      if (decoded['error'] is String &&
          decoded['error'].toString().trim().isNotEmpty) {
        return decoded['error'].toString().trim();
      }
      if (decoded['error'] is Map) {
        final nested = _extractErrorMessage(decoded['error'], statusCode);
        if (nested != 'Request failed ($statusCode)') return nested;
      }
      if (decoded['errors'] is Map) {
        final nested = _extractErrorMessage(decoded['errors'], statusCode);
        if (nested != 'Request failed ($statusCode)') return nested;
      }
      if (decoded['non_field_errors'] is List &&
          (decoded['non_field_errors'] as List).isNotEmpty) {
        return (decoded['non_field_errors'] as List).first.toString();
      }
      for (final entry in decoded.entries) {
        if (entry.key.toString().toLowerCase() == 'status') continue;
        final value = entry.value;
        if (value is List && value.isNotEmpty) {
          return value.first.toString();
        }
        if (value is Map) {
          final nested = _extractErrorMessage(value, statusCode);
          if (nested != 'Request failed ($statusCode)') return nested;
        }
        if (value is String && value.trim().isNotEmpty) {
          return value.trim();
        }
      }
    }
    return 'Request failed ($statusCode)';
  }
}
