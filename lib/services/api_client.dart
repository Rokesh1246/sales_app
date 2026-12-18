import 'dart:convert';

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

  final http.Client _client;
  final String baseUrl;
  final String authHeaderPrefix;

  String? _accessToken;
  String? _refreshToken;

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
  }

  void clearTokens() {
    _accessToken = null;
    _refreshToken = null;
  }

  Uri buildUri(String endpoint) {
    final normalizedBase =
        baseUrl.endsWith('/') ? baseUrl.substring(0, baseUrl.length - 1) : baseUrl;
    final normalizedPath =
        endpoint.startsWith('/') ? endpoint : '/$endpoint';
    return Uri.parse('$normalizedBase$normalizedPath');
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
      return AuthTokens(accessToken: nextAccess, refreshToken: nextRefresh);
    }

    clearTokens();
    throw ApiException(
      _extractErrorMessage(decoded, response.statusCode),
      statusCode: response.statusCode,
    );
  }

  Future<http.Response> get(String endpoint) {
    final uri = buildUri(endpoint);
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
    AppLogger.d(
      'API REQUEST -> $method $uri (Auth attached: ${headers.containsKey('Authorization')})',
    );
    var response = await request(headers).timeout(const Duration(seconds: 20));
    AppLogger.d('API RESPONSE <- $method $uri (${response.statusCode})');
    if (response.statusCode == 401 &&
        _refreshToken != null &&
        _refreshToken!.isNotEmpty) {
      await refreshAccessToken();
      final refreshedHeaders = buildHeaders(includeAuth: true);
      AppLogger.d('API RETRY -> $method $uri with refreshed token');
      response = await request(refreshedHeaders).timeout(
        const Duration(seconds: 20),
      );
      AppLogger.d('API RETRY RESPONSE <- $method $uri (${response.statusCode})');
    }
    return response;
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
      if (decoded['detail'] != null) {
        return decoded['detail'].toString();
      }
      if (decoded['message'] != null) {
        return decoded['message'].toString();
      }
      if (decoded['non_field_errors'] is List &&
          (decoded['non_field_errors'] as List).isNotEmpty) {
        return (decoded['non_field_errors'] as List).first.toString();
      }
      for (final value in decoded.values) {
        if (value is List && value.isNotEmpty) {
          return value.first.toString();
        }
        if (value is String && value.isNotEmpty) {
          return value;
        }
      }
    }
    return 'Request failed ($statusCode)';
  }
}
