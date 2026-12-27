/// Junta a fila que chegou pelo aviso ao vivo com o que já estava na tela.
///
/// Devolve `null` quando o aviso não basta e a tela precisa buscar de novo:
/// ainda não há sessão aberta ou o aviso é de outro dia.
Map<String, dynamic>? mergeSessionUpdate(
  Map<String, dynamic>? current,
  Map<String, dynamic> update, {
  required String? classroomId,
  required DateTime now,
}) {
  if (current == null || current['id'] != update['id']) return null;
  final releases = update['releases'] as List? ?? const [];
  Map<dynamic, dynamic>? myRelease;
  for (final release in releases) {
    if (release is Map && release['classroomId'] == classroomId) {
      myRelease = release;
    }
  }
  final opensAt = DateTime.tryParse(update['countingOpensAt']?.toString() ?? '');
  final status = update['status'];
  return {
    ...current,
    ...update,
    'myIntent': current['myIntent'],
    'myRelease': classroomId == null ? null : myRelease,
    'countingOpen': opensAt != null &&
        !now.isBefore(opensAt) &&
        status != 'RASCUNHO' &&
        status != 'ENCERRADA',
  };
}
