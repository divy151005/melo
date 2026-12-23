import 'dart:convert';
import 'package:http/http.dart' as http;
import '../models/subscription_models.dart';
import 'melo_api_client.dart';

class AuthSession {
  const AuthSession({required this.accessToken, required this.user});
  final String accessToken;
  final AuthUser user;
}

class AuthApiClient {
  AuthApiClient({http.Client? client}) : _http = client ?? http.Client();

  final http.Client _http;
  static const Duration _timeout = Duration(seconds: 45);

  String _extractError(http.Response resp, String fallback) {
    try {
      final decoded = jsonDecode(resp.body);
      if (decoded is Map && decoded['detail'] is String) {
        return decoded['detail'] as String;
      }
    } catch (_) {}
    return fallback;
  }

  Future<AuthSession> register({
    required String email,
    required String password,
  }) async {
    final uri = Uri.parse('${MeloServerConfig.baseUrl}/api/auth/register');
    final resp = await _http
        .post(
          uri,
          headers: const {'Content-Type': 'application/json'},
          body: jsonEncode({'email': email.trim(), 'password': password}),
        )
        .timeout(_timeout);

    if (resp.statusCode != 201 && resp.statusCode != 200) {
      throw ApiException(
        _extractError(resp, 'Could not create your account right now.'),
        statusCode: resp.statusCode,
      );
    }
    final json = jsonDecode(resp.body) as Map<String, dynamic>;
    return AuthSession(
      accessToken: json['access_token'] as String,
      user: AuthUser.fromJson(json['user'] as Map<String, dynamic>),
    );
  }

  Future<AuthSession> login({
    required String email,
    required String password,
  }) async {
    final uri = Uri.parse('${MeloServerConfig.baseUrl}/api/auth/login');
    final resp = await _http
        .post(
          uri,
          headers: const {'Content-Type': 'application/json'},
          body: jsonEncode({'email': email.trim(), 'password': password}),
        )
        .timeout(_timeout);

    if (resp.statusCode != 200) {
      throw ApiException(
        _extractError(resp, 'Could not sign you in. Please check your details.'),
        statusCode: resp.statusCode,
      );
    }
    final json = jsonDecode(resp.body) as Map<String, dynamic>;
    return AuthSession(
      accessToken: json['access_token'] as String,
      user: AuthUser.fromJson(json['user'] as Map<String, dynamic>),
    );
  }

  Future<AuthUser> me(String accessToken) async {
    final uri = Uri.parse('${MeloServerConfig.baseUrl}/api/auth/me');
    final resp = await _http
        .get(uri, headers: {'Authorization': 'Bearer $accessToken'})
        .timeout(_timeout);
    if (resp.statusCode != 200) {
      throw ApiException(
        _extractError(resp, 'Session expired. Please sign in again.'),
        statusCode: resp.statusCode,
      );
    }
    return AuthUser.fromJson(jsonDecode(resp.body) as Map<String, dynamic>);
  }

  void dispose() {
    _http.close();
  }
}
