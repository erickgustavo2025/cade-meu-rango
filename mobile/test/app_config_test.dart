import 'package:cade_meu_rango/config/app_config.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('resolves relative upload URLs against the backend', () {
    expect(
      AppConfig.absoluteUrl('/uploads/menus/menu.png'),
      '${AppConfig.serverBaseUrl}/uploads/menus/menu.png',
    );
  });
}
