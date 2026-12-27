import 'package:socket_io_client/socket_io_client.dart' as io;

class LiveService {
  io.Socket? _socket;

  void connect({
    required String serverUrl,
    required String token,
    /// Recebe a sessão que veio no aviso, ou `null` quando é preciso buscar.
    required void Function(Map<String, dynamic>? session) onSessionChanged,
    required void Function() onAnswersChanged,
    void Function(Map<String, dynamic> payload)? onClassroomReleased,
  }) {
    disconnect();
    _socket = io.io(
      '$serverUrl/live',
      io.OptionBuilder()
          .setTransports(['websocket'])
          .setAuth({'token': token})
          .disableAutoConnect()
          .enableReconnection()
          .build(),
    );
    _socket!
      ..on('session.updated', (data) {
        if (data is Map && data['scope'] == 'answers') {
          onAnswersChanged();
          return;
        }
        final session = data is Map ? data['session'] : null;
        onSessionChanged(
          session is Map ? Map<String, dynamic>.from(session) : null,
        );
      })
      ..onReconnect((_) {
        // O que mudou enquanto estava sem rede não chega depois: busca de novo.
        onSessionChanged(null);
      })
      ..on('classroom.released', (data) {
        if (data is Map && onClassroomReleased != null) {
          onClassroomReleased(Map<String, dynamic>.from(data));
        }
      })
      ..connect();
  }

  void disconnect() {
    _socket?.dispose();
    _socket = null;
  }
}
