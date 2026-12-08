import 'dart:convert';

import 'json_codec.dart';

enum RealtimeSocketStatus {
  idle,
  connecting,
  open,
  reconnecting,
  closed,
  authFailed,
}

class RealtimeEnvelope {
  const RealtimeEnvelope({
    required this.event,
    this.requestId,
    this.timestamp,
    this.data,
  });

  final String event;
  final String? requestId;
  final int? timestamp;
  final dynamic data;

  static RealtimeEnvelope? tryParse(dynamic raw) {
    Object? decoded = raw;
    if (raw is String) {
      try {
        decoded = jsonDecode(raw);
      } catch (_) {
        return null;
      }
    }
    if (decoded is! Map) return null;
    final json = asJsonMap(decoded);
    final event = asString(json['event']);
    if (event.isEmpty) return null;
    final requestId = asString(json['requestId']);
    return RealtimeEnvelope(
      event: event,
      requestId: requestId.isEmpty ? null : requestId,
      timestamp: json['timestamp'] is num
          ? (json['timestamp'] as num).toInt()
          : null,
      data: json['data'],
    );
  }
}

Uri buildClientSocketUrl({
  required String apiBaseUrl,
  required String token,
  String client = 'origin-club-mobile',
}) {
  final uri = Uri.parse(apiBaseUrl);
  final scheme = uri.scheme == 'https' ? 'wss' : 'ws';
  final basePath = uri.path.replaceAll(RegExp(r'/+$'), '');
  final path = basePath.isEmpty ? '/ws' : '$basePath/ws';
  return Uri(
    scheme: scheme,
    userInfo: uri.userInfo,
    host: uri.host,
    // Omit the port so the WebSocket client uses the default ws/wss port.
    // Passing 0 produces an invalid `:0` endpoint on Android.
    port: uri.hasPort ? uri.port : null,
    path: path,
    queryParameters: {'token': token, 'client': client},
  );
}

abstract class RealtimeSocket {
  Stream<RealtimeEnvelope> get messages;
  Stream<RealtimeSocketStatus> get statuses;
  RealtimeSocketStatus get status;

  Future<void> connect();
  Future<void> close({bool stopReconnect = true});
  void send({required String event, Object? data, String? requestId});
  void dispose();
}
