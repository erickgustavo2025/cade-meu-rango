import 'package:cade_meu_rango/services/session_updates.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final now = DateTime.utc(2026, 9, 1, 15);
  final current = {
    'id': 's1',
    'status': 'PUBLICADA',
    'myIntent': {'status': 'VAI_COMER'},
    'myRelease': {'classroomId': 'b', 'status': 'AGUARDANDO'},
    'countingOpen': false,
  };
  final update = {
    'id': 's1',
    'status': 'EM_ANDAMENTO',
    'countingOpensAt': '2026-09-01T13:20:00.000Z',
    'releases': [
      {'classroomId': 'a', 'status': 'ENCERRADA'},
      {'classroomId': 'b', 'status': 'LIBERADA'},
    ],
  };

  test('troca a fila e mantém a resposta do aluno', () {
    final merged = mergeSessionUpdate(current, update, classroomId: 'b', now: now)!;
    expect(merged['status'], 'EM_ANDAMENTO');
    expect((merged['myRelease'] as Map)['status'], 'LIBERADA');
    expect(merged['myIntent'], current['myIntent']);
    expect(merged['countingOpen'], isTrue);
  });

  test('fecha a contagem antes da hora e depois de encerrar', () {
    final early = mergeSessionUpdate(
      current,
      update,
      classroomId: 'b',
      now: DateTime.utc(2026, 9, 1, 13),
    )!;
    expect(early['countingOpen'], isFalse);
    final ended = mergeSessionUpdate(
      current,
      {...update, 'status': 'ENCERRADA'},
      classroomId: 'b',
      now: now,
    )!;
    expect(ended['countingOpen'], isFalse);
  });

  test('pede para buscar quando é outra sessão ou ainda não há nenhuma', () {
    expect(mergeSessionUpdate(null, update, classroomId: 'b', now: now), isNull);
    expect(
      mergeSessionUpdate({...current, 'id': 's0'}, update, classroomId: 'b', now: now),
      isNull,
    );
  });

  test('gestão não tem sala', () {
    final merged = mergeSessionUpdate(current, update, classroomId: null, now: now)!;
    expect(merged['myRelease'], isNull);
  });
}
