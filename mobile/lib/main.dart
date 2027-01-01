import 'package:cupertino_ui/cupertino_ui.dart' show GlobalCupertinoLocalizations;
import 'package:material_ui/material_ui.dart';
import 'package:flutter_localizations/flutter_localizations.dart' show GlobalWidgetsLocalizations;

import 'config/app_config.dart';
import 'screens/home/home_shell.dart';
import 'screens/login_screen.dart';
import 'services/api_client.dart';
import 'services/auth_session.dart';
import 'services/server_waker.dart';
import 'theme/app_theme.dart';
import 'widgets/server_waking_notice.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const RangoApplication());
}

class RangoApplication extends StatefulWidget {
  const RangoApplication({super.key});

  @override
  State<RangoApplication> createState() => _RangoApplicationState();
}

class _RangoApplicationState extends State<RangoApplication> {
  late final AuthSession session;
  final _navigator = GlobalKey<NavigatorState>();

  @override
  void initState() {
    super.initState();
    session = AuthSession(ApiClient(AppConfig.apiBaseUrl))..addListener(_refresh);
    session.restore();
  }

  @override
  void dispose() {
    session.removeListener(_refresh);
    session.dispose();
    super.dispose();
  }

  void _refresh() {
    // Fecha janelas abertas de quem saiu, para elas não cobrirem o login.
    if (session.user == null) {
      _navigator.currentState?.popUntil((route) => route.isFirst);
    }
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Cadê Meu Rango',
      navigatorKey: _navigator,
      debugShowCheckedModeBanner: false,
      locale: const Locale('pt', 'BR'),
      supportedLocales: const [Locale('pt', 'BR')],
      localizationsDelegates: const [
        GlobalMaterialLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
      ],
      theme: AppTheme.dark,
      home: !session.initialized
          ? _StartupScreen(waker: session.waker)
          : session.waitingConnection
              ? _OfflineScreen(session: session)
              : session.user == null
                  ? LoginScreen(session: session)
                  : HomeShell(session: session),
    );
  }
}

class _StartupScreen extends StatelessWidget {
  const _StartupScreen({required this.waker});
  final ServerWaker waker;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.lunch_dining_rounded, size: 72, color: Color(0xFFE65100)),
              const SizedBox(height: 20),
              const CircularProgressIndicator(),
              ServerWakingNotice(waker: waker),
            ],
          ),
        ),
      ),
    );
  }
}

class _OfflineScreen extends StatelessWidget {
  const _OfflineScreen({required this.session});
  final AuthSession session;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.cloud_off_rounded, size: 64, color: Color(0xFFE65100)),
              const SizedBox(height: 20),
              Text(
                'Sem conexão com o servidor',
                style: Theme.of(context).textTheme.titleLarge,
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 10),
              const Text(
                'Seu login continua guardado neste aparelho. Confira a internet e tente de novo.',
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 22),
              FilledButton.icon(
                onPressed: session.retry,
                icon: const Icon(Icons.refresh_rounded),
                label: const Text('Tentar de novo'),
              ),
              TextButton(
                onPressed: session.logout,
                child: const Text('Sair desta conta'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
