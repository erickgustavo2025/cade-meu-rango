import 'dart:js_interop';
import 'dart:typed_data';
import 'package:web/web.dart' as web;

/// No navegador, dispara o download do arquivo.
Future<String?> saveAndOpen(List<int> bytes, String filename) async {
  final blob = web.Blob([Uint8List.fromList(bytes).toJS].toJS);
  final url = web.URL.createObjectURL(blob);
  final anchor = web.HTMLAnchorElement()
    ..href = url
    ..download = filename;
  web.document.body?.append(anchor);
  anchor.click();
  anchor.remove();
  web.URL.revokeObjectURL(url);
  return null;
}
