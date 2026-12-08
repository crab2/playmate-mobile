import '../config/app_config.dart';
import 'realtime_socket.dart';
import 'session_store.dart';

RealtimeSocket createClientRealtimeSocket({
  required AppConfig config,
  required SessionStore session,
}) {
  return NoopRealtimeSocket();
}

class NoopRealtimeSocket implements RealtimeSocket {
  @override
  final Stream<RealtimeEnvelope> messages = const Stream.empty();

  @override
  final Stream<RealtimeSocketStatus> statuses = const Stream.empty();

  @override
  RealtimeSocketStatus status = RealtimeSocketStatus.idle;

  @override
  Future<void> connect() async {
    status = RealtimeSocketStatus.closed;
  }

  @override
  Future<void> close({bool stopReconnect = true}) async {
    status = RealtimeSocketStatus.closed;
  }

  @override
  void send({required String event, Object? data, String? requestId}) {}

  @override
  void dispose() {
    status = RealtimeSocketStatus.closed;
  }
}
