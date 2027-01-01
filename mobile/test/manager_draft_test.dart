import 'package:cade_meu_rango/screens/manager/manager_page.dart';
import 'package:cade_meu_rango/services/api_client.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';

class ManagerFakeApi extends ApiClient {
  ManagerFakeApi() : super('http://localhost');

  Map<String, dynamic>? savedIntervals;
  List<String>? savedOrder;

  List<Map<String, dynamic>> get _releases => [
        {
          'id': 'release-a',
          'classroomId': 'a',
          'intervalAfterSeconds': 30,
          'scheduledAt': '2026-12-01T12:00:00.000Z',
          'source': 'NORMAL',
          'classroom': {'id': 'a', 'name': '1º A'},
        },
        {
          'id': 'release-b',
          'classroomId': 'b',
          'intervalAfterSeconds': 40,
          'scheduledAt': '2026-12-01T12:01:00.000Z',
          'source': 'NORMAL',
          'classroom': {'id': 'b', 'name': '1º B'},
        },
      ];

  @override
  Future<dynamic> get(String path, {Map<String, String?>? query}) async {
    if (path == '/sessions/today') {
      return {
        'id': 'day',
        'date': '2026-12-01',
        'status': 'PUBLICADA',
        'countingOpensAt': '2026-12-01T10:20:00.000Z',
        'firstReleaseAt': '2026-12-01T12:00:00.000Z',
        'defaultIntervalSeconds': 30,
        'automaticRelease': true,
        'releases': _releases,
      };
    }
    if (path == '/classrooms' ||
        path == '/punishments' ||
        path == '/sessions/day/attendance/details') {
      return <dynamic>[];
    }
    if (path == '/sessions/day/forecast') return <String, dynamic>{};
    if (path == '/users/monitoring-team') {
      return {'leader': null, 'monitors': [], 'candidates': []};
    }
    throw StateError('GET não previsto no teste: $path');
  }

  @override
  Future<dynamic> put(String path, [Map<String, dynamic>? body]) async {
    if (path == '/sessions/day/order') {
      savedOrder = List<String>.from(body!['classroomIds'] as List);
      return {};
    }
    if (path == '/sessions/day/intervals') {
      savedIntervals = body;
      return {};
    }
    throw StateError('PUT não previsto no teste: $path');
  }
}

void main() {
  testWidgets('atualização preserva ordem e intervalos pendentes da Gestão',
      (tester) async {
    tester.view.physicalSize = const Size(1200, 1600);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final api = ManagerFakeApi();
    final refresh = ValueNotifier(0);
    final pending = ValueNotifier(false);
    await tester.pumpWidget(MaterialApp(
      home: Scaffold(
        body: ManagerPage(
          api: api,
          refreshSignal: refresh,
          pending: pending,
          isLeader: false,
        ),
      ),
    ));
    await tester.pumpAndSettle();

    expect(find.text('1. 1º A'), findsOneWidget);
    expect(find.text('30 s depois'), findsOneWidget);
    await tester.tap(find.byIcon(Icons.add_circle_outline).first);
    await tester.pump();
    expect(find.text('40 s depois'), findsNWidgets(2));

    final firstDragHandle = find.byType(ReorderableDragStartListener).first;
    await tester.dragFrom(
      tester.getCenter(firstDragHandle),
      const Offset(0, 180),
    );
    await tester.pumpAndSettle();
    expect(find.text('1. 1º B'), findsOneWidget);
    expect(pending.value, isTrue);

    refresh.value++;
    await tester.pumpAndSettle();
    expect(find.text('1. 1º B'), findsOneWidget);
    expect(find.text('40 s depois'), findsNWidgets(2));
    expect(pending.value, isTrue);

    await tester.tap(find.text('Salvar').last);
    await tester.pumpAndSettle();
    expect(api.savedOrder, ['b', 'a']);
    final savedReleaseA = (api.savedIntervals?['releases'] as List)
        .cast<Map<String, dynamic>>()
        .singleWhere((release) => release['classroomId'] == 'a');
    expect(savedReleaseA['intervalAfterSeconds'], 40);
    expect(pending.value, isFalse);
  });
}
