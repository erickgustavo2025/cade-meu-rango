import 'package:material_ui/material_ui.dart';

import '../services/server_waker.dart';
import '../theme/app_theme.dart';

/// Some quando o servidor responde. Só aparece se ele demorar.
class ServerWakingNotice extends StatelessWidget {
  const ServerWakingNotice({super.key, required this.waker});
  final ServerWaker waker;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: waker,
        builder: (context, _) {
          if (waker.status != ServerStatus.waking) {
            return const SizedBox.shrink();
          }
          return Semantics(
            liveRegion: true,
            child: const Padding(
              padding: EdgeInsets.only(top: 18),
              child: Text(
                'Acordando o servidor. Isso pode levar cerca de um minuto na primeira vez do dia.',
                textAlign: TextAlign.center,
                style: TextStyle(color: RangoColors.cream, height: 1.4),
              ),
            ),
          );
        },
      );
}
