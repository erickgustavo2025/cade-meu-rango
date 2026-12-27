import 'dart:async';
import 'dart:convert';

import 'package:cade_meu_rango/services/api_client.dart';
import 'package:cade_meu_rango/services/auth_session.dart';
import 'package:cade_meu_rango/services/server_waker.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

const _key = 'jwt_access_token';
const _user = {
  'id': '1',
  'enrollment': '9000001',
  'name': 'Ana Exemplo',
  'role': 'ALUNO',
};

http.Response _json(Object body, [int status = 200]) => http.Response(
      jsonEncode(body),
      status,
      headers: {'content-type': 'application/json; charset=utf-8'},
    );

AuthSession _session(
  Future<http.Response> Function(http.Request request) answer,
) {
  // O MockClient não preenche `request` na resposta como o cliente real faz.
  final client = MockClient((request) async {
    final response = await answer(request);
    return http.Response.bytes(
      response.bodyBytes,
      response.statusCode,
      headers: response.headers,
      request: request,
    );
  });
  final api = ApiClient(
    'http://teste/api',
    client: client,
    timeout: const Duration(milliseconds: 60),
  );
  return AuthSession(
    api,
    waker: ServerWaker(
      api,
      firstTry: const Duration(milliseconds: 20),
      nextTries: const Duration(milliseconds: 40),
      pause: const Duration(milliseconds: 5),
      tries: 3,
    ),
  );
}

Future<String?> _saved() => const FlutterSecureStorage().read(key: _key);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => FlutterSecureStorage.setMockInitialValues({_key: 'guardado'}));

  test('sem internet guarda o login e entra quando a conexão volta', () async {
    var online = false;
    final session = _session((request) async {
      if (!online) throw http.ClientException('sem rede');
      return _json(request.url.path.endsWith('/health') ? {'status': 'ok'} : _user);
    });
    await session.restore();
    expect(session.waitingConnection, isTrue);
    expect(session.user, isNull);
    expect(await _saved(), 'guardado');

    online = true;
    await session.retry();
    expect(session.waitingConnection, isFalse);
    expect(session.user?.name, 'Ana Exemplo');
  });

  test('servidor dormindo mostra o aviso e entra na primeira tentativa', () async {
    final seen = <ServerStatus>[];
    var calls = 0;
    final session = _session((request) async {
      if (!request.url.path.endsWith('/health')) return _json(_user);
      calls += 1;
      if (calls == 1) await Future<void>.delayed(const Duration(milliseconds: 80));
      return _json({'status': 'ok'});
    });
    session.waker.addListener(() => seen.add(session.waker.status));
    await session.restore();
    expect(seen, [ServerStatus.waking, ServerStatus.awake]);
    expect(session.user, isNotNull);
  });

  test('erro do servidor não apaga o login', () async {
    final session = _session(
      (request) async => request.url.path.endsWith('/health')
          ? _json({'status': 'ok'})
          : _json({'message': 'Falha ao acessar os dados'}, 500),
    );
    await session.restore();
    expect(session.waitingConnection, isTrue);
    expect(await _saved(), 'guardado');
  });

  test('login vencido ao abrir leva para a entrada com uma frase clara', () async {
    final session = _session(
      (request) async => request.url.path.endsWith('/health')
          ? _json({'status': 'ok'})
          : _json({'message': 'Token inválido ou expirado'}, 401),
    );
    await session.restore();
    await Future<void>.delayed(Duration.zero);
    expect(session.initialized, isTrue);
    expect(session.waitingConnection, isFalse);
    expect(session.user, isNull);
    expect(session.notice, contains('venceu'));
    expect(await _saved(), isNull);
  });

  test('login que vence com o app aberto também sai', () async {
    var expired = false;
    final session = _session((request) async {
      if (request.url.path.endsWith('/health')) return _json({'status': 'ok'});
      return expired ? _json({'message': 'x'}, 401) : _json(_user);
    });
    await session.restore();
    expect(session.user, isNotNull);
    expired = true;
    await expectLater(
      session.api.get('/sessions/today'),
      throwsA(isA<ApiException>()),
    );
    expect(session.user, isNull);
    expect(session.notice, isNotNull);
  });

  test('senha errada não é tratada como sessão vencida', () async {
    FlutterSecureStorage.setMockInitialValues({});
    final session = _session(
      (request) async => request.url.path.endsWith('/health')
          ? _json({'status': 'ok'})
          : _json({'message': 'Usuário/e-mail ou senha inválida'}, 401),
    );
    await session.restore();
    await expectLater(
      session.login('9000001', 'errada-123'),
      throwsA(
        isA<ApiException>().having((e) => e.message, 'message', contains('inválida')),
      ),
    );
    expect(session.notice, isNull);
  });

  test('resposta lenta nas outras telas vira aviso de conexão', () async {
    final session = _session((_) => Completer<http.Response>().future);
    await expectLater(
      session.api.get('/sessions/today'),
      throwsA(isA<ConnectionException>()),
    );
  });
}
