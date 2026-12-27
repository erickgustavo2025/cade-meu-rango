import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../config/app_config.dart';
import '../../models/app_user.dart';
import '../../services/api_client.dart';
import '../../services/session_updates.dart';
import '../../theme/app_theme.dart';
import '../../widgets/brand.dart';

class OverviewPage extends StatefulWidget {
  const OverviewPage({
    super.key,
    required this.api,
    required this.user,
    required this.refreshSignal,
    required this.sessionUpdate,
  });

  final ApiClient api;
  final AppUser user;
  final ValueNotifier<int> refreshSignal;
  final ValueNotifier<Map<String, dynamic>?> sessionUpdate;

  @override
  State<OverviewPage> createState() => _OverviewPageState();
}

class _OverviewPageState extends State<OverviewPage> {
  Map<String, dynamic>? _session;
  Map<String, dynamic>? _menu;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    widget.refreshSignal.addListener(_load);
    widget.sessionUpdate.addListener(_applyUpdate);
    _load();
  }

  @override
  void dispose() {
    widget.refreshSignal.removeListener(_load);
    widget.sessionUpdate.removeListener(_applyUpdate);
    super.dispose();
  }

  /// A fila nova já veio no aviso; só busca quando ele não basta.
  void _applyUpdate() {
    final update = widget.sessionUpdate.value;
    if (update == null || !mounted) return;
    final merged = mergeSessionUpdate(
      _session,
      update,
      classroomId: widget.user.classroomId,
      now: DateTime.now(),
    );
    if (merged == null) {
      _load();
    } else {
      setState(() => _session = merged);
    }
  }

  Future<void> _load() async {
    if (!mounted) return;
    try {
      final result = await Future.wait([
        widget.api.get('/sessions/today'),
        widget.api.get('/menus/current'),
      ]);
      if (!mounted) return;
      setState(() {
        _session = result[0] is Map ? Map<String, dynamic>.from(result[0] as Map) : null;
        _menu = result[1] is Map ? Map<String, dynamic>.from(result[1] as Map) : null;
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

  Future<void> _setIntent(String status) async {
    try {
      await widget.api.post('/sessions/${_session!['id']}/intents/me', {'status': status});
      await _load();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Sua previsão foi salva.')),
        );
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(error.toString())));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Center(child: CircularProgressIndicator());
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
        children: [
          _WelcomeCard(user: widget.user),
          const SizedBox(height: 18),
          if (_error != null) _ErrorCard(message: _error!, retry: _load),
          if (_session == null)
            const _EmptySessionCard()
          else ...[
            _ReleaseCard(session: _session!, classroomId: widget.user.classroomId),
            if (widget.user.isStudent) ...[
              const SizedBox(height: 14),
              _IntentCard(
                selected: (_session!['myIntent'] as Map?)?['status']?.toString(),
                onSelected: _setIntent,
                enabled: _session!['countingOpen'] == true,
                opensAt: _session!['countingOpensAt'],
              ),
            ],
            const SizedBox(height: 18),
            const SectionHeading(eyebrow: 'Tempo real', title: 'Ordem de hoje'),
            const SizedBox(height: 10),
            ...List<Map<String, dynamic>>.from(
              (_session!['releases'] as List? ?? []).map(
                (item) => Map<String, dynamic>.from(item as Map),
              ),
            ).map(
              (release) => _ReleaseRow(
                release: release,
                highlighted: release['classroomId'] == widget.user.classroomId,
              ),
            ),
          ],
          const SizedBox(height: 18),
          const SectionHeading(eyebrow: 'Da cozinha', title: 'Cardápio da semana'),
          const SizedBox(height: 10),
          _MenuPreview(menu: _menu),
        ],
      ),
    );
  }
}

class _WelcomeCard extends StatelessWidget {
  const _WelcomeCard({required this.user});

  final AppUser user;

  @override
  Widget build(BuildContext context) {
    final classroom = user.classroom;
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF291309), RangoColors.charcoal],
        ),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: const Color(0xFF57301D)),
      ),
      child: Row(
        children: [
          if (classroom != null)
            ClassroomAvatar(classroom: classroom, size: 64)
          else
            Container(
              width: 60,
              height: 60,
              decoration: BoxDecoration(
                color: const Color(0xFF4A1B05),
                borderRadius: BorderRadius.circular(18),
              ),
              child: const Icon(Icons.admin_panel_settings_rounded,
                  color: RangoColors.orange, size: 34),
            ),
          const SizedBox(width: 15),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'OLÁ, ${friendlyName(user.name).split(' ').first.toUpperCase()}!',
                  style: Theme.of(context).textTheme.headlineSmall,
                ),
                const SizedBox(height: 5),
                Text(
                  classroom?['name']?.toString() ?? _roleLabel(user.role),
                  style: const TextStyle(color: RangoColors.muted),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ReleaseCard extends StatelessWidget {
  const _ReleaseCard({required this.session, required this.classroomId});
  final Map<String, dynamic> session;
  final String? classroomId;

  @override
  Widget build(BuildContext context) {
    final release = session['myRelease'] is Map
        ? Map<String, dynamic>.from(session['myRelease'] as Map)
        : null;
    final status = release?['status']?.toString();
    final isReleased = status == 'LIBERADA';
    final isNext = status == 'PROXIMA';
    final color = isReleased
        ? const Color(0xFF236B38)
        : isNext
            ? RangoColors.orange
            : const Color(0xFF27211E);
    final title = release == null
        ? _sessionStatus(session['status']?.toString())
        : isReleased
            ? 'SUA SALA FOI LIBERADA!'
            : isNext
                ? 'Sua sala é a próxima'
                : status == 'ENCERRADA'
                    ? 'Sua sala já foi liberada'
                    : 'Liberação prevista às ${_time(release['scheduledAt'])}';

    return Container(
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: isReleased || isNext ? Colors.white24 : const Color(0xFF4B403A),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(22),
        child: Row(
          children: [
            Icon(isReleased ? Icons.campaign_rounded : Icons.schedule_rounded,
                color: Colors.white, size: 42),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: Theme.of(context).textTheme.titleLarge?.copyWith(
                          color: Colors.white,
                          fontWeight: FontWeight.w900,
                        ),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    release == null
                        ? 'Acompanhe aqui a operação do almoço.'
                        : '${release['effectivePosition']}ª posição • atualização em tempo real',
                    style: const TextStyle(color: Colors.white70),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _IntentCard extends StatelessWidget {
  const _IntentCard({
    required this.selected,
    required this.onSelected,
    required this.enabled,
    required this.opensAt,
  });
  final String? selected;
  final Future<void> Function(String status) onSelected;
  final bool enabled;
  final dynamic opensAt;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Você vai almoçar hoje?',
                style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: FilledButton.tonalIcon(
                    onPressed: enabled ? () => onSelected('VAI_COMER') : null,
                    icon: Icon(selected == 'VAI_COMER' ? Icons.check_circle : Icons.restaurant),
                    label: const Text('Vou comer'),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: enabled ? () => onSelected('NAO_VAI_COMER') : null,
                    icon: Icon(selected == 'NAO_VAI_COMER' ? Icons.check_circle : Icons.block),
                    label: const Text('Não vou'),
                  ),
                ),
              ],
            ),
            if (!enabled) ...[
              const SizedBox(height: 10),
              Text('As respostas abrem às ${_time(opensAt)}.'),
            ],
          ],
        ),
      ),
    );
  }
}

class _ReleaseRow extends StatelessWidget {
  const _ReleaseRow({required this.release, required this.highlighted});
  final Map<String, dynamic> release;
  final bool highlighted;

  @override
  Widget build(BuildContext context) {
    final classroom = Map<String, dynamic>.from(release['classroom'] as Map);
    final punished = release['source'] == 'PUNICAO';
    return Card(
      color: highlighted ? const Color(0xFF3B1B0C) : null,
      child: ListTile(
        leading: ClassroomAvatar(
          classroom: classroom,
          size: 50,
          position: release['effectivePosition'] as int?,
        ),
        title: Text(classroom['name']?.toString() ?? 'Sala'),
        subtitle: Text('${_time(release['scheduledAt'])} • ${_releaseStatus(release['status'])}'),
        trailing: punished
            ? const Tooltip(message: 'Sala punida', child: Icon(Icons.gavel_rounded))
            : null,
      ),
    );
  }
}

class _MenuPreview extends StatelessWidget {
  const _MenuPreview({required this.menu});
  final Map<String, dynamic>? menu;

  @override
  Widget build(BuildContext context) {
    if (menu?['imageUrl'] == null) {
      return const Card(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Row(
            children: [
              Icon(Icons.image_not_supported_outlined),
              SizedBox(width: 12),
              Expanded(child: Text('O cardápio desta semana ainda não foi publicado.')),
            ],
          ),
        ),
      );
    }
    return Card(
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Image.network(
            AppConfig.absoluteUrl(menu!['imageUrl'] as String),
            fit: BoxFit.cover,
            errorBuilder: (_, __, ___) => const SizedBox(
              height: 180,
              child: Center(child: Icon(Icons.broken_image_outlined, size: 48)),
            ),
          ),
          if (menu!['note'] != null)
            Padding(
              padding: const EdgeInsets.all(14),
              child: Text(menu!['note'].toString()),
            ),
        ],
      ),
    );
  }
}

class _EmptySessionCard extends StatelessWidget {
  const _EmptySessionCard();

  @override
  Widget build(BuildContext context) => const Card(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Row(
            children: [
              Icon(Icons.event_busy_outlined, size: 34),
              SizedBox(width: 14),
              Expanded(child: Text('Ainda não há sessão de almoço publicada para hoje.')),
            ],
          ),
        ),
      );
}

class _ErrorCard extends StatelessWidget {
  const _ErrorCard({required this.message, required this.retry});
  final String message;
  final Future<void> Function() retry;

  @override
  Widget build(BuildContext context) => Card(
        color: Theme.of(context).colorScheme.errorContainer,
        child: ListTile(
          leading: const Icon(Icons.error_outline),
          title: Text(message),
          trailing: IconButton(onPressed: retry, icon: const Icon(Icons.refresh)),
        ),
      );
}

String _time(dynamic value) {
  final parsed = DateTime.tryParse(value?.toString() ?? '');
  return parsed == null ? '--:--' : DateFormat('HH:mm').format(parsed.toLocal());
}

String _releaseStatus(dynamic value) => switch (value?.toString()) {
      'PROXIMA' => 'próxima',
      'LIBERADA' => 'liberada',
      'ENCERRADA' => 'concluída',
      'IGNORADA' => 'não liberada',
      _ => 'aguardando',
    };

String _sessionStatus(dynamic value) => switch (value?.toString()) {
      'PUBLICADA' => 'Almoço programado',
      'EM_ANDAMENTO' => 'Liberações em andamento',
      'PAUSADA' => 'Liberações pausadas',
      'ENCERRADA' => 'Almoço encerrado',
      _ => 'Sessão em preparação',
    };

String _roleLabel(String role) => switch (role) {
      'GESTOR' => 'Gestão escolar',
      'COZINHA' => 'Equipe da cozinha',
      'FUNCIONARIO' => 'Equipe de apoio',
      'MONITORIA_GERAL' => 'Monitoria geral',
      'LIDER_MONITORIA' => 'Líder da monitoria geral',
      'REPRESENTANTE' => 'Representante de sala',
      _ => 'Aluno',
    };
