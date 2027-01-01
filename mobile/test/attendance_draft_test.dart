import 'package:cade_meu_rango/models/app_user.dart';
import 'package:cade_meu_rango/screens/representative/representative_page.dart';
import 'package:cade_meu_rango/services/api_client.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

class FakeApi extends ApiClient {
  FakeApi() : super('http://localhost');
  Map<String, dynamic>? saved;

  @override
  Future<dynamic> get(String path, {Map<String, String?>? query}) async {
    if (path == '/sessions/today') return {'id': 'day', 'countingOpen': true};
    return [
      for (final id in ['1', '2'])
        {'id': id, 'name': 'Aluno $id', 'enrollment': id},
    ];
  }

  @override
  Future<dynamic> post(String path, [Map<String, dynamic>? body]) async {
    saved = body;
    return {};
  }
}

void main() {
  testWidgets('atualização ao vivo preserva duas marcações até salvar',
      (tester) async {
    tester.view.physicalSize = const Size(1000, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final api = FakeApi();
    final refresh = ValueNotifier(0);
    final pending = ValueNotifier(false);
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: RepresentativePage(
      user: const AppUser(
          id: 'r', name: 'Teste', role: 'REPRESENTANTE', enrollment: '0'),
      api: api,
      refreshSignal: refresh,
      pending: pending,
    ))));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Come').first);
    await tester.tap(find.text('Come').last);
    await tester.pump();
    expect(pending.value, isTrue);
    refresh.value++;
    await tester.pumpAndSettle();
    await tester.tap(find.textContaining('Salvar').last);
    await tester.pumpAndSettle();
    expect(api.saved?['attendances'], hasLength(2));
    expect(pending.value, isFalse);
  });
}
