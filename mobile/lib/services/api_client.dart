import 'dart:async';
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';

class ApiException implements Exception {
  const ApiException(this.message, this.statusCode);
  final String message;
  final int statusCode;

  @override
  String toString() => message;
}

/// O servidor não respondeu: sem internet, demora demais ou ele está ligando.
class ConnectionException implements Exception {
  const ConnectionException({this.timedOut = false});

  /// Verdadeiro quando houve espera; falso quando a rede falhou na hora.
  final bool timedOut;

  @override
  String toString() => timedOut
      ? 'O servidor não respondeu. Tente novamente em instantes.'
      : 'Não foi possível conectar. Confira a internet e tente novamente.';
}

enum ServerReply { awake, slow, noNetwork }

class ApiClient {
  ApiClient(
    String baseUrl, {
    http.Client? client,
    this.timeout = const Duration(seconds: 20),
  })  : baseUrl = baseUrl.replaceFirst(RegExp(r'/+$'), ''),
        _http = client ?? http.Client();

  final http.Client _http;
  final Duration timeout;

  /// Chamado quando a API recusa o acesso guardado neste aparelho.
  void Function()? onSessionExpired;

  final String baseUrl;
  String? token;

  Uri uri(String path, [Map<String, String?>? query]) {
    final filtered = <String, String>{};
    query?.forEach((key, value) {
      if (value != null && value.isNotEmpty) filtered[key] = value;
    });
    return Uri.parse('$baseUrl${path.startsWith('/') ? path : '/$path'}')
        .replace(queryParameters: filtered.isEmpty ? null : filtered);
  }

  Map<String, String> get _headers => {
        'Accept': 'application/json',
        'Content-Type': 'application/json',
        if (token != null) 'Authorization': 'Bearer $token',
      };

  Future<dynamic> get(String path, {Map<String, String?>? query}) =>
      _send(_http.get(uri(path, query), headers: _headers));

  Future<List<int>> getBytes(
    String path, {
    Map<String, String?>? query,
  }) async {
    final response = await _reach(
      _http.get(uri(path, query), headers: _headers),
      const Duration(seconds: 30),
    );
    if (response.statusCode < 200 || response.statusCode >= 300) {
      _decode(response);
    }
    return response.bodyBytes;
  }

  Future<dynamic> post(String path, [Map<String, dynamic>? body]) => _send(
        _http.post(uri(path), headers: _headers, body: jsonEncode(body ?? {})),
      );

  Future<dynamic> put(String path, Map<String, dynamic> body) => _send(
        _http.put(uri(path), headers: _headers, body: jsonEncode(body)),
      );

  Future<dynamic> patch(String path, Map<String, dynamic> body) => _send(
        _http.patch(uri(path), headers: _headers, body: jsonEncode(body)),
      );

  Future<dynamic> multipartPost(
    String path, {
    required Map<String, String> fields,
    List<int>? fileBytes,
    String fileName = 'upload',
    String? fileMimeType,
    String fileField = 'image',
  }) async {
    final request = http.MultipartRequest('POST', uri(path));
    request.headers['Accept'] = 'application/json';
    if (token != null) request.headers['Authorization'] = 'Bearer $token';
    request.fields.addAll(fields);
    if (fileBytes != null) {
      final mediaType = _mediaType(fileMimeType ?? _mimeTypeFor(fileName));
      request.files.add(
        http.MultipartFile.fromBytes(
          fileField,
          fileBytes,
          filename: fileName,
          contentType: mediaType,
        ),
      );
    }
    return _decode(
      await _reach(
        _http.send(request).then(http.Response.fromStream),
        timeout,
      ),
    );
  }

  Future<dynamic> _send(Future<http.Response> responseFuture) async {
    return _decode(await _reach(responseFuture, timeout));
  }

  /// Pergunta se o servidor está de pé, com o tempo de espera de quem chama.
  Future<ServerReply> ping(Duration limit) async {
    try {
      final response = await _reach(_http.get(uri('/health')), limit);
      return response.statusCode == 200 ? ServerReply.awake : ServerReply.slow;
    } on ConnectionException catch (error) {
      return error.timedOut ? ServerReply.slow : ServerReply.noNetwork;
    }
  }

  Future<http.Response> _reach(
    Future<http.Response> response,
    Duration limit,
  ) async {
    try {
      return await response.timeout(limit);
    } on TimeoutException {
      throw const ConnectionException(timedOut: true);
    } on http.ClientException {
      throw const ConnectionException();
    }
  }

  dynamic _decode(http.Response response) {
    dynamic data;
    if (response.body.isNotEmpty) {
      try {
        data = jsonDecode(response.body);
      } catch (_) {
        data = response.body;
      }
    }
    if (response.statusCode >= 500) {
      throw ApiException('O servidor está indisponível. Tente novamente em instantes.', response.statusCode);
    }
    if (response.statusCode < 200 || response.statusCode >= 300) {
      final rawMessage = data is Map ? data['message'] : null;
      final message = rawMessage is List
          ? rawMessage.join('\n')
          : rawMessage?.toString() ?? 'Falha na comunicação com o servidor';
      final usedToken = response.request?.headers.containsKey('Authorization');
      if (response.statusCode == 401 && usedToken == true) {
        onSessionExpired?.call();
      }
      throw ApiException(message, response.statusCode);
    }
    return data;
  }

  String _mimeTypeFor(String path) {
    final lower = path.toLowerCase();
    if (lower.endsWith('.jpg') || lower.endsWith('.jpeg')) return 'image/jpeg';
    if (lower.endsWith('.png')) return 'image/png';
    if (lower.endsWith('.webp')) return 'image/webp';
    return 'application/octet-stream';
  }

  MediaType _mediaType(String value) {
    final parts = value.split('/');
    if (parts.length != 2) return MediaType('application', 'octet-stream');
    return MediaType(parts.first, parts.last);
  }
}
