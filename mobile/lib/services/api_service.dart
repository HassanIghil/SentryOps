import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'connectivity_service.dart';

/// Result of validating a previously stored session token.
enum SessionStatus { valid, invalid, offline }

class LoginResult {
  final bool success;
  final String? token;
  final bool requiresTwoFactor;
  final String? partialToken;
  final Map<String, dynamic>? user;
  final String? error;

  LoginResult({
    required this.success,
    this.token,
    this.requiresTwoFactor = false,
    this.partialToken,
    this.user,
    this.error,
  });
}

class ApiService {
  static const String _tokenKey = 'auth_token';
  static const String _baseUrlKey = 'base_url';
  static const String _configuredBaseUrl = String.fromEnvironment(
    'API_BASE_URL',
  );

  static const FlutterSecureStorage _secure = FlutterSecureStorage();

  late final Dio _dio;
  late final Future<void> _sessionReady;

  Map<String, dynamic>? _userCache;
  Future<void>? _userRefreshInFlight;

  ApiService() {
    _dio = Dio(
      BaseOptions(
        connectTimeout: const Duration(seconds: 10),
        receiveTimeout: const Duration(seconds: 30),
        headers: {'Accept': 'application/json'},
      ),
    );
    _dio.interceptors.add(
      InterceptorsWrapper(
        onResponse: (response, handler) {
          ConnectivityService.instance.reportOnline();
          handler.next(response);
        },
        onError: (e, handler) {
          // Only network-level failures (no valid HTTP response) mean the
          // server is unreachable; HTTP errors like 401/500 are not.
          if (e.response == null) {
            ConnectivityService.instance.reportOffline();
          }
          handler.next(e);
        },
      ),
    );
    _sessionReady = _restoreSession();
  }

  String get defaultBaseUrl {
    if (_configuredBaseUrl.trim().isNotEmpty) {
      return _configuredBaseUrl.trim().replaceFirst(RegExp(r'/$'), '');
    }
    return kIsWeb ? 'http://127.0.0.1:8000' : 'http://192.168.31.103:8000';
    }

  Future<String> get baseUrl async {
    if (_configuredBaseUrl.trim().isNotEmpty) return defaultBaseUrl;
    final prefs = await SharedPreferences.getInstance();
    final saved = prefs.getString(_baseUrlKey);
    if (saved == null || saved.trim().isEmpty) return defaultBaseUrl;

    final parsed = Uri.tryParse(saved);
    if (!kIsWeb &&
        parsed != null &&
        (parsed.host == 'localhost' || parsed.host == '127.0.0.1')) {
      return defaultBaseUrl;
    }
    return saved.replaceFirst(RegExp(r'/$'), '');
  }

  Future<void> setBaseUrl(String url) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_baseUrlKey, url);
  }

  bool get hasToken => _dio.options.headers.containsKey('Authorization');

  /// The user payload from the last successful fetch or login, or null if
  /// the session has not loaded it yet. Never hits the network.
  Map<String, dynamic>? get cachedUser => _userCache;

  /// Completes when the persisted session (if any) has been restored into
  /// the request headers.
  Future<void> get sessionReady => _sessionReady;

  Future<void> _restoreSession() async {
    final token = await _readToken();
    if (token != null) {
      _dio.options.headers['Authorization'] = 'Bearer $token';
    }
  }

  /// Read the token from secure storage, migrating a token that a previous
  /// app version stored in plain SharedPreferences.
  Future<String?> _readToken() async {
    String? token;
    try {
      token = await _secure.read(key: _tokenKey);
    } catch (_) {
      token = null;
    }
    if (token != null && token.isNotEmpty) return token;

    final prefs = await SharedPreferences.getInstance();
    final legacy = prefs.getString(_tokenKey);
    if (legacy != null && legacy.isNotEmpty) {
      await _writeToken(legacy);
      await prefs.remove(_tokenKey);
      return legacy;
    }
    return null;
  }

  Future<void> _writeToken(String token) async {
    try {
      await _secure.write(key: _tokenKey, value: token);
    } catch (_) {
      // Secure storage unavailable (rare); keep the token in memory only.
    }
  }

  Future<void> _clearToken() async {
    try {
      await _secure.delete(key: _tokenKey);
    } catch (_) {}
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_tokenKey);
    _dio.options.headers.remove('Authorization');
  }

  /// Validate the stored session token against the server:
  /// - [SessionStatus.valid]: token accepted (200)
  /// - [SessionStatus.invalid]: token rejected (401/403) -> cleared
  /// - [SessionStatus.offline]: server unreachable -> token kept
  Future<SessionStatus> checkSession() async {
    await _sessionReady;
    if (!hasToken) return SessionStatus.invalid;
    final url = await baseUrl;
    try {
      final res = await _dio.get(
        '$url/api/auth/user',
        options: Options(
          sendTimeout: const Duration(seconds: 8),
          receiveTimeout: const Duration(seconds: 8),
        ),
      );
      return res.statusCode == 200
          ? SessionStatus.valid
          : SessionStatus.invalid;
    } on DioException catch (e) {
      final status = e.response?.statusCode;
      if (status == 401 || status == 403) {
        _userCache = null;
        await _clearToken();
        return SessionStatus.invalid;
      }
      // Anything else (timeout, connection refused, 5xx) is an
      // infrastructure problem, not a dead session.
      return SessionStatus.offline;
    }
  }

  List<Map<String, dynamic>> _listFromResponse(dynamic body) {
    if (body is Map<String, dynamic> && body['data'] is List) {
      return List<Map<String, dynamic>>.from(body['data'] as List);
    }
    return List<Map<String, dynamic>>.from(body as List);
  }

  Future<LoginResult> login(String email, String password) async {
    final url = await baseUrl;
    try {
      final res = await _dio.post(
        '$url/api/auth/login',
        data: {'email': email, 'password': password},
      );
      final data = res.data as Map<String, dynamic>;

      if (data['requires_two_factor'] == true) {
        return LoginResult(
          success: true,
          requiresTwoFactor: true,
          partialToken: data['partial_token'] as String?,
        );
      }

      final token = data['token'] as String?;
      if (token != null) {
        _dio.options.headers['Authorization'] = 'Bearer $token';
        await _writeToken(token);
        _userCache = data['user'] as Map<String, dynamic>?;
        return LoginResult(
          success: true,
          token: token,
          user: data['user'] as Map<String, dynamic>?,
        );
      }
      return LoginResult(success: false, error: 'Invalid credentials.');
    } on DioException catch (e) {
      final message = e.response?.data?['message'] ?? 'Invalid email or password.';
      return LoginResult(success: false, error: message);
    }
  }

  Future<LoginResult> twoFactorChallenge(String partialToken, String code) async {
    final url = await baseUrl;
    try {
      final res = await _dio.post(
        '$url/api/auth/two-factor-challenge',
        data: {'partial_token': partialToken, 'code': code},
      );
      final data = res.data as Map<String, dynamic>;
      final token = data['token'] as String?;
      if (token != null) {
        _dio.options.headers['Authorization'] = 'Bearer $token';
        await _writeToken(token);
        _userCache = data['user'] as Map<String, dynamic>?;
        return LoginResult(
          success: true,
          token: token,
          user: data['user'] as Map<String, dynamic>?,
        );
      }
      return LoginResult(success: false, error: 'Invalid code.');
    } on DioException catch (e) {
      final message = e.response?.data?['message'] ?? 'Invalid code.';
      return LoginResult(success: false, error: message);
    }
  }

  Future<LoginResult> twoFactorRecovery(String partialToken, String recoveryCode) async {
    final url = await baseUrl;
    try {
      final res = await _dio.post(
        '$url/api/auth/two-factor-recovery',
        data: {'partial_token': partialToken, 'recovery_code': recoveryCode},
      );
      final data = res.data as Map<String, dynamic>;
      final token = data['token'] as String?;
      if (token != null) {
        _dio.options.headers['Authorization'] = 'Bearer $token';
        await _writeToken(token);
        _userCache = data['user'] as Map<String, dynamic>?;
        return LoginResult(
          success: true,
          token: token,
          user: data['user'] as Map<String, dynamic>?,
        );
      }
      return LoginResult(success: false, error: 'Invalid recovery code.');
    } on DioException catch (e) {
      final message = e.response?.data?['errors']?['recovery_code']?[0] ?? 'Invalid recovery code.';
      return LoginResult(success: false, error: message);
    }
  }

  Future<Map<String, dynamic>?> getUser() async {
    final cached = _userCache;
    if (cached != null) {
      // Return the cache instantly; refresh in the background so profile
      // details (e.g. email verification) stay fresh without blocking UI.
      _userRefreshInFlight ??= _fetchUser().then<void>((_) {
        _userRefreshInFlight = null;
      }).catchError((Object _) {
        _userRefreshInFlight = null;
      });
      return cached;
    }
    return _fetchUser();
  }

  Future<Map<String, dynamic>?> _fetchUser() async {
    if (!hasToken) return _userCache;
    await _sessionReady;
    final url = await baseUrl;
    try {
      final res = await _dio.get('$url/api/auth/user');
      final user = res.data['user'] as Map<String, dynamic>?;
      if (user != null) _userCache = user;
      return user;
    } on DioException {
      // Keep whatever cache exists (or null) rather than failing the caller.
      return _userCache;
    }
  }

  Future<Map<String, dynamic>> forgotPassword(String email) async {
    final url = await baseUrl;
    try {
      final res = await _dio.post(
        '$url/api/auth/forgot-password',
        data: {'email': email},
      );
      return res.data as Map<String, dynamic>;
    } on DioException {
      return {'message': 'Failed to send reset email.'};
    }
  }

  Future<String?> resetPassword(String email, String token, String password) async {
    final url = await baseUrl;
    try {
      await _dio.post(
        '$url/api/auth/reset-password',
        data: {
          'email': email,
          'token': token,
          'password': password,
          'password_confirmation': password,
        },
      );
      return null;
    } on DioException catch (e) {
      final message = e.response?.data?['message'] ?? 'Reset failed.';
      return message;
    }
  }

  Future<String?> changePassword(String currentPassword, String newPassword) async {
    await _sessionReady;
    final url = await baseUrl;
    try {
      await _dio.post(
        '$url/api/auth/change-password',
        data: {
          'current_password': currentPassword,
          'password': newPassword,
          'password_confirmation': newPassword,
        },
      );
      return null;
    } on DioException catch (e) {
      return e.response?.data?['errors']?['current_password']?[0] ??
          e.response?.data?['errors']?['password']?[0] ??
          e.response?.data?['message'] ??
          'Password change failed.';
    }
  }

  Future<void> setPushAlertsEnabled(bool enabled) async {
    await _sessionReady;
    final url = await baseUrl;
    try {
      final res = await _dio.post(
        '$url/api/auth/settings/push-alerts',
        data: {'enabled': enabled},
      );
      final user = res.data?['user'] as Map<String, dynamic>?;
      if (user != null) _userCache = user;
    } on DioException {
      // Best effort; the local SharedPreferences cache stays authoritative
      // until the next successful sync.
    }
  }

  Future<bool> resendVerification(String email) async {
    final url = await baseUrl;
    try {
      await _dio.post('$url/api/auth/resend-verification', data: {'email': email});
      return true;
    } on DioException {
      return false;
    }
  }

  Future<String?> verifyEmail(String email, String code) async {
    final url = await baseUrl;
    try {
      await _dio.post('$url/api/auth/verify-email', data: {'email': email, 'code': code});
      return null;
    } on DioException catch (e) {
      return e.response?.data?['message'] ?? 'Verification failed.';
    }
  }

  Future<void> logout() async {
    _userCache = null;
    await _clearToken();
  }

  Future<void> registerDevice(String token, String platform) async {
    await _sessionReady;
    final url = await baseUrl;
    try {
      await _dio.post('$url/api/devices/register', data: {
        'token': token,
        'platform': platform,
      });
    } on DioException {
      // Registration is best-effort; ignore failures.
    }
  }

  Future<void> unregisterDevice(String token) async {
    await _sessionReady;
    final url = await baseUrl;
    try {
      await _dio.post('$url/api/devices/unregister', data: {'token': token});
    } on DioException {
      // Best-effort cleanup.
    }
  }

  Future<List<Map<String, dynamic>>> getServers() async {
    await _sessionReady;
    final url = await baseUrl;
    final res = await _dio.get('$url/api/servers');
    return _listFromResponse(res.data);
  }

  Future<Map<String, dynamic>> getStats({int days = 7}) async {
    await _sessionReady;
    final url = await baseUrl;
    final res = await _dio.get(
      '$url/api/sync-logs/stats',
      queryParameters: {'days': days},
    );
    return res.data as Map<String, dynamic>;
  }

  Future<List<Map<String, dynamic>>> getThresholds() async {
    await _sessionReady;
    final url = await baseUrl;
    final res = await _dio.get('$url/api/alert-thresholds');
    return _listFromResponse(res.data);
  }

  Future<void> createThreshold(Map<String, dynamic> data) async {
    await _sessionReady;
    final url = await baseUrl;
    await _dio.post('$url/api/alert-thresholds', data: data);
  }

  Future<void> updateThreshold(int id, Map<String, dynamic> data) async {
    await _sessionReady;
    final url = await baseUrl;
    await _dio.put('$url/api/alert-thresholds/$id', data: data);
  }

  Future<void> deleteThreshold(int id) async {
    await _sessionReady;
    final url = await baseUrl;
    await _dio.delete('$url/api/alert-thresholds/$id');
  }

  Future<List<Map<String, dynamic>>> getServerSyncLogs(int serverId) async {
    await _sessionReady;
    final url = await baseUrl;
    final res = await _dio.get('$url/api/servers/$serverId/sync-logs');
    return _listFromResponse(res.data);
  }

  Future<List<Map<String, dynamic>>> getNotifications() async {
    await _sessionReady;
    final url = await baseUrl;
    final res = await _dio.get('$url/api/notifications');
    return _listFromResponse(res.data);
  }

  Future<void> markAllNotificationsRead() async {
    await _sessionReady;
    final url = await baseUrl;
    await _dio.post('$url/api/notifications/read-all');
  }

  Future<void> clearNotifications() async {
    await _sessionReady;
    final url = await baseUrl;
    await _dio.delete('$url/api/notifications/clear');
  }

  // AI insights service (separate port)
  Future<String> get _aiBaseUrl async {
    final base = await baseUrl;
    return base.replaceFirst(RegExp(r':\d+'), ':8001');
  }

  Future<Map<String, dynamic>> getAiSummary({int days = 30}) async {
    await _sessionReady;
    final url = await _aiBaseUrl;
    final res = await _dio.get(
      '$url/insights/summary',
      queryParameters: {'days': days},
    );
    return res.data as Map<String, dynamic>;
  }

  Future<Map<String, dynamic>> getAiForecast() async {
    await _sessionReady;
    final url = await _aiBaseUrl;
    final res = await _dio.get('$url/insights/forecast');
    return res.data as Map<String, dynamic>;
  }

  // ---------------------------------------------------------------------------
  // AI recommendation actions – call Laravel backend, NOT ai-service
  // ---------------------------------------------------------------------------

  Future<bool> applyRecommendation(String recommendationId) async {
    await _sessionReady;
    final url = await baseUrl;
    try {
      await _dio.post('$url/api/ai/recommendations/$recommendationId/apply');
      return true;
    } on DioException {
      return false;
    }
  }

  Future<bool> ignoreRecommendation(String recommendationId) async {
    await _sessionReady;
    final url = await baseUrl;
    try {
      await _dio.post('$url/api/ai/recommendations/$recommendationId/ignore');
      return true;
    } on DioException {
      return false;
    }
  }

  Future<bool> rateRecommendation(
    String recommendationId, {
    int? rating,
    bool? wasHelpful,
    String? comment,
  }) async {
    await _sessionReady;
    final url = await baseUrl;
    try {
      final data = <String, dynamic>{};
      if (rating != null) data['rating'] = rating;
      if (wasHelpful != null) data['was_helpful'] = wasHelpful;
      if (comment != null) data['comment'] = comment;
      await _dio.post(
        '$url/api/ai/recommendations/$recommendationId/feedback',
        data: data,
      );
      return true;
    } on DioException {
      return false;
    }
  }

  Future<List<Map<String, dynamic>>> getRecommendations({
    int? serverId,
    String? status,
  }) async {
    await _sessionReady;
    final url = await baseUrl;
    try {
      final params = <String, dynamic>{};
      if (serverId != null) params['server_id'] = serverId;
      if (status != null) params['status'] = status;
      final res = await _dio.get(
        '$url/api/ai/recommendations',
        queryParameters: params,
      );
      return _listFromResponse(res.data);
    } on DioException {
      return [];
    }
  }

  Future<Map<String, dynamic>> getAiPerformance() async {
    await _sessionReady;
    final url = await baseUrl;
    try {
      final res = await _dio.get('$url/api/ai/performance');
      return res.data as Map<String, dynamic>;
    } on DioException {
      return {};
    }
  }

  Future<bool> whitelistAnomaly(
    int serverId,
    String metric,
    String operator,
    double value,
    String reason,
  ) async {
    await _sessionReady;
    final url = await baseUrl;
    try {
      await _dio.post(
        '$url/api/ai/whitelist',
        data: {
          'server_id': serverId,
          'metric': metric,
          'operator': operator,
          'value': value,
          'reason': reason,
        },
      );
      return true;
    } on DioException {
      return false;
    }
  }
}
