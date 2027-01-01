import 'package:material_ui/material_ui.dart';

import '../../models/app_user.dart';
import '../../services/api_client.dart';
import '../../theme/app_theme.dart';
import '../../widgets/brand.dart';

class RepresentativePage extends StatefulWidget {
  const RepresentativePage({
    super.key,
    required this.api,
    required this.user,
    required this.refreshSignal,
    this.pending,
  });

  final ApiClient api;
  final AppUser user;
  final ValueNotifier<int> refreshSignal;
  final ValueNotifier<bool>? pending;

  @override
  State<RepresentativePage> createState() => _RepresentativePageState();
}

class _RepresentativePageState extends State<RepresentativePage> {
  Map<String, dynamic>? _session;
  List<Map<String, dynamic>> _students = [];
  final Map<String, String?> _answers = {};
  final _draft = <String, String>{};

  void _mark(String id, String status) {
    if (_saving) return;
    setState(() {
      _draft[id] = status;
      _answers[id] = status;
      widget.pending?.value = true;
    });
  }

  final _search = TextEditingController();
  bool _loading = true;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    widget.refreshSignal.addListener(_load);
    _load();
  }

  @override
  void dispose() {
    widget.refreshSignal.removeListener(_load);
    _search.dispose();
    super.dispose();
  }

  int _request = 0;
  Future<void> _load() async {
    final request = ++_request;
    try {
      final rawSession = await widget.api.get('/sessions/today');
      if (rawSession is! Map) {
        if (!mounted || request != _request) return;
        setState(() {
          _session = null;
          _students = [];
          _loading = false;
          _error = null;
        });
        return;
      }
      final session = Map<String, dynamic>.from(rawSession);
      final response = await widget.api.get(
        '/sessions/${session['id']}/attendance/classroom',
      );
      final students = List<Map<String, dynamic>>.from(
        (response as List).map(
          (item) => Map<String, dynamic>.from(item as Map),
        ),
      );
      if (!mounted || request != _request) return;
      setState(() {
        if (_session?['id'] != session['id']) {
          _draft.clear();
          widget.pending?.value = false;
        }
        _session = session;
        _students = students;
        _answers
          ..clear()
          ..addEntries(
            students.map(
              (student) => MapEntry(
                student['id'] as String,
                (student['attendance'] as Map?)?['status']?.toString(),
              ),
            ),
          );
        _answers.addAll(_draft);
        _loading = false;
        _error = null;
      });
    } catch (error) {
      if (!mounted || request != _request) return;
      setState(() {
        _loading = false;
        _error = error.toString();
      });
    }
  }

  Future<void> _save() async {
    final selected = _draft.entries.toList();
    if (selected.isEmpty) {
      _message('Marque pelo menos um aluno.');
      return;
    }
    setState(() => _saving = true);
    try {
      await widget.api.post('/sessions/${_session!['id']}/attendance/bulk', {
        'attendances': selected
            .map((entry) => {'studentId': entry.key, 'status': entry.value})
            .toList(),
      });
      if (!mounted) return;
      _draft.clear();
      widget.pending?.value = false;
      _message('${selected.length} presenças salvas.');
      await _load();
    } catch (error) {
      if (mounted) _message(error.toString());
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _message(String text) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Center(child: CircularProgressIndicator());
    if (_error != null) {
      return Center(
        child: FilledButton.icon(
          onPressed: _load,
          icon: const Icon(Icons.refresh),
          label: Text(_error!),
        ),
      );
    }
    if (_session == null) {
      return const Center(
        child: Text('Ainda não há almoço programado para hoje.'),
      );
    }

    final eating = _answers.values
        .where((value) => value == 'PRESENTE_VAI_COMER')
        .length;
    final presentNotEating = _answers.values
        .where((value) => value == 'PRESENTE_NAO_VAI_COMER')
        .length;
    final absent = _answers.values.where((value) => value == 'AUSENTE').length;
    final present = eating + presentNotEating;
    final pending = _students.length - present - absent;
    final countingOpen = _session!['countingOpen'] == true;
    final query = _search.text.trim().toLowerCase();
    final visibleStudents = _students.where((student) {
      if (query.isEmpty) return true;
      return '${student['name']} ${student['enrollment']}'
          .toLowerCase()
          .contains(query);
    }).toList();

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
          child: Container(
            padding: const EdgeInsets.all(17),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFF35180A), RangoColors.charcoal],
              ),
              borderRadius: BorderRadius.circular(22),
              border: Border.all(color: const Color(0xFF57301D)),
            ),
            child: Padding(
              padding: EdgeInsets.zero,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      if (widget.user.classroom != null)
                        ClassroomAvatar(
                          classroom: widget.user.classroom!,
                          size: 58,
                        ),
                      const SizedBox(width: 13),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'CHAMADA DA TURMA',
                              style: TextStyle(
                                color: RangoColors.orange,
                                fontSize: 11,
                                fontWeight: FontWeight.w900,
                                letterSpacing: 1,
                              ),
                            ),
                            Text(
                              widget.user.classroom?['name']?.toString() ??
                                  'Minha sala',
                              style: Theme.of(context).textTheme.titleLarge,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      Chip(
                        avatar: const Icon(Icons.how_to_reg, size: 18),
                        label: Text('$present presentes'),
                      ),
                      Chip(
                        avatar: const Icon(Icons.restaurant, size: 18),
                        label: Text('$eating vão comer'),
                      ),
                      Chip(
                        avatar: const Icon(Icons.person_off, size: 18),
                        label: Text('$absent ausentes'),
                      ),
                      Chip(
                        avatar: const Icon(Icons.help_outline, size: 18),
                        label: Text('$pending pendentes'),
                      ),
                    ],
                  ),
                  if (!countingOpen) ...[
                    const SizedBox(height: 10),
                    Text(
                      'A contagem abre às ${_clock(_session!['countingOpensAt'])}.',
                    ),
                  ],
                  const SizedBox(height: 12),
                  TextField(
                    controller: _search,
                    onChanged: (_) => setState(() {}),
                    decoration: const InputDecoration(
                      isDense: true,
                      labelText: 'Buscar aluno',
                      prefixIcon: Icon(Icons.search_rounded),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
        Expanded(
          child: RefreshIndicator(
            onRefresh: _load,
            child: ListView.separated(
              padding: const EdgeInsets.fromLTRB(16, 4, 16, 110),
              itemCount: visibleStudents.length,
              separatorBuilder: (_, __) => const SizedBox(height: 8),
              itemBuilder: (context, index) {
                final student = visibleStudents[index];
                final id = student['id'] as String;
                return Card(
                  child: Padding(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            Container(
                              width: 42,
                              height: 42,
                              alignment: Alignment.center,
                              decoration: BoxDecoration(
                                color: RangoColors.raised,
                                borderRadius: BorderRadius.circular(13),
                              ),
                              child: Text(
                                student['name'].toString().substring(0, 1),
                                style: const TextStyle(
                                  color: RangoColors.orange,
                                  fontWeight: FontWeight.w900,
                                ),
                              ),
                            ),
                            const SizedBox(width: 11),
                            Expanded(
                              child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                friendlyName(student['name'].toString()),
                                style: const TextStyle(fontWeight: FontWeight.w700),
                              ),
                              Text(
                                '${student['enrollment']} • ${_intentLabel((student['selfIntent'] as Map?)?['status'])}',
                                style: const TextStyle(
                                  color: RangoColors.muted,
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Expanded(
                              child: _AttendanceChoice(
                                label: 'Come',
                                icon: Icons.restaurant_rounded,
                                selected:
                                    _answers[id] == 'PRESENTE_VAI_COMER',
                                color: RangoColors.success,
                                onPressed: countingOpen
                                    ? () => _mark(id, 'PRESENTE_VAI_COMER')
                                    : null,
                              ),
                            ),
                            const SizedBox(width: 7),
                            Expanded(
                              child: _AttendanceChoice(
                                label: 'Não come',
                                icon: Icons.no_food_rounded,
                                selected: _answers[id] ==
                                    'PRESENTE_NAO_VAI_COMER',
                                color: RangoColors.gold,
                                onPressed: countingOpen
                                    ? () => _mark(id, 'PRESENTE_NAO_VAI_COMER')
                                    : null,
                              ),
                            ),
                            const SizedBox(width: 7),
                            Expanded(
                              child: _AttendanceChoice(
                                label: 'Ausente',
                                icon: Icons.person_off_rounded,
                                selected: _answers[id] == 'AUSENTE',
                                color: RangoColors.danger,
                                onPressed: countingOpen
                                    ? () => setState(
                                        () => _answers[id] = 'AUSENTE')
                                    : null,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ),
        SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
            child: SizedBox(
              width: double.infinity,
              child: FilledButton.icon(
                onPressed: _saving || !countingOpen ? null : _save,
                icon: _saving
                    ? const SizedBox.square(
                        dimension: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.save_rounded),
                label: Text(_saving ? 'Salvando...' : 'Salvar contagem'),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

String _clock(dynamic value) {
  final date = DateTime.tryParse(value?.toString() ?? '')?.toLocal();
  if (date == null) return '--:--';
  return '${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}';
}

class _AttendanceChoice extends StatelessWidget {
  const _AttendanceChoice({
    required this.label,
    required this.icon,
    required this.selected,
    required this.color,
    required this.onPressed,
  });

  final String label;
  final IconData icon;
  final bool selected;
  final Color color;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => InkWell(
        onTap: onPressed,
        borderRadius: BorderRadius.circular(13),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 160),
          padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 10),
          decoration: BoxDecoration(
            color: selected ? color.withValues(alpha: .18) : RangoColors.raised,
            borderRadius: BorderRadius.circular(13),
            border: Border.all(
              color: selected ? color : const Color(0xFF403731),
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 20, color: selected ? color : RangoColors.muted),
              const SizedBox(height: 4),
              Text(
                label,
                maxLines: 1,
                style: TextStyle(
                  color: onPressed == null ? const Color(0xFF77706A) : null,
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
        ),
      );
}

String _intentLabel(dynamic status) => switch (status?.toString()) {
      'VAI_COMER' => 'declarou que vai comer',
      'NAO_VAI_COMER' => 'declarou que não vai comer',
      _ => 'não respondeu',
    };
