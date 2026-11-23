import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import '../models/app_user.dart';
import 'api_client.dart';

class AuthSession extends ChangeNotifier {
  AuthSession(this.api);

  static const _tokenKey = 'jwt_access_token';
  final ApiClient api;
  final FlutterSecureStorage _storage = const FlutterSecureStorage();

  AppUser? user;
  bool initialized = false;

  Future<void> restore() async {
    final token = await _storage.read(key: _tokenKey);
    if (token != null) {
      api.token = token;
      try {
        user = AppUser.fromJson(
          Map<String, dynamic>.from(await api.get('/auth/me') as Map),
        );
      } catch (_) {
        await _storage.delete(key: _tokenKey);
        api.token = null;
      }
    }
    initialized = true;
    notifyListeners();
  }

  Future<void> login(String identifier, String password) async {
    final response = Map<String, dynamic>.from(
      await api.post('/auth/login', {
        'identifier': identifier.trim(),
        'password': password,
      }) as Map,
    );
    api.token = response['accessToken'] as String;
    user = AppUser.fromJson(Map<String, dynamic>.from(response['user'] as Map));
    await _storage.write(key: _tokenKey, value: api.token);
    notifyListeners();
  }

  Future<Map<String, dynamic>> beginFirstAccess(
    String enrollment,
    String birthDate,
  ) async {
    return Map<String, dynamic>.from(
      await api.post('/auth/first-access', {
        'enrollment': enrollment.trim(),
        'birthDate': birthDate,
      }) as Map,
    );
  }

  Future<void> completeRegistration({
    required String setupToken,
    required String email,
    required String password,
  }) async {
    final response = Map<String, dynamic>.from(
      await api.post('/auth/complete-registration', {
        'setupToken': setupToken,
        'email': email.trim().toLowerCase(),
        'password': password,
      }) as Map,
    );
    api.token = response['accessToken'] as String;
    user = AppUser.fromJson(Map<String, dynamic>.from(response['user'] as Map));
    await _storage.write(key: _tokenKey, value: api.token);
    notifyListeners();
  }

  Future<void> logout() async {
    await _storage.delete(key: _tokenKey);
    api.token = null;
    user = null;
    notifyListeners();
  }
}
