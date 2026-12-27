import 'package:flutter/foundation.dart';

import 'api_client.dart';

enum ServerStatus { checking, waking, awake, unreachable }

/// O servidor gratuito dorme e leva mais de meio minuto para voltar. Aqui ele
/// é chamado assim que o app abre, com uma espera maior que a das outras telas.
class ServerWaker extends ChangeNotifier {
  ServerWaker(
    this.api, {
    this.firstTry = const Duration(seconds: 3),
    this.nextTries = const Duration(seconds: 25),
    this.pause = const Duration(seconds: 2),
    this.tries = 5,
  });

  final ApiClient api;
  final Duration firstTry;
  final Duration nextTries;
  final Duration pause;
  final int tries;

  ServerStatus status = ServerStatus.checking;
  Future<bool>? _running;
  DateTime? _lastAwake;
  bool _disposed = false;

  /// Quem chama durante uma tentativa espera a mesma resposta.
  Future<bool> wake() => _running ??= _wake().whenComplete(() {
        _running = null;
      });

  /// O servidor volta a dormir depois de 15 minutos sem uso.
  Future<bool> ensureAwake() async {
    final last = _lastAwake;
    final recent =
        last != null && DateTime.now().difference(last) < const Duration(minutes: 10);
    return recent || await wake();
  }

  Future<bool> _wake() async {
    _set(ServerStatus.checking);
    for (var attempt = 0; attempt < tries; attempt += 1) {
      final reply = await api.ping(attempt == 0 ? firstTry : nextTries);
      if (reply == ServerReply.awake) {
        _lastAwake = DateTime.now();
        _set(ServerStatus.awake);
        return true;
      }
      if (_disposed) return false;
      // Sem rede não adianta esperar: tenta mais uma vez e mostra o aviso.
      if (reply == ServerReply.noNetwork && attempt >= 1) break;
      if (reply == ServerReply.slow) _set(ServerStatus.waking);
      if (attempt < tries - 1) await Future<void>.delayed(pause);
    }
    _set(ServerStatus.unreachable);
    return false;
  }

  void _set(ServerStatus value) {
    if (_disposed || status == value) return;
    status = value;
    notifyListeners();
  }

  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }
}
