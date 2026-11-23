import 'dart:io';
import 'package:open_filex/open_filex.dart';
import 'package:path_provider/path_provider.dart';

/// Salva o arquivo e tenta abrir. Retorna uma mensagem se não abriu.
Future<String?> saveAndOpen(List<int> bytes, String filename) async {
  final directory = await getTemporaryDirectory();
  final file = File('${directory.path}/$filename');
  await file.writeAsBytes(bytes, flush: true);
  final result = await OpenFilex.open(file.path);
  if (result.type != ResultType.done) return 'Arquivo salvo em ${file.path}';
  return null;
}
