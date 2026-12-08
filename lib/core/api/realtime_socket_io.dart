import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:uuid/uuid.dart';

import '../config/app_config.dart';
import 'realtime_socket.dart';
import 'session_store.dart';

const _reconnectDelays = <int>[1000, 2000, 5000, 10000, 30000];
const _heartbeatInterval = Duration(seconds: 25);
const _serverTimeout = Duration(seconds: 45);

RealtimeSocket createClientRealtimeSocket({
  required AppConfig config,
  required SessionStore session,
}) {
  return IoRealtimeSocket(config: config, session: session);
}

class IoRealtimeSocket implements RealtimeSocket {
  IoRealtimeSocket({
    required AppConfig config,
    required SessionStore session,
    this.clientName = 'origin-club-mobile',
  }) : _config = config,
       _session = session;

  final AppConfig _config;
  final SessionStore _session;
  final String clientName;
  final _messages = StreamController<RealtimeEnvelope>.broadcast();
  final _statuses = StreamController<RealtimeSocketStatus>.broadcast();
  final _random = Random();

  WebSocket? _socket;
  HttpClient? _httpClient;
  Timer? _reconnectTimer;
  Timer? _heartbeatTimer;
  bool _stopped = true;
  int _generation = 0;
  int _reconnectAttempt = 0;
  DateTime _lastServerMessageAt = DateTime.fromMillisecondsSinceEpoch(0);

  @override
  Stream<RealtimeEnvelope> get messages => _messages.stream;

  @override
  Stream<RealtimeSocketStatus> get statuses => _statuses.stream;

  @override
  RealtimeSocketStatus status = RealtimeSocketStatus.idle;

  @override
  Future<void> connect() async {
    final token = _session.accessToken ?? '';
    if (token.isEmpty) {
      _stopped = true;
      _setStatus(RealtimeSocketStatus.authFailed);
      return;
    }
    final current = _socket;
    if (current != null &&
        (current.readyState == WebSocket.open ||
            current.readyState == WebSocket.connecting)) {
      return;
    }

    _stopped = false;
    _clearReconnectTimer();
    final generation = ++_generation;
    _setStatus(
      _reconnectAttempt > 0
          ? RealtimeSocketStatus.reconnecting
          : RealtimeSocketStatus.connecting,
    );
    try {
      final url = buildClientSocketUrl(
        apiBaseUrl: _config.apiBaseUrl,
        token: token,
        client: clientName,
      ).toString();
      debugPrint('[realtime] connect $url');
      final socket = await WebSocket.connect(
        url,
        customClient: _client(),
      ).timeout(const Duration(seconds: 8));
      if (_stopped || generation != _generation) {
        await socket.close();
        return;
      }
      _socket = socket;
      _reconnectAttempt = 0;
      _lastServerMessageAt = DateTime.now();
      _setStatus(RealtimeSocketStatus.open);
      _startHeartbeat();
      socket.listen(
        _handleRaw,
        onError: (_) {
          if (generation == _generation) {
            _emitError('WebSocket connection error');
          }
        },
        onDone: () {
          if (generation == _generation) _handleClosed(socket);
        },
        cancelOnError: false,
      );
    } catch (error) {
      debugPrint('[realtime] connect failed: $error');
      if (_stopped || generation != _generation) return;
      _scheduleReconnect();
    }
  }

  @override
  Future<void> close({bool stopReconnect = true}) async {
    _stopped = stopReconnect;
    _generation += 1;
    _clearReconnectTimer();
    _stopHeartbeat();
    final socket = _socket;
    _socket = null;
    if (socket != null && socket.readyState != WebSocket.closed) {
      await socket.close();
    }
    if (_stopped) _setStatus(RealtimeSocketStatus.closed);
  }

  @override
  void dispose() {
    unawaited(close(stopReconnect: true));
    _httpClient?.close(force: true);
    _httpClient = null;
    if (!_messages.isClosed) unawaited(_messages.close());
    if (!_statuses.isClosed) unawaited(_statuses.close());
  }

  @override
  void send({required String event, Object? data, String? requestId}) {
    final socket = _socket;
    if (socket == null || socket.readyState != WebSocket.open) return;
    socket.add(
      jsonEncode({
        'event': event,
        'requestId': requestId ?? const Uuid().v4(),
        'timestamp': DateTime.now().millisecondsSinceEpoch,
        'data': data,
      }),
    );
  }

  void _handleRaw(dynamic raw) {
    _lastServerMessageAt = DateTime.now();
    final text = raw is String
        ? raw
        : raw is List<int>
        ? utf8.decode(raw)
        : raw.toString();
    final envelope = RealtimeEnvelope.tryParse(text);
    if (envelope == null) {
      _emitError('Invalid socket message');
      return;
    }
    if (envelope.event == 'socket.ping') {
      send(event: 'socket.pong', requestId: envelope.requestId);
    }
    if (!_messages.isClosed) _messages.add(envelope);
  }

  void _handleClosed(WebSocket socket) {
    _stopHeartbeat();
    if (_socket == socket) _socket = null;
    if (_stopped) {
      _setStatus(RealtimeSocketStatus.closed);
      return;
    }
    final code = socket.closeCode;
    if (code == 1008 || code == 4401 || code == 4403) {
      _stopped = true;
      _setStatus(RealtimeSocketStatus.authFailed);
      return;
    }
    _scheduleReconnect();
  }

  void _startHeartbeat() {
    _stopHeartbeat();
    _heartbeatTimer = Timer.periodic(_heartbeatInterval, (_) {
      final socket = _socket;
      if (socket == null || socket.readyState != WebSocket.open) return;
      if (DateTime.now().difference(_lastServerMessageAt) > _serverTimeout) {
        socket.close();
        return;
      }
      send(event: 'socket.ping');
    });
  }

  void _stopHeartbeat() {
    _heartbeatTimer?.cancel();
    _heartbeatTimer = null;
  }

  void _scheduleReconnect() {
    if (_stopped) return;
    _setStatus(RealtimeSocketStatus.reconnecting);
    final index = _reconnectAttempt.clamp(0, _reconnectDelays.length - 1);
    final delay = _reconnectDelays[index] + _random.nextInt(300);
    _reconnectAttempt += 1;
    _clearReconnectTimer();
    _reconnectTimer = Timer(Duration(milliseconds: delay), () {
      if (!_stopped) connect();
    });
  }

  void _clearReconnectTimer() {
    _reconnectTimer?.cancel();
    _reconnectTimer = null;
  }

  void _setStatus(RealtimeSocketStatus next) {
    status = next;
    if (!_statuses.isClosed) _statuses.add(next);
  }

  void _emitError(String message) {
    debugPrint('[realtime] $message');
    if (!_messages.isClosed) {
      _messages.add(
        RealtimeEnvelope(event: 'socket.error', data: {'message': message}),
      );
    }
  }

  HttpClient _client() {
    return _httpClient ??= () {
      final client = HttpClient();
      client.connectionTimeout = const Duration(seconds: 8);
      if (kDebugMode) {
        client.findProxy = (_) => 'DIRECT';
      }
      return client;
    }();
  }
}
