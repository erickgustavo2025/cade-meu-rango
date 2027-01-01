import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:material_ui/material_ui.dart';
import '../../config/app_config.dart';
import '../../services/auth_session.dart';
import '../../services/live_service.dart';
import '../../services/update_service.dart';
import '../../widgets/brand.dart';
import '../kitchen/kitchen_page.dart';
import '../manager/manager_page.dart';
import '../menu/menu_page.dart';
import '../monitor/monitor_page.dart';
import '../representative/representative_page.dart';
import 'overview_page.dart';

class HomeShell extends StatefulWidget {
  const HomeShell({super.key, required this.session});
  final AuthSession session;

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  final LiveService _live = LiveService();
  final ValueNotifier<int> _refreshSignal = ValueNotifier(0);
  final _pending = ValueNotifier<bool>(false);
  int _selectedIndex = 0;

  Future<bool> _confirmNavigation() async {
    if (!_pending.value) return true;
    return await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: const Text('Alterações por salvar'),
        content: const Text('Há marcações, ordem ou intervalos por salvar. Deseja continuar?'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialog, false), child: const Text('Voltar')),
          TextButton(onPressed: () => Navigator.pop(dialog, true), child: const Text('Continuar')),
        ],
      ),
    ) ?? false;
  }
  bool _updateChecked = false;

  @override
  void initState() {
    super.initState();
    _live.connect(
      serverUrl: AppConfig.serverBaseUrl,
      token: widget.session.api.token!,
      onChanged: _refresh,
      onClassroomReleased: (payload) {
        if (!mounted) return;
        final isMyClassroom =
            payload['classroomId'] == widget.session.user?.classroomId;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            duration: const Duration(seconds: 8),
            backgroundColor: const Color(0xFF2E7D32),
            content: Text(
              isMyClassroom
                  ? 'Sua sala foi liberada! Pode ir ao refeitório.'
                  : 'Uma sala foi liberada. A fila já foi atualizada.',
            ),
          ),
        );
      },
    );
    WidgetsBinding.instance.addPostFrameCallback((_) => _checkUpdate());
  }

  @override
  void dispose() {
    _live.disconnect();
    _refreshSignal.dispose();
    _pending.dispose();
    super.dispose();
  }

  void _refresh() {
    if (mounted) _refreshSignal.value += 1;
  }

  Future<void> _checkUpdate() async {
    if (_updateChecked || kIsWeb) return;
    _updateChecked = true;
    try {
      final update = await UpdateService(widget.session.api).check();
      if (update != null && mounted) await _showUpdate(update);
    } catch (_) {
      // A checagem não impede o uso do app quando o servidor está temporariamente offline.
    }
  }

  Future<void> _showUpdate(UpdateInfo update) async {
    var downloading = false;
    var progress = 0.0;
    String? error;
    await showDialog<void>(
      context: context,
      barrierDismissible: !update.required,
      builder: (dialogContext) => PopScope(
        canPop: !update.required && !downloading,
        child: StatefulBuilder(
          builder: (context, setDialogState) => AlertDialog(
            icon: const Icon(Icons.system_update_rounded, size: 38),
            title: Text('Versão ${update.release['versionName']} disponível'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(update.release['releaseNotes']?.toString() ?? 'Nova atualização do app.'),
                if (update.required) ...[
                  const SizedBox(height: 12),
                  const Text(
                    'Esta atualização é obrigatória para continuar.',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                ],
                if (downloading) ...[
                  const SizedBox(height: 18),
                  LinearProgressIndicator(value: progress == 0 ? null : progress),
                  const SizedBox(height: 8),
                  Text(progress == 0 ? 'Preparando download...' : '${(progress * 100).round()}%'),
                ],
                if (error != null) ...[
                  const SizedBox(height: 12),
                  Text(error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
                ],
              ],
            ),
            actions: [
              if (!update.required && !downloading)
                TextButton(
                  onPressed: () => Navigator.pop(dialogContext),
                  child: const Text('Depois'),
                ),
              FilledButton.icon(
                onPressed: downloading
                    ? null
                    : () async {
                        setDialogState(() {
                          downloading = true;
                          error = null;
                        });
                        try {
                          await UpdateService(widget.session.api).downloadAndOpen(
                            update,
                            onProgress: (value) {
                              if (dialogContext.mounted) {
                                setDialogState(() => progress = value);
                              }
                            },
                          );
                          if (dialogContext.mounted) Navigator.pop(dialogContext);
                        } catch (exception) {
                          if (dialogContext.mounted) {
                            setDialogState(() {
                              downloading = false;
                              error = exception.toString();
                            });
                          }
                        }
                      },
                icon: const Icon(Icons.download_rounded),
                label: Text(downloading ? 'Baixando...' : 'Baixar APK'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  List<_HomeDestination> get _destinations {
    final user = widget.session.user!;
    return [
      _HomeDestination(
        label: 'Início',
        icon: Icons.home_outlined,
        selectedIcon: Icons.home_rounded,
        page: OverviewPage(
          api: widget.session.api,
          user: user,
          refreshSignal: _refreshSignal,
        ),
      ),
      if (user.isKitchen)
        _HomeDestination(
          label: 'Cozinha',
          icon: Icons.soup_kitchen_outlined,
          selectedIcon: Icons.soup_kitchen_rounded,
          page: KitchenPage(api: widget.session.api, refreshSignal: _refreshSignal),
        ),
      if (user.isRepresentative)
        _HomeDestination(
          label: 'Contagem',
          icon: Icons.fact_check_outlined,
          selectedIcon: Icons.fact_check_rounded,
          page: RepresentativePage(
            pending: _pending,
            api: widget.session.api,
            user: user,
            refreshSignal: _refreshSignal,
          ),
        ),
      if (user.isGeneralMonitor)
        _HomeDestination(
          label: 'Monitoria',
          icon: Icons.timer_outlined,
          selectedIcon: Icons.timer_rounded,
          page: MonitorPage(
            api: widget.session.api,
            refreshSignal: _refreshSignal,
          ),
        ),
      if (user.isManager || user.isMonitorLeader)
        _HomeDestination(
          label: user.isMonitorLeader ? 'Liderança' : 'Gestão',
          icon: Icons.tune_outlined,
          selectedIcon: Icons.tune_rounded,
          page: ManagerPage(
            pending: _pending,
            api: widget.session.api,
            refreshSignal: _refreshSignal,
            isLeader: user.isMonitorLeader,
          ),
        ),
      _HomeDestination(
        label: 'Cardápio',
        icon: Icons.restaurant_menu_outlined,
        selectedIcon: Icons.restaurant_menu_rounded,
        page: MenuPage(api: widget.session.api, canEdit: user.canEditMenu),
      ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final destinations = _destinations;
    if (_selectedIndex >= destinations.length) _selectedIndex = 0;
    return Scaffold(
      appBar: AppBar(
        title: const RangoLogo(compact: true),
        actions: [
          IconButton(onPressed: _refresh, icon: const Icon(Icons.refresh_rounded)),
          PopupMenuButton<String>(
            icon: const Icon(Icons.account_circle_outlined),
            onSelected: (value) async {
              if (value == 'logout' && await _confirmNavigation() && mounted) widget.session.logout();
            },
            itemBuilder: (context) => [
              PopupMenuItem(
                enabled: false,
                child: ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.account_circle_rounded),
                  title: Text(
                    widget.session.user!.name,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                  subtitle: Text(destinations[_selectedIndex].label),
                ),
              ),
              const PopupMenuItem(
                value: 'logout',
                child: ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(Icons.logout_rounded),
                  title: Text('Sair'),
                ),
              ),
            ],
          ),
        ],
      ),
      body: IndexedStack(
        index: _selectedIndex,
        children: destinations.map((destination) => destination.page).toList(),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _selectedIndex,
        onDestinationSelected: (index) async {
          if (index != _selectedIndex && await _confirmNavigation() && mounted) {
            setState(() => _selectedIndex = index);
          }
        },
        destinations: destinations
            .map(
              (destination) => NavigationDestination(
                icon: Icon(destination.icon),
                selectedIcon: Icon(destination.selectedIcon),
                label: destination.label,
              ),
            )
            .toList(),
      ),
    );
  }
}

class _HomeDestination {
  const _HomeDestination({
    required this.label,
    required this.icon,
    required this.selectedIcon,
    required this.page,
  });

  final String label;
  final IconData icon;
  final IconData selectedIcon;
  final Widget page;
}
