import 'package:material_ui/material_ui.dart';

import '../../theme/app_theme.dart';
import '../../widgets/brand.dart';

class MonitoringTeamSheet extends StatefulWidget {
  const MonitoringTeamSheet({
    super.key,
    required this.candidates,
    required this.leaderId,
    required this.monitorIds,
  });

  final List<Map<String, dynamic>> candidates;
  final String? leaderId;
  final Set<String> monitorIds;

  @override
  State<MonitoringTeamSheet> createState() => _MonitoringTeamSheetState();
}

class _MonitoringTeamSheetState extends State<MonitoringTeamSheet> {
  final _search = TextEditingController();
  late String? _leaderId;
  late Set<String> _monitorIds;
  bool _selectingLeader = true;

  @override
  void initState() {
    super.initState();
    _leaderId = widget.leaderId;
    _monitorIds = {...widget.monitorIds};
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final query = _search.text.trim().toLowerCase();
    final visible = widget.candidates.where((candidate) {
      if (query.isEmpty) return true;
      final classroom = candidate['classroom'] as Map?;
      return '${candidate['name']} ${candidate['enrollment']} '
              '${classroom?['name']} ${classroom?['code']}'
          .toLowerCase()
          .contains(query);
    }).toList();

    return DraggableScrollableSheet(
      expand: false,
      initialChildSize: .92,
      minChildSize: .72,
      maxChildSize: .96,
      builder: (context, controller) => Column(
        children: [
          Container(
            width: 44,
            height: 5,
            margin: const EdgeInsets.only(top: 10, bottom: 18),
            decoration: BoxDecoration(
              color: const Color(0xFF655B53),
              borderRadius: BorderRadius.circular(99),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const SectionHeading(
                  eyebrow: 'Acessos especiais',
                  title: 'Equipe de monitoria',
                ),
                const SizedBox(height: 8),
                const Text(
                  'Escolha 1 líder e exatamente 3 monitores. Eles continuam com todas as funções de aluno.',
                  style: TextStyle(color: RangoColors.muted),
                ),
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: _RoleChoice(
                        selected: _selectingLeader,
                        label: 'Líder',
                        count: _leaderId == null ? '0/1' : '1/1',
                        icon: Icons.workspace_premium_rounded,
                        onTap: () => setState(() => _selectingLeader = true),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _RoleChoice(
                        selected: !_selectingLeader,
                        label: 'Monitores',
                        count: '${_monitorIds.length}/3',
                        icon: Icons.groups_rounded,
                        onTap: () => setState(() => _selectingLeader = false),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                TextField(
                  controller: _search,
                  onChanged: (_) => setState(() {}),
                  decoration: const InputDecoration(
                    labelText: 'Buscar por nome, matrícula ou turma',
                    prefixIcon: Icon(Icons.search_rounded),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Expanded(
            child: visible.isEmpty
                ? const Center(child: Text('Nenhum aluno encontrado.'))
                : ListView.separated(
                    controller: controller,
                    padding: const EdgeInsets.fromLTRB(20, 6, 20, 120),
                    itemCount: visible.length,
                    separatorBuilder: (_, __) => const SizedBox(height: 8),
                    itemBuilder: (context, index) {
                      final candidate = visible[index];
                      final id = candidate['id'] as String;
                      final classroom = Map<String, dynamic>.from(
                        candidate['classroom'] as Map,
                      );
                      final selected = _selectingLeader
                          ? _leaderId == id
                          : _monitorIds.contains(id);
                      final blocked = !_selectingLeader && _leaderId == id;
                      return Card(
                        color: selected ? const Color(0xFF352014) : null,
                        child: ListTile(
                          enabled: !blocked,
                          onTap: blocked ? null : () => _toggle(id),
                          leading: ClassroomAvatar(classroom: classroom, size: 48),
                          title: Text(
                            friendlyName(candidate['name'].toString()),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontWeight: FontWeight.w800),
                          ),
                          subtitle: Text(
                            '${candidate['enrollment']} • ${classroom['code']}',
                          ),
                          trailing: Icon(
                            selected
                                ? Icons.check_circle_rounded
                                : Icons.circle_outlined,
                            color: selected ? RangoColors.orange : RangoColors.muted,
                          ),
                        ),
                      );
                    },
                  ),
          ),
          SafeArea(
            top: false,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 10, 20, 14),
              child: SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: _leaderId != null && _monitorIds.length == 3
                      ? () => Navigator.pop(context, {
                            'leaderId': _leaderId!,
                            'monitorIds': _monitorIds.toList(),
                          })
                      : null,
                  icon: const Icon(Icons.save_rounded),
                  label: const Text('Salvar equipe'),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  void _toggle(String id) {
    setState(() {
      if (_selectingLeader) {
        _leaderId = id;
        _monitorIds.remove(id);
        _selectingLeader = false;
        return;
      }
      if (_monitorIds.remove(id)) return;
      if (_monitorIds.length < 3) _monitorIds.add(id);
    });
  }
}

class _RoleChoice extends StatelessWidget {
  const _RoleChoice({
    required this.selected,
    required this.label,
    required this.count,
    required this.icon,
    required this.onTap,
  });

  final bool selected;
  final String label;
  final String count;
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.all(13),
          decoration: BoxDecoration(
            color: selected ? const Color(0xFF4A1B05) : RangoColors.raised,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: selected ? RangoColors.orange : const Color(0xFF443A34),
            ),
          ),
          child: Row(
            children: [
              Icon(icon, color: selected ? RangoColors.orange : RangoColors.muted),
              const SizedBox(width: 9),
              Expanded(
                child: Text(label, style: const TextStyle(fontWeight: FontWeight.w800)),
              ),
              Text(count, style: const TextStyle(color: RangoColors.muted)),
            ],
          ),
        ),
      );
}
