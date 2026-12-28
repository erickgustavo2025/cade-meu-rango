
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../services/api_client.dart';
import '../../services/file_saver.dart';
import '../../theme/app_theme.dart';
import '../../widgets/brand.dart';
import 'attendance_report_view.dart';
import 'monitoring_team_sheet.dart';

class ManagerPage extends StatefulWidget {
  const ManagerPage({
    super.key,
    required this.api,
    required this.refreshSignal,
    this.pending,
    required this.isLeader,
  });
  final ApiClient api;
  final ValueNotifier<int> refreshSignal;
  final ValueNotifier<bool>? pending;
  final bool isLeader;

  @override
  State<ManagerPage> createState() => _ManagerPageState();
}

class _ManagerPageState extends State<ManagerPage> {
  Map<String, dynamic>? _session;
  List<Map<String, dynamic>> _releases = [];
  bool _orderDirty = false;
  final _intervals = <String, int>{};

  void _clearDraft() {
    _orderDirty = false;
    _intervals.clear();
    widget.pending?.value = false;
  }

  void _changeInterval(Map<String, dynamic> release, int delta) {
    if (_saving) return;
    setState(() {
      final seconds = (release['intervalAfterSeconds'] as int) + delta;
      release['intervalAfterSeconds'] = seconds;
      _intervals[release['classroomId'] as String] = seconds;
      widget.pending?.value = true;
    });
  }
  List<Map<String, dynamic>> _classrooms = [];
  List<Map<String, dynamic>> _punishments = [];
  Map<String, dynamic>? _forecast;
  List<Map<String, dynamic>> _attendanceDetails = [];
  Map<String, dynamic>? _monitoringTeam;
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
    super.dispose();
  }

  int _request = 0;
  Future<void> _load() async {
    final request = ++_request;
    try {
      final result = await Future.wait([
        widget.api.get('/sessions/today'),
        widget.api.get('/classrooms'),
        widget.api.get('/punishments'),
        if (!widget.isLeader) widget.api.get('/users/monitoring-team'),
      ]);
      final session = result[0] is Map ? Map<String, dynamic>.from(result[0] as Map) : null;
      Map<String, dynamic>? forecast;
      List<Map<String, dynamic>> attendanceDetails = [];
      if (session != null && !widget.isLeader) {
        final management = await Future.wait([
          widget.api.get('/sessions/${session['id']}/forecast'),
          widget.api.get('/sessions/${session['id']}/attendance/details'),
        ]);
        forecast = Map<String, dynamic>.from(management[0] as Map);
        attendanceDetails = List<Map<String, dynamic>>.from(
          (management[1] as List).map(
            (item) => Map<String, dynamic>.from(item as Map),
          ),
        );
      }
      if (!mounted || request != _request) return;
      setState(() {
        if (_session?['id'] != session?['id']) _clearDraft();
        final order = _releases.map((r) => r['classroomId']).toList();
        _session = session;
        _releases = List<Map<String, dynamic>>.from(
          (session?['releases'] as List? ?? []).map(
            (item) => Map<String, dynamic>.from(item as Map),
          ),
        );
        if (_orderDirty) {
          final remaining = {for (final r in _releases) r['classroomId']: r};
          _releases = [
            for (final id in order)
              if (remaining.containsKey(id)) remaining.remove(id)!,
            ...remaining.values,
          ];
        }
        for (final release in _releases) {
          final seconds = _intervals[release['classroomId']];
          if (seconds != null) release['intervalAfterSeconds'] = seconds;
        }
        _classrooms = List<Map<String, dynamic>>.from(
          (result[1] as List).map((item) => Map<String, dynamic>.from(item as Map)),
        );
        _punishments = List<Map<String, dynamic>>.from(
          (result[2] as List).map((item) => Map<String, dynamic>.from(item as Map)),
        );
        _forecast = forecast;
        _attendanceDetails = attendanceDetails;
        _monitoringTeam = !widget.isLeader
            ? Map<String, dynamic>.from(result[3] as Map)
            : null;
        _loading = false;
        _error = null;
      });
    } catch (error) {
      if (mounted && request == _request) {
        setState(() {
          _loading = false;
          _error = error.toString();
        });
      }
    }
  }

  Future<void> _createTodaySession() async {
    var countingTime = const TimeOfDay(hour: 10, minute: 20);
    var releaseTime = const TimeOfDay(hour: 12, minute: 0);
    var interval = 30;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('Criar almoço de hoje'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.fact_check_outlined),
                title: const Text('Abertura da contagem'),
                subtitle: Text(countingTime.format(context)),
                onTap: () async {
                  final picked = await showTimePicker(
                    context: context,
                    initialTime: countingTime,
                  );
                  if (picked != null) {
                    setDialogState(() => countingTime = picked);
                  }
                },
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.schedule),
                title: const Text('Primeira liberação'),
                subtitle: Text(releaseTime.format(context)),
                onTap: () async {
                  final picked = await showTimePicker(
                    context: context,
                    initialTime: releaseTime,
                  );
                  if (picked != null) {
                    setDialogState(() => releaseTime = picked);
                  }
                },
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Intervalo padrão'),
                subtitle: Text('$interval segundos'),
                trailing: Wrap(
                  children: [
                    IconButton(
                      onPressed: interval > 10 ? () => setDialogState(() => interval -= 10) : null,
                      icon: const Icon(Icons.remove_circle_outline),
                    ),
                    IconButton(
                      onPressed: interval < 3600 ? () => setDialogState(() => interval += 10) : null,
                      icon: const Icon(Icons.add_circle_outline),
                    ),
                  ],
                ),
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('Cancelar')),
            FilledButton(onPressed: () => Navigator.pop(dialogContext, true), child: const Text('Criar')),
          ],
        ),
      ),
    );
    if (confirmed != true) return;
    final now = DateTime.now();
    final counting = DateTime(
      now.year,
      now.month,
      now.day,
      countingTime.hour,
      countingTime.minute,
    );
    final first = DateTime(
      now.year,
      now.month,
      now.day,
      releaseTime.hour,
      releaseTime.minute,
    );
    await _run(() async {
      await widget.api.post('/sessions', {
        'date': DateFormat('yyyy-MM-dd').format(now),
        'countingOpensAt': counting.toUtc().toIso8601String(),
        'firstReleaseAt': first.toUtc().toIso8601String(),
        'defaultIntervalSeconds': interval,
        'automaticRelease': true,
        'status': 'PUBLICADA',
      });
    }, success: 'Sessão criada com o rodízio e as punições do dia.');
  }

  Future<void> _editMonitoringTeam() async {
    final team = _monitoringTeam;
    if (team == null) return;
    final candidates = List<Map<String, dynamic>>.from(
      (team['candidates'] as List).map(
        (candidate) => Map<String, dynamic>.from(candidate as Map),
      ),
    );
    final leader = team['leader'] as Map?;
    final monitors = team['monitors'] as List? ?? const [];
    final selection = await showModalBottomSheet<Map<String, dynamic>>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: RangoColors.charcoal,
      builder: (_) => MonitoringTeamSheet(
        candidates: candidates,
        leaderId: leader?['id']?.toString(),
        monitorIds: monitors
            .map((monitor) => (monitor as Map)['id'].toString())
            .toSet(),
      ),
    );
    if (selection == null) return;
    await _run(() async {
      await widget.api.patch('/users/monitoring-team', selection);
    }, success: 'Equipe de monitoria atualizada.');
  }

  Future<void> _editSettings() async {
    final parsedCounting = DateTime.parse(
      _session!['countingOpensAt'] as String,
    ).toLocal();
    final parsedRelease = DateTime.parse(
      _session!['firstReleaseAt'] as String,
    ).toLocal();
    var countingTime = TimeOfDay.fromDateTime(parsedCounting);
    var releaseTime = TimeOfDay.fromDateTime(parsedRelease);
    var interval = _session!['defaultIntervalSeconds'] as int;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('Horários da operação'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Abertura da contagem'),
                subtitle: Text(countingTime.format(context)),
                trailing: const Icon(Icons.fact_check_outlined),
                onTap: () async {
                  final picked = await showTimePicker(
                    context: context,
                    initialTime: countingTime,
                  );
                  if (picked != null) {
                    setDialogState(() => countingTime = picked);
                  }
                },
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Primeira sala'),
                subtitle: Text(releaseTime.format(context)),
                trailing: const Icon(Icons.edit_calendar_outlined),
                onTap: () async {
                  final picked = await showTimePicker(
                    context: context,
                    initialTime: releaseTime,
                  );
                  if (picked != null) {
                    setDialogState(() => releaseTime = picked);
                  }
                },
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Mesmo intervalo para todas'),
                subtitle: Text('$interval segundos'),
                trailing: Wrap(
                  children: [
                    IconButton(
                      onPressed: interval > 10 ? () => setDialogState(() => interval -= 10) : null,
                      icon: const Icon(Icons.remove_circle_outline),
                    ),
                    IconButton(
                      onPressed: interval < 3600 ? () => setDialogState(() => interval += 10) : null,
                      icon: const Icon(Icons.add_circle_outline),
                    ),
                  ],
                ),
              ),
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('Cancelar')),
            FilledButton(onPressed: () => Navigator.pop(dialogContext, true), child: const Text('Aplicar')),
          ],
        ),
      ),
    );
    if (confirmed != true) return;
    final date = DateTime.parse(_session!['date'] as String);
    final counting = DateTime(
      date.year,
      date.month,
      date.day,
      countingTime.hour,
      countingTime.minute,
    );
    final first = DateTime(
      date.year,
      date.month,
      date.day,
      releaseTime.hour,
      releaseTime.minute,
    );
    await _run(() async {
      await widget.api.patch('/sessions/${_session!['id']}/settings', {
        'countingOpensAt': counting.toUtc().toIso8601String(),
        'firstReleaseAt': first.toUtc().toIso8601String(),
        'defaultIntervalSeconds': interval,
      });
    }, success: 'Horários atualizados.');
  }

  Future<void> _saveOrder() async {
    await _run(() async {
      await widget.api.put('/sessions/${_session!['id']}/order', {
        'classroomIds': _releases.map((release) => release['classroomId']).toList(),
      });
      if (!widget.isLeader) {
        await widget.api.put('/sessions/${_session!['id']}/intervals', {
          'releases': _releases
              .map(
                (release) => {
                  'classroomId': release['classroomId'],
                  'intervalAfterSeconds': release['intervalAfterSeconds'],
                },
              )
              .toList(),
        });
      }
      if (mounted) _clearDraft();
    }, success: widget.isLeader ? 'Ordem das salas salva.' : 'Ordem e intervalos salvos.');
  }

  Future<void> _toggleAutomatic(bool value) async {
    await _run(() async {
      await widget.api.patch('/sessions/${_session!['id']}/settings', {
        'automaticRelease': value,
      });
    });
  }

  Future<void> _newPunishment() async {
    String? classroomId = _classrooms.firstOrNull?['id'] as String?;
    var range = DateTimeRange(start: DateTime.now(), end: DateTime.now());
    final reason = TextEditingController();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('Aplicar punição à sala'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButtonFormField<String>(
                  initialValue: classroomId,
                  decoration: const InputDecoration(labelText: 'Sala'),
                  items: _classrooms
                      .map(
                        (room) => DropdownMenuItem<String>(
                          value: room['id'] as String,
                          child: Text(room['name'].toString()),
                        ),
                      )
                      .toList(),
                  onChanged: (value) => setDialogState(() => classroomId = value),
                ),
                const SizedBox(height: 12),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.date_range),
                  title: const Text('Período inclusivo'),
                  subtitle: Text(
                    '${DateFormat('dd/MM/yyyy').format(range.start)} a ${DateFormat('dd/MM/yyyy').format(range.end)}',
                  ),
                  onTap: () async {
                    final picked = await showDateRangePicker(
                      context: context,
                      firstDate: DateTime.now().subtract(const Duration(days: 30)),
                      lastDate: DateTime.now().add(const Duration(days: 365)),
                      initialDateRange: range,
                    );
                    if (picked != null) setDialogState(() => range = picked);
                  },
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: reason,
                  maxLength: 500,
                  maxLines: 3,
                  decoration: const InputDecoration(labelText: 'Motivo'),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dialogContext, false), child: const Text('Cancelar')),
            FilledButton(
              onPressed: () {
                if (classroomId == null || reason.text.trim().length < 3) return;
                Navigator.pop(dialogContext, true);
              },
              child: const Text('Aplicar'),
            ),
          ],
        ),
      ),
    );
    if (confirmed == true) {
      await _run(() async {
        await widget.api.post('/punishments', {
          'classroomId': classroomId,
          'startsOn': DateFormat('yyyy-MM-dd').format(range.start),
          'endsOn': DateFormat('yyyy-MM-dd').format(range.end),
          'reason': reason.text.trim(),
        });
      }, success: 'Punição salva. A sala irá para o fim nas datas informadas.');
    }
    reason.dispose();
  }

  Future<void> _cancelPunishment(String id) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: const Text('Cancelar punição?'),
        content: const Text('A sala voltará à posição anterior.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialog, false), child: const Text('Voltar')),
          TextButton(onPressed: () => Navigator.pop(dialog, true), child: const Text('Confirmar')),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    await _run(() async {
      await widget.api.patch('/punishments/$id/cancel', {});
    }, success: 'Punição cancelada.');
  }

  Future<void> _exportReport() async {
    final format = await showDialog<String>(
      context: context,
      builder: (dialogContext) => SimpleDialog(
        title: const Text('Formato da ata'),
        children: [
          SimpleDialogOption(
            onPressed: () => Navigator.pop(dialogContext, 'pdf'),
            child: const ListTile(
              leading: Icon(Icons.picture_as_pdf_rounded),
              title: Text('PDF'),
              subtitle: Text('Pronto para imprimir ou enviar'),
            ),
          ),
          SimpleDialogOption(
            onPressed: () => Navigator.pop(dialogContext, 'xlsx'),
            child: const ListTile(
              leading: Icon(Icons.table_chart_rounded),
              title: Text('Planilha XLSX'),
              subtitle: Text('Resumo e detalhamento em duas abas'),
            ),
          ),
        ],
      ),
    );
    if (format == null || _session == null) return;
    setState(() => _saving = true);
    try {
      final bytes = await widget.api.getBytes(
        '/sessions/${_session!['id']}/reports/attendance',
        query: {'format': format},
      );
      final date = DateFormat('yyyy-MM-dd').format(DateTime.now());
      final info = await saveAndOpen(bytes, 'ata-almoco-$date.$format');
      if (info != null && mounted) _message(info);
    } catch (error) {
      if (mounted) _message(error.toString());
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _run(Future<void> Function() operation, {String? success}) async {
    setState(() => _saving = true);
    try {
      await operation();
      await _load();
      if (mounted && success != null) _message(success);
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
      return Center(child: FilledButton.icon(onPressed: _load, icon: const Icon(Icons.refresh), label: Text(_error!)));
    }
    final editable = _session != null && const {'RASCUNHO', 'PUBLICADA'}.contains(_session!['status']);
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 36),
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  widget.isLeader ? 'Liderança da monitoria' : 'Painel do gestor',
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800),
                ),
              ),
              if (_saving) const CircularProgressIndicator(),
            ],
          ),
          const SizedBox(height: 14),
          if (!widget.isLeader) ...[
            _MonitoringTeamCard(
              team: _monitoringTeam,
              onEdit: _saving ? null : _editMonitoringTeam,
            ),
            const SizedBox(height: 18),
          ],
          if (_session == null)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(22),
                child: Column(
                  children: [
                    const Icon(Icons.event_available_outlined, size: 46),
                    const SizedBox(height: 10),
                    const Text('Não existe sessão para hoje.'),
                    const SizedBox(height: 12),
                    if (!widget.isLeader)
                      FilledButton.icon(
                        onPressed: _saving ? null : _createTodaySession,
                        icon: const Icon(Icons.add),
                        label: const Text('Criar sessão de hoje'),
                      ),
                  ],
                ),
              ),
            )
          else ...[
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: const Icon(Icons.schedule_rounded),
                      title: Text(
                        'Contagem às ${_time(_session!['countingOpensAt'])} • liberação às ${_time(_session!['firstReleaseAt'])}',
                      ),
                      subtitle: Text('${_session!['defaultIntervalSeconds']} s por padrão • ${switch (_session!['status']) {
                        'PUBLICADA' => 'Pronta para começar',
                        'EM_ANDAMENTO' => 'Em andamento',
                        'PAUSADA' => 'Pausada',
                        'ENCERRADA' => 'Encerrada',
                        _ => 'Em preparação',
                      }}'),
                      trailing: editable && !widget.isLeader
                          ? IconButton(onPressed: _saving ? null : _editSettings, icon: const Icon(Icons.edit))
                          : null,
                    ),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      title: const Text('Liberação automática'),
                      subtitle: const Text('O servidor libera cada sala no horário programado.'),
                      value: _session!['automaticRelease'] == true,
                      onChanged: !widget.isLeader &&
                              _session!['status'] != 'ENCERRADA' &&
                              !_saving
                          ? _toggleAutomatic
                          : null,
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 18),
            Row(
              children: [
                Expanded(
                  child: Text(widget.isLeader ? 'Ordem das salas' : 'Ordem e intervalos',
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
                ),
                if (editable)
                  FilledButton.icon(
                    onPressed: _saving ? null : _saveOrder,
                    icon: const Icon(Icons.save_rounded),
                    label: const Text('Salvar'),
                  ),
              ],
            ),
            const SizedBox(height: 6),
            Text(
              editable
                  ? widget.isLeader
                      ? 'Arraste as salas para definir a ordem.'
                      : 'Arraste as salas. O intervalo mostrado ocorre depois daquela sala.'
                  : 'A ordem fica bloqueada após o início da operação.',
            ),
            const SizedBox(height: 10),
            ReorderableListView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              buildDefaultDragHandles: false,
              itemCount: _releases.length,
              onReorder: editable
                  ? (oldIndex, newIndex) {
                      setState(() {
                        if (_saving) return;
                        _orderDirty = true;
                        widget.pending?.value = true;
                        if (newIndex > oldIndex) newIndex -= 1;
                        final item = _releases.removeAt(oldIndex);
                        _releases.insert(newIndex, item);
                      });
                    }
                  : (_, __) {},
              itemBuilder: (context, index) {
                final release = _releases[index];
                final classroom = Map<String, dynamic>.from(release['classroom'] as Map);
                return Card(
                  key: ValueKey(release['id']),
                  child: ListTile(
                    leading: ClassroomAvatar(
                      classroom: classroom,
                      size: 48,
                      position: index + 1,
                    ),
                    title: Text('${index + 1}. ${classroom['name']}'),
                    subtitle: Text(
                      widget.isLeader
                          ? '${_time(release['scheduledAt'])}${release['source'] == 'PUNICAO' ? ' • punida' : ''}'
                          : '${release['intervalAfterSeconds']} s depois${release['source'] == 'PUNICAO' ? ' • punida' : ''}',
                    ),
                    trailing: editable
                        ? Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (!widget.isLeader) ...[
                              IconButton(
                                onPressed: (release['intervalAfterSeconds'] as int) > 10
                                    ? () => _changeInterval(release, -10)
                                    : null,
                                icon: const Icon(Icons.remove_circle_outline),
                              ),
                              IconButton(
                                onPressed: (release['intervalAfterSeconds'] as int) < 3600
                                    ? () => _changeInterval(release, 10)
                                    : null,
                                icon: const Icon(Icons.add_circle_outline),
                              ),
                              ],
                              ReorderableDragStartListener(
                                index: index,
                                child: const Padding(
                                  padding: EdgeInsets.all(8),
                                  child: Icon(Icons.drag_handle_rounded),
                                ),
                              ),
                            ],
                          )
                        : null,
                  ),
                );
              },
            ),
            if (!widget.isLeader) ...[
              const SizedBox(height: 24),
              AttendanceReportView(
                forecast: _forecast,
                details: _attendanceDetails,
                exporting: _saving,
                onExport: _exportReport,
              ),
            ],
          ],
          const SizedBox(height: 24),
          Row(
            children: [
              Expanded(
                child: Text('Punições',
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
              ),
              FilledButton.tonalIcon(
                onPressed: _saving ? null : _newPunishment,
                icon: const Icon(Icons.gavel_rounded),
                label: const Text('Nova'),
              ),
            ],
          ),
          const SizedBox(height: 8),
          const Text('Durante o período, a sala vai automaticamente para o fim; as demais mantêm a ordem.'),
          const SizedBox(height: 10),
          if (_punishments.isEmpty)
            const Card(child: Padding(padding: EdgeInsets.all(20), child: Text('Nenhuma punição cadastrada.')))
          else
            ..._punishments.map((punishment) {
              final room = Map<String, dynamic>.from(punishment['classroom'] as Map);
              final canceled = punishment['canceledAt'] != null;
              return Card(
                child: ListTile(
                  leading: ClassroomAvatar(classroom: room, size: 48),
                  title: Text(room['name'].toString()),
                  subtitle: Text(
                    '${_date(punishment['startsOn'])} a ${_date(punishment['endsOn'])}\n${punishment['reason']}${canceled ? ' • cancelada' : ''}',
                  ),
                  isThreeLine: true,
                  trailing: canceled
                      ? null
                      : IconButton(
                          tooltip: 'Cancelar punição',
                          onPressed: _saving ? null : () => _cancelPunishment(punishment['id'] as String),
                          icon: const Icon(Icons.close),
                        ),
                ),
              );
            }),
        ],
      ),
    );
  }
}

class _MonitoringTeamCard extends StatelessWidget {
  const _MonitoringTeamCard({required this.team, required this.onEdit});

  final Map<String, dynamic>? team;
  final VoidCallback? onEdit;

  @override
  Widget build(BuildContext context) {
    final leader = team?['leader'] as Map?;
    final monitors = team?['monitors'] as List? ?? const [];
    final complete = leader != null && monitors.length == 3;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: const Color(0xFF4A1B05),
                    borderRadius: BorderRadius.circular(13),
                  ),
                  child: const Icon(
                    Icons.groups_rounded,
                    color: RangoColors.orange,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Equipe de monitoria',
                        style: TextStyle(fontSize: 17, fontWeight: FontWeight.w900),
                      ),
                      Text(
                        complete ? '1 líder • 3 monitores' : 'Seleção pendente',
                        style: TextStyle(
                          color: complete ? RangoColors.success : RangoColors.gold,
                        ),
                      ),
                    ],
                  ),
                ),
                OutlinedButton.icon(
                  onPressed: onEdit,
                  icon: const Icon(Icons.edit_rounded),
                  label: Text(complete ? 'Alterar' : 'Escolher'),
                ),
              ],
            ),
            if (leader != null || monitors.isNotEmpty) ...[
              const Divider(height: 28),
              if (leader != null)
                Text(
                  'Líder: ${friendlyName(leader['name'].toString())}',
                  style: const TextStyle(fontWeight: FontWeight.w800),
                ),
              if (monitors.isNotEmpty) ...[
                const SizedBox(height: 6),
                Text(
                  'Monitores: ${monitors.map((item) => friendlyName((item as Map)['name'].toString())).join(', ')}',
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: RangoColors.muted),
                ),
              ],
            ],
          ],
        ),
      ),
    );
  }
}

String _time(dynamic value) {
  final date = DateTime.tryParse(value?.toString() ?? '');
  return date == null ? '--:--' : DateFormat('HH:mm').format(date.toLocal());
}

String _date(dynamic value) {
  final date = DateTime.tryParse(value?.toString() ?? '');
  return date == null ? '--/--/----' : DateFormat('dd/MM/yyyy').format(date);
}

extension _FirstOrNull<T> on List<T> {
  T? get firstOrNull => isEmpty ? null : first;
}
