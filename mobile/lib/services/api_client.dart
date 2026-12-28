import 'dart:convert';
import 'dart:async';
import 'package:http/http.dart' as http;
import 'package:http_parser/http_parser.dart';

class ApiException implements Exception {
  const ApiException(this.message, this.statusCode);
  final String message;
  final int statusCode;

  @override
  String toString() => message;
}

class ApiClient {
  ApiClient(String baseUrl) : baseUrl = baseUrl.replaceFirst(RegExp(r'/+$'), '');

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
      _send(http.get(uri(path, query), headers: _headers));

  Future<List<int>> getBytes(
    String path, {
    Map<String, String?>? query,
  }) async {
    final response = await http
        .get(uri(path, query), headers: _headers)
        .timeout(const Duration(seconds: 30));
    if (response.statusCode < 200 || response.statusCode >= 300) {
      _decode(response);
    }
    return response.bodyBytes;
  }

  Future<dynamic> post(String path, [Map<String, dynamic>? body]) => _send(
        http.post(uri(path), headers: _headers, body: jsonEncode(body ?? {})),
      );

  Future<dynamic> put(String path, Map<String, dynamic> body) => _send(
        http.put(uri(path), headers: _headers, body: jsonEncode(body)),
      );

  Future<dynamic> patch(String path, Map<String, dynamic> body) => _send(
        http.patch(uri(path), headers: _headers, body: jsonEncode(body)),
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
    final streamed = await request.send().timeout(const Duration(seconds: 20));
    return _decode(await http.Response.fromStream(streamed));
  }

  Future<dynamic> _send(Future<http.Response> responseFuture) async {
    try {
      final response = await responseFuture.timeout(const Duration(seconds: 20));
      return _decode(response);
    } on http.ClientException {
      throw const ApiException('Não foi possível conectar. Confira a internet e tente novamente.', 0);
    } on TimeoutException {
      throw const ApiException('O servidor não respondeu. Tente novamente em instantes.', 0);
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
