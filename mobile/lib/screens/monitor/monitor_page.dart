import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:intl/intl.dart';

import '../../services/api_client.dart';
import '../../theme/app_theme.dart';
import '../../widgets/brand.dart';

class MonitorPage extends StatefulWidget {
  const MonitorPage({
    super.key,
    required this.api,
    required this.refreshSignal,
  });

  final ApiClient api;
  final ValueNotifier<int> refreshSignal;

  @override
  State<MonitorPage> createState() => _MonitorPageState();
}

class _MonitorPageState extends State<MonitorPage> {
  Map<String, dynamic>? _session;
  Map<String, dynamic>? _monitor;
  Timer? _ticker;
  Duration _serverOffset = Duration.zero;
  bool _loading = true;
  bool _releasing = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    widget.refreshSignal.addListener(_load);
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted && _monitor != null) setState(() {});
    });
    _load();
  }

  @override
  void dispose() {
    widget.refreshSignal.removeListener(_load);
    _ticker?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final rawSession = await widget.api.get('/sessions/today');
      if (rawSession is! Map) {
        if (!mounted) return;
        setState(() {
          _session = null;
          _monitor = null;
          _loading = false;
          _error = null;
        });
        return;
      }
      final session = Map<String, dynamic>.from(rawSession);
      final rawMonitor = await widget.api.get('/sessions/${session['id']}/monitor');
      final monitor = Map<String, dynamic>.from(rawMonitor as Map);
      final serverNow = DateTime.parse(monitor['serverNow'] as String).toUtc();
      if (!mounted) return;
      setState(() {
        _session = session;
        _monitor = monitor;
        _serverOffset = serverNow.difference(DateTime.now().toUtc());
        _loading = false;
        _error = null;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = error.toString();
      });
    }
  }

  DateTime get _serverNow => DateTime.now().toUtc().add(_serverOffset);

  int _remaining(Map<String, dynamic>? release) {
    if (release == null) return 0;
    final scheduled = DateTime.parse(release['scheduledAt'] as String).toUtc();
    return (scheduled.difference(_serverNow).inMilliseconds / 1000)
        .ceil()
        .clamp(0, 86400)
        .toInt();
  }

  Future<void> _releaseNext() async {
    if (_session == null) return;
    setState(() => _releasing = true);
    try {
      await widget.api.post('/sessions/${_session!['id']}/release-next', {'releaseId': _monitor?['next']?['id']});
      await _load();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Sala liberada. Aguarde o intervalo da próxima sala.')),
        );
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(error.toString())),
        );
      }
    } finally {
      if (mounted) setState(() => _releasing = false);
    }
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
    if (_session == null || _monitor == null) {
      return const Center(child: Text('O gestor ainda não criou a operação de hoje.'));
    }

    final current = _monitor!['current'] is Map
        ? Map<String, dynamic>.from(_monitor!['current'] as Map)
        : null;
    final next = _monitor!['next'] is Map
        ? Map<String, dynamic>.from(_monitor!['next'] as Map)
        : null;
    final queue = List<Map<String, dynamic>>.from(
      (_monitor!['queue'] as List? ?? const []).map(
        (item) => Map<String, dynamic>.from(item as Map),
      ),
    );
    final remaining = _remaining(next);
    final automatic = _monitor!['automaticRelease'] == true;
    final running = _monitor!['status'] == 'EM_ANDAMENTO';
    final canRelease = running && !automatic && next != null && remaining == 0;

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          const SectionHeading(
            eyebrow: 'Operação ao vivo',
            title: 'Fila de liberação',
          ),
          const SizedBox(height: 12),
          Card(
            color: Theme.of(context).colorScheme.primaryContainer,
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text('AGORA', style: Theme.of(context).textTheme.labelLarge),
                  const SizedBox(height: 4),
                  Text(
                    current == null
                        ? 'Aguardando a primeira sala'
                        : _roomName(current),
                    style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                          fontWeight: FontWeight.w900,
                        ),
                  ),
                  const Divider(height: 28),
                  Text('PRÓXIMA', style: Theme.of(context).textTheme.labelLarge),
                  const SizedBox(height: 4),
                  Text(
                    next == null ? 'Fila concluída' : _roomName(next),
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                  ),
                  if (next != null) ...[
                    const SizedBox(height: 8),
                    Text(
                      _countdown(remaining),
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.displaySmall?.copyWith(
                            fontWeight: FontWeight.w900,
                            color: remaining == 0
                                ? RangoColors.success
                                : RangoColors.orange,
                          ),
                    ),
                    const SizedBox(height: 12),
                    FilledButton.icon(
                      onPressed: canRelease && !_releasing ? _releaseNext : null,
                      icon: _releasing
                          ? const SizedBox.square(
                              dimension: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.campaign_rounded),
                      label: Text(
                        automatic
                            ? 'Liberação automática ativada'
                            : remaining > 0
                                ? 'Aguarde o intervalo'
                                : 'Liberar esta sala',
                      ),
                    ),
                  ],
                  if (!running && next != null) ...[
                    const SizedBox(height: 10),
                    const Text(
                      'Aguardando o gestor iniciar a operação.',
                      textAlign: TextAlign.center,
                    ),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: 20),
          const SectionHeading(title: 'Todas as salas'),
          const SizedBox(height: 8),
          ...queue.map((release) {
            final status = release['status']?.toString();
            final isDone = const {'LIBERADA', 'ENCERRADA'}.contains(status);
            final seconds = _remaining(release);
            return Card(
              child: ListTile(
                leading: ClassroomAvatar(
                  classroom: Map<String, dynamic>.from(
                    release['classroom'] as Map,
                  ),
                  size: 50,
                  position: release['effectivePosition'] as int?,
                ),
                title: Text(_roomName(release)),
                subtitle: Text(
                  isDone
                      ? _status(status)
                      : '${DateFormat('HH:mm:ss').format(DateTime.parse(release['scheduledAt'] as String).toLocal())} • ${_countdown(seconds)}',
                ),
                trailing: Icon(
                  isDone
                      ? Icons.check_circle_rounded
                      : status == 'PROXIMA'
                          ? Icons.timer_rounded
                          : Icons.schedule_outlined,
                  color: isDone ? Colors.green : null,
                ),
              ),
            );
          }),
        ],
      ),
    );
  }
}

String _roomName(Map<String, dynamic> release) {
  final room = Map<String, dynamic>.from(release['classroom'] as Map);
  return room['name']?.toString() ?? 'Sala';
}

String _countdown(int seconds) {
  final minutes = seconds ~/ 60;
  final rest = seconds % 60;
  return '${minutes.toString().padLeft(2, '0')}:${rest.toString().padLeft(2, '0')}';
}

String _status(String? status) => switch (status) {
      'LIBERADA' => 'liberada agora',
      'ENCERRADA' => 'liberação concluída',
      'IGNORADA' => 'não liberada',
      _ => 'aguardando',
    };
