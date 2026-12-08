import '../config/app_config.dart';
import 'realtime_socket.dart';
import 'realtime_socket_stub.dart'
    if (dart.library.io) 'realtime_socket_io.dart' as impl;
import 'session_store.dart';

RealtimeSocket createClientRealtimeSocket({
  required AppConfig config,
  required SessionStore session,
}) {
  return impl.createClientRealtimeSocket(config: config, session: session);
}
