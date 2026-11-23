import 'dart:io';
import 'package:crypto/crypto.dart';
import 'package:dio/dio.dart';
import 'package:open_filex/open_filex.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:path_provider/path_provider.dart';
import 'api_client.dart';

class UpdateInfo {
  const UpdateInfo({required this.required, required this.release});
  final bool required;
  final Map<String, dynamic> release;
}

class UpdateService {
  UpdateService(this.api);
  final ApiClient api;

  Future<UpdateInfo?> check() async {
    final package = await PackageInfo.fromPlatform();
    final versionCode = int.tryParse(package.buildNumber) ?? 1;
    final response = Map<String, dynamic>.from(
      await api.get('/app-releases/check', query: {
        'platform': 'ANDROID',
        'versionCode': '$versionCode',
      }) as Map,
    );
    if (response['updateAvailable'] != true || response['latest'] is! Map) return null;
    return UpdateInfo(
      required: response['required'] == true,
      release: Map<String, dynamic>.from(response['latest'] as Map),
    );
  }

  Future<void> downloadAndOpen(
    UpdateInfo update, {
    void Function(double progress)? onProgress,
  }) async {
    final directory = await getTemporaryDirectory();
    final version = (update.release['versionName']?.toString() ?? 'nova')
        .replaceAll(RegExp(r'[^A-Za-z0-9._-]'), '-');
    final file = File('${directory.path}/cade-meu-rango-$version.apk');
    await Dio().download(
      update.release['downloadUrl'] as String,
      file.path,
      onReceiveProgress: (received, total) {
        if (total > 0) onProgress?.call(received / total);
      },
      options: Options(
        followRedirects: true,
        receiveTimeout: const Duration(minutes: 5),
      ),
    );

    final expectedHash = update.release['sha256']?.toString().toLowerCase();
    if (expectedHash != null && expectedHash.isNotEmpty) {
      final actualHash = await sha256.bind(file.openRead()).first;
      if (actualHash.toString() != expectedHash) {
        await file.delete();
        throw const ApiException('O APK baixado falhou na verificação de integridade', 0);
      }
    }

    final result = await OpenFilex.open(
      file.path,
      type: 'application/vnd.android.package-archive',
    );
    if (result.type != ResultType.done) {
      throw ApiException('O Android não conseguiu abrir o instalador: ${result.message}', 0);
    }
  }
}
