import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import '../models/app_user.dart';
import 'api_client.dart';
import 'server_waker.dart';

class AuthSession extends ChangeNotifier {
  AuthSession(this.api, {ServerWaker? waker})
      : waker = waker ?? ServerWaker(api) {
    api.onSessionExpired = _expire;
  }

  static const _tokenKey = 'jwt_access_token';
  final ApiClient api;
  final ServerWaker waker;
  final FlutterSecureStorage _storage = const FlutterSecureStorage();

  AppUser? user;
  bool initialized = false;

  /// Há um login guardado, mas o servidor não respondeu para conferir.
  bool waitingConnection = false;

  /// Recado para a tela de entrada, como o de sessão vencida.
  String? notice;

  Future<void> restore() async {
    final token = await _storage.read(key: _tokenKey);
    if (token == null) {
      waitingConnection = false;
      initialized = true;
      notifyListeners();
      // Acorda o servidor enquanto a pessoa digita.
      unawaited(waker.wake());
      return;
    }
    api.token = token;
    waitingConnection = !await waker.wake();
    if (!waitingConnection) {
      try {
        user = AppUser.fromJson(
          Map<String, dynamic>.from(await api.get('/auth/me') as Map),
        );
      } on ApiException catch (error) {
        // Só o 401 diz que o login não vale mais; nesse caso o _expire já
        // limpou tudo. Os outros erros são do servidor, então o login fica.
        waitingConnection = error.statusCode != 401;
      } catch (_) {
        waitingConnection = true;
      }
    }
    initialized = true;
    notifyListeners();
  }

  /// Botão "Tentar de novo" da tela sem conexão.
  Future<void> retry() {
    initialized = false;
    notifyListeners();
    return restore();
  }

  void _expire() {
    if (api.token == null) return;
    notice = 'Sua sessão venceu. Entre de novo para continuar.';
    unawaited(_clear());
  }

  Future<void> _clear() async {
    api.token = null;
    user = null;
    waitingConnection = false;
    notifyListeners();
    await _storage.delete(key: _tokenKey);
  }

  Future<void> login(String identifier, String password) async {
    await _ensureAwake();
    final response = Map<String, dynamic>.from(
      await api.post('/auth/login', {
        'identifier': identifier.trim(),
        'password': password,
      }) as Map,
    );
    api.token = response['accessToken'] as String;
    user = AppUser.fromJson(Map<String, dynamic>.from(response['user'] as Map));
    notice = null;
    await _storage.write(key: _tokenKey, value: api.token);
    notifyListeners();
  }

  Future<void> _ensureAwake() async {
    if (!await waker.ensureAwake()) throw const ConnectionException();
  }

  Future<Map<String, dynamic>> beginFirstAccess(
    String enrollment,
    String birthDate,
  ) async {
    await _ensureAwake();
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
    notice = null;
    await _storage.write(key: _tokenKey, value: api.token);
    notifyListeners();
  }

  Future<void> logout() async {
    notice = null;
    await _clear();
  }

  @override
  void dispose() {
    api.onSessionExpired = null;
    waker.dispose();
    super.dispose();
  }
}
