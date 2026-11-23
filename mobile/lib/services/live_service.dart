import 'package:socket_io_client/socket_io_client.dart' as io;

class LiveService {
  io.Socket? _socket;

  void connect({
    required String serverUrl,
    required String token,
    required void Function() onChanged,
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
      ..on('session.updated', (_) => onChanged())
      ..on('classroom.released', (data) {
        onChanged();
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
