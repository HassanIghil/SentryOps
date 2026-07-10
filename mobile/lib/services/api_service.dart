import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

class ApiService {
  static const String _tokenKey = 'auth_token';
  static const String _baseUrlKey = 'base_url';

  late final Dio _dio;

  ApiService() {
    _dio = Dio(BaseOptions(
      connectTimeout: const Duration(seconds: 10),
      receiveTimeout: const Duration(seconds: 30),
      headers: {'Accept': 'application/json'},
    ));
    _restoreSession();
  }

  String get defaultBaseUrl =>
      kIsWeb ? 'http://127.0.0.1:8080' : 'http://10.0.2.2:8080';

  Future<String> get baseUrl async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(_baseUrlKey) ?? defaultBaseUrl;
  }

  Future<void> setBaseUrl(String url) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_baseUrlKey, url);
  }

  Future<void> _restoreSession() async {
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString(_tokenKey);
    if (token != null) {
      _dio.options.headers['Authorization'] = 'Bearer $token';
    }
  }

  Future<bool> login(String email, String password) async {
    final url = await baseUrl;
    try {
      final res = await _dio.post('$url/api/auth/login', data: {
        'email': email,
        'password': password,
      });
      final token = res.data['token'] as String?;
      if (token != null) {
        _dio.options.headers['Authorization'] = 'Bearer $token';
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString(_tokenKey, token);
        return true;
      }
      return false;
    } on DioException {
      return false;
    }
  }

  Future<void> logout() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_tokenKey);
    _dio.options.headers.remove('Authorization');
  }

  Future<List<Map<String, dynamic>>> getServers() async {
    final url = await baseUrl;
    final res = await _dio.get('$url/api/servers');
    return List<Map<String, dynamic>>.from(res.data as List);
  }

  Future<Map<String, dynamic>> getStats({int days = 7}) async {
    final url = await baseUrl;
    final res = await _dio.get('$url/api/sync-logs/stats', queryParameters: {'days': days});
    return res.data as Map<String, dynamic>;
  }

  Future<List<Map<String, dynamic>>> getThresholds() async {
    final url = await baseUrl;
    final res = await _dio.get('$url/api/alert-thresholds');
    return List<Map<String, dynamic>>.from(res.data as List);
  }

  Future<void> createThreshold(Map<String, dynamic> data) async {
    final url = await baseUrl;
    await _dio.post('$url/api/alert-thresholds', data: data);
  }

  Future<void> updateThreshold(int id, Map<String, dynamic> data) async {
    final url = await baseUrl;
    await _dio.put('$url/api/alert-thresholds/$id', data: data);
  }

  Future<void> deleteThreshold(int id) async {
    final url = await baseUrl;
    await _dio.delete('$url/api/alert-thresholds/$id');
  }

  Future<List<Map<String, dynamic>>> getServerSyncLogs(int serverId) async {
    final url = await baseUrl;
    final res = await _dio.get('$url/api/servers/$serverId/sync-logs');
    return List<Map<String, dynamic>>.from(res.data as List);
  }

  // AI insights service (separate port)
  Future<String> get _aiBaseUrl async {
    final base = await baseUrl;
    return base.replaceFirst(':8080', ':8001');
  }

  Future<Map<String, dynamic>> getAiSummary({int days = 30}) async {
    final url = await _aiBaseUrl;
    try {
      final res = await _dio.get('$url/insights/summary', queryParameters: {'days': days});
      return res.data as Map<String, dynamic>;
    } on DioException {
      return {};
    }
  }

  Future<Map<String, dynamic>> getAiForecast() async {
    final url = await _aiBaseUrl;
    try {
      final res = await _dio.get('$url/insights/forecast');
      return res.data as Map<String, dynamic>;
    } on DioException {
      return {};
    }
  }
}
