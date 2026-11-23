import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';

import 'config/app_config.dart';
import 'screens/home/home_shell.dart';
import 'screens/login_screen.dart';
import 'services/api_client.dart';
import 'services/auth_session.dart';
import 'theme/app_theme.dart';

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

  void _refresh() => setState(() {});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Cadê Meu Rango',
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
          ? const _StartupScreen()
          : session.user == null
              ? LoginScreen(session: session)
              : HomeShell(session: session),
    );
  }
}

class _StartupScreen extends StatelessWidget {
  const _StartupScreen();

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.lunch_dining_rounded, size: 72, color: Color(0xFFE65100)),
            SizedBox(height: 20),
            CircularProgressIndicator(),
          ],
        ),
      ),
    );
  }
}
