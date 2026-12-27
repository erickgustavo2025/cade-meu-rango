import 'package:flutter/material.dart';

class AttendanceReportView extends StatelessWidget {
  const AttendanceReportView({
    super.key,
    required this.forecast,
    required this.details,
    required this.onShowDetails,
    required this.exporting,
    required this.onExport,
  });

  final Map<String, dynamic>? forecast;
  /// `null` enquanto ninguém pediu para ver nome por nome.
  final List<Map<String, dynamic>>? details;
  final VoidCallback onShowDetails;
  final bool exporting;
  final VoidCallback onExport;

  @override
  Widget build(BuildContext context) {
    final totals = Map<String, dynamic>.from(
      forecast?['totals'] as Map? ?? const {},
    );
    final grouped = <String, List<Map<String, dynamic>>>{};
    for (final student in details ?? const <Map<String, dynamic>>[]) {
      final classroom = student['classroom'] as Map?;
      final name = classroom?['name']?.toString() ?? 'Sem sala';
      grouped.putIfAbsent(name, () => []).add(student);
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                'Presenças e alimentação',
                style: Theme.of(context).textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w900,
                    ),
              ),
            ),
            FilledButton.tonalIcon(
              onPressed: exporting ? null : onExport,
              icon: const Icon(Icons.download_rounded),
              label: const Text('Gerar ata'),
            ),
          ],
        ),
        const SizedBox(height: 6),
        const Text(
          'Dados nominais restritos à gestão. A resposta do aluno é uma previsão; a presença do representante é a confirmação.',
        ),
        const SizedBox(height: 10),
        Card(
          color: Theme.of(context).colorScheme.primaryContainer,
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Wrap(
              alignment: WrapAlignment.spaceAround,
              spacing: 18,
              runSpacing: 12,
              children: [
                _Metric('${totals['present'] ?? 0}', 'presentes'),
                _Metric('${totals['absent'] ?? 0}', 'ausentes'),
                _Metric('${totals['confirmedWillEat'] ?? 0}', 'comerão confirmados'),
                _Metric('${totals['attendancePending'] ?? 0}', 'pendentes'),
              ],
            ),
          ),
        ),
        const SizedBox(height: 8),
        if (details == null)
          OutlinedButton.icon(
            onPressed: exporting ? null : onShowDetails,
            icon: const Icon(Icons.groups_rounded),
            label: const Text('Ver alunos por turma'),
          ),
        ...grouped.entries.map((entry) {
          final students = entry.value;
          final present = students.where(_isPresent).length;
          final eating = students.where(_isEating).length;
          final absent = students.where(_isAbsent).length;
          return Card(
            child: ExpansionTile(
              title: Text(
                entry.key,
                style: const TextStyle(fontWeight: FontWeight.w800),
              ),
              subtitle: Text(
                '$present presentes • $eating vão comer • $absent ausentes',
              ),
              children: students.map((student) {
                final attendance = (student['attendance'] as Map?)?['status']
                    ?.toString();
                final intent = (student['selfIntent'] as Map?)?['status']
                    ?.toString();
                return ListTile(
                  dense: true,
                  leading: Icon(_statusIcon(attendance), color: _statusColor(attendance)),
                  title: Text(student['name']?.toString() ?? 'Aluno'),
                  subtitle: Text(
                    '${student['enrollment']} • ${_statusLabel(attendance)} • ${_intentLabel(intent)}',
                  ),
                );
              }).toList(),
            ),
          );
        }),
      ],
    );
  }
}

class _Metric extends StatelessWidget {
  const _Metric(this.value, this.label);
  final String value;
  final String label;

  @override
  Widget build(BuildContext context) => Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            value,
            style: Theme.of(context).textTheme.headlineMedium?.copyWith(
                  fontWeight: FontWeight.w900,
                ),
          ),
          Text(label),
        ],
      );
}

bool _isPresent(Map<String, dynamic> student) {
  final status = (student['attendance'] as Map?)?['status'];
  return status == 'PRESENTE_VAI_COMER' ||
      status == 'PRESENTE_NAO_VAI_COMER';
}

bool _isEating(Map<String, dynamic> student) =>
    (student['attendance'] as Map?)?['status'] == 'PRESENTE_VAI_COMER';

bool _isAbsent(Map<String, dynamic> student) =>
    (student['attendance'] as Map?)?['status'] == 'AUSENTE';

IconData _statusIcon(String? status) => switch (status) {
      'PRESENTE_VAI_COMER' => Icons.restaurant_rounded,
      'PRESENTE_NAO_VAI_COMER' => Icons.no_food_rounded,
      'AUSENTE' => Icons.person_off_rounded,
      _ => Icons.help_outline_rounded,
    };

Color? _statusColor(String? status) => switch (status) {
      'PRESENTE_VAI_COMER' => Colors.green,
      'PRESENTE_NAO_VAI_COMER' => Colors.orange,
      'AUSENTE' => Colors.red,
      _ => null,
    };

String _statusLabel(String? status) => switch (status) {
      'PRESENTE_VAI_COMER' => 'presente, vai comer',
      'PRESENTE_NAO_VAI_COMER' => 'presente, não vai comer',
      'AUSENTE' => 'ausente',
      _ => 'presença pendente',
    };

String _intentLabel(String? status) => switch (status) {
      'VAI_COMER' => 'declarou que vai comer',
      'NAO_VAI_COMER' => 'declarou que não vai comer',
      _ => 'sem declaração',
    };
