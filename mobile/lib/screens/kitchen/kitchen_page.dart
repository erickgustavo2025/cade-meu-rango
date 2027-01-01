import 'package:material_ui/material_ui.dart';
import '../../services/api_client.dart';
import '../../theme/app_theme.dart';
import '../../widgets/brand.dart';

class KitchenPage extends StatefulWidget {
  const KitchenPage({super.key, required this.api, required this.refreshSignal});
  final ApiClient api;
  final ValueNotifier<int> refreshSignal;

  @override
  State<KitchenPage> createState() => _KitchenPageState();
}

class _KitchenPageState extends State<KitchenPage> {
  Map<String, dynamic>? _session;
  Map<String, dynamic>? _forecast;
  bool _loading = true;
  bool _acting = false;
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
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final rawSession = await widget.api.get('/sessions/today');
      if (rawSession is! Map) {
        if (mounted) setState(() => _loading = false);
        return;
      }
      final session = Map<String, dynamic>.from(rawSession);
      final rawForecast = await widget.api.get('/sessions/${session['id']}/forecast');
      if (!mounted) return;
      setState(() {
        _session = session;
        _forecast = Map<String, dynamic>.from(rawForecast as Map);
        _loading = false;
        _error = null;
      });
    } catch (error) {
      if (mounted) {
        setState(() {
          _loading = false;
          _error = error.toString();
        });
      }
    }
  }

  Future<void> _action(String action) async {
    if (_session == null) return;
    if (action == 'end') {
      final remaining = (_session!['releases'] as List).where((r) =>
          ['AGUARDANDO', 'PROXIMA'].contains(r['status'])).length;
      final confirmed = await showDialog<bool>(
        context: context,
        builder: (dialog) => AlertDialog(
          title: const Text('Encerrar o almoço?'),
          content: Text('Ainda faltam $remaining salas. Você pode reabrir hoje.'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dialog, false), child: const Text('Voltar')),
            TextButton(onPressed: () => Navigator.pop(dialog, true), child: const Text('Encerrar')),
          ],
        ),
      );
      if (!mounted || confirmed != true) return;
    }
    setState(() => _acting = true);
    try {
      final releases = _session!['releases'] as List;
      final next = releases.where((r) => ['AGUARDANDO', 'PROXIMA'].contains(r['status'])).firstOrNull;
      await widget.api.post('/sessions/${_session!['id']}/$action',
        action == 'release-next' ? {'releaseId': next?['id']} : null);
      await _load();
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(error.toString())));
      }
    } finally {
      if (mounted) setState(() => _acting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Center(child: CircularProgressIndicator());
    if (_error != null) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(_error!, textAlign: TextAlign.center),
            const SizedBox(height: 12),
            FilledButton.icon(onPressed: _load, icon: const Icon(Icons.refresh), label: const Text('Tentar novamente')),
          ],
        ),
      );
    }
    if (_session == null) {
      return const Center(child: Text('O gestor ainda não criou a sessão de hoje.'));
    }

    final totals = Map<String, dynamic>.from(_forecast?['totals'] as Map? ?? {});
    final classrooms = List<Map<String, dynamic>>.from(
      (_forecast?['classrooms'] as List? ?? []).map(
        (item) => Map<String, dynamic>.from(item as Map),
      ),
    );
    final releases = List<Map<String, dynamic>>.from(
      (_session!['releases'] as List? ?? []).map(
        (item) => Map<String, dynamic>.from(item as Map),
      ),
    );
    final current = releases.where((release) => release['status'] == 'LIBERADA').firstOrNull;
    final next = releases.where((release) => release['status'] == 'PROXIMA').firstOrNull;

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          _OperationCard(
            session: _session!,
            current: current,
            next: next,
            acting: _acting,
            onAction: _action,
          ),
          const SizedBox(height: 18),
          const SectionHeading(
            eyebrow: 'Dados consolidados',
            title: 'Previsão da cozinha',
          ),
          const SizedBox(height: 10),
          Card(
            color: Theme.of(context).colorScheme.primaryContainer,
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Wrap(
                alignment: WrapAlignment.spaceAround,
                spacing: 20,
                runSpacing: 12,
                children: [
                  _Total(value: totals['willEat'] ?? 0, label: 'vão comer', icon: Icons.restaurant),
                  _Total(value: totals['willNotEat'] ?? 0, label: 'não vão comer', icon: Icons.no_food),
                  _Total(value: totals['present'] ?? 0, label: 'presentes', icon: Icons.how_to_reg),
                  _Total(value: totals['attendancePending'] ?? 0, label: 'presenças pendentes', icon: Icons.help_outline),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          ...classrooms.map((item) {
            final classroom = Map<String, dynamic>.from(item['classroom'] as Map);
            return Card(
              child: ListTile(
                leading: ClassroomAvatar(
                  classroom: classroom,
                  size: 50,
                  position: item['position'] as int?,
                ),
                title: Text(classroom['name'].toString()),
                subtitle: Text(
                  '${item['willEat']} vão comer • ${item['willNotEat']} não vão • ${item['present']} presentes',
                ),
                trailing: Text(
                  '${item['willEat']}',
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                        fontWeight: FontWeight.w900,
                        color: RangoColors.orange,
                      ),
                ),
              ),
            );
          }),
        ],
      ),
    );
  }
}

class _OperationCard extends StatelessWidget {
  const _OperationCard({
    required this.session,
    required this.current,
    required this.next,
    required this.acting,
    required this.onAction,
  });

  final Map<String, dynamic> session;
  final Map<String, dynamic>? current;
  final Map<String, dynamic>? next;
  final bool acting;
  final Future<void> Function(String action) onAction;

  @override
  Widget build(BuildContext context) {
    final status = session['status']?.toString();
    final firstRelease = DateTime.tryParse(
      session['firstReleaseAt']?.toString() ?? '',
    )?.toLocal();
    final canStart = firstRelease == null || !DateTime.now().isBefore(firstRelease);
    final currentRoom = current?['classroom'] as Map?;
    final nextRoom = next?['classroom'] as Map?;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                const Icon(Icons.soup_kitchen_rounded, size: 34),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Operação do almoço',
                          style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
                      Text(_statusLabel(status)),
                    ],
                  ),
                ),
                if (session['automaticRelease'] == true)
                  const Chip(label: Text('Automático'), avatar: Icon(Icons.timer_outlined, size: 18))
                else
                  const Chip(label: Text('Manual')),
              ],
            ),
            const Divider(height: 28),
            if (currentRoom != null)
              Text('Liberada agora: ${currentRoom['name']}',
                  style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
            if (nextRoom != null) Text('Próxima: ${nextRoom['name']}'),
            if (currentRoom == null && nextRoom == null)
              const Text('Nenhuma sala liberada até o momento.'),
            const SizedBox(height: 16),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                if (status == 'PUBLICADA')
                  FilledButton.icon(
                    onPressed: acting || !canStart ? null : () => onAction('start'),
                    icon: const Icon(Icons.play_arrow_rounded),
                    label: Text(
                      canStart
                          ? 'Iniciar'
                          : 'Disponível às ${_clock(firstRelease)}',
                    ),
                  ),
                if (status == 'EM_ANDAMENTO') ...[
                  FilledButton.icon(
                    onPressed: acting ? null : () => onAction('release-next'),
                    icon: const Icon(Icons.campaign_rounded),
                    label: const Text('Liberar próxima'),
                  ),
                  OutlinedButton.icon(
                    onPressed: acting ? null : () => onAction('pause'),
                    icon: const Icon(Icons.pause_rounded),
                    label: const Text('Pausar'),
                  ),
                ],
                if (status == 'ENCERRADA')
                  OutlinedButton(onPressed: acting ? null : () => onAction('reopen'), child: const Text('Reabrir almoço')),
                if (status == 'EM_ANDAMENTO' && current != null)
                  TextButton(onPressed: acting ? null : () => onAction('undo-release'), child: const Text('Desfazer liberação (10 s)')),
                if (status == 'PAUSADA')
                  FilledButton.icon(
                    onPressed: acting ? null : () => onAction('start'),
                    icon: const Icon(Icons.play_arrow_rounded),
                    label: const Text('Retomar'),
                  ),
                if (status == 'EM_ANDAMENTO' || status == 'PAUSADA')
                  TextButton.icon(
                    onPressed: acting ? null : () => onAction('end'),
                    icon: const Icon(Icons.stop_circle_outlined),
                    label: const Text('Encerrar'),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _Total extends StatelessWidget {
  const _Total({required this.value, required this.label, required this.icon});
  final dynamic value;
  final String label;
  final IconData icon;

  @override
  Widget build(BuildContext context) => Column(
        children: [
          Icon(icon),
          Text('$value', style: Theme.of(context).textTheme.headlineMedium?.copyWith(fontWeight: FontWeight.w900)),
          Text(label),
        ],
      );
}

String _statusLabel(String? status) => switch (status) {
      'PUBLICADA' => 'Pronta para começar',
      'EM_ANDAMENTO' => 'Em andamento',
      'PAUSADA' => 'Pausada',
      'ENCERRADA' => 'Encerrada',
      _ => 'Em preparação',
    };

extension _FirstOrNull<T> on Iterable<T> {
  T? get firstOrNull => isEmpty ? null : first;
}

String _clock(DateTime value) =>
    '${value.hour.toString().padLeft(2, '0')}:${value.minute.toString().padLeft(2, '0')}';
