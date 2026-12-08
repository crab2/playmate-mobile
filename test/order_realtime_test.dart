import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:origin_club/core/api/realtime_socket.dart';
import 'package:origin_club/features/orders/order_realtime.dart';

class _FakeSocket implements RealtimeSocket {
  final messagesController = StreamController<RealtimeEnvelope>.broadcast();
  final statusesController = StreamController<RealtimeSocketStatus>.broadcast();
  var connectCount = 0;
  var closeCount = 0;

  @override
  Stream<RealtimeEnvelope> get messages => messagesController.stream;

  @override
  Stream<RealtimeSocketStatus> get statuses => statusesController.stream;

  @override
  RealtimeSocketStatus status = RealtimeSocketStatus.idle;

  @override
  Future<void> connect() async {
    connectCount += 1;
    status = RealtimeSocketStatus.open;
    statusesController.add(status);
  }

  @override
  Future<void> close({bool stopReconnect = true}) async {
    closeCount += 1;
    status = RealtimeSocketStatus.closed;
    statusesController.add(status);
  }

  @override
  void send({required String event, Object? data, String? requestId}) {}

  @override
  void dispose() {
    messagesController.close();
    statusesController.close();
  }
}

void main() {
  test('把 HTTPS API 地址转成已有 /ws 通道', () {
    final url = buildClientSocketUrl(
      apiBaseUrl: 'https://pdev.storeteam.cn/api/',
      token: 'tok-1',
    );
    expect(url.scheme, 'wss');
    expect(url.host, 'pdev.storeteam.cn');
    expect(url.hasPort, isFalse);
    expect(url.path, '/api/ws');
    expect(url.queryParameters['token'], 'tok-1');
    expect(url.queryParameters['client'], 'origin-club-mobile');
  });

  test('解析订单提示信封并保留雪花 ID 字符串', () {
    final envelope = RealtimeEnvelope.tryParse({
      'event': 'order.matching.changed',
      'requestId': null,
      'timestamp': 1730000000000,
      'data': {
        'eventId': 'evt-1',
        'resourceType': 'ORDER',
        'resourceId': '1938475629384756293',
        'resourceVersion': 5,
        'orderId': '1938475629384756293',
        'orderVersion': 5,
        'matchingStatus': 'PLAYER_CONFIRMING',
        'status': 50,
      },
    });
    expect(envelope?.event, 'order.matching.changed');
    final hint = OrderRealtimeHint.fromData(envelope?.data);
    expect(hint.resolvedOrderId, '1938475629384756293');
    expect(hint.resolvedVersion, 5);
    expect(hint.matchingStatus, 'PLAYER_CONFIRMING');
  });

  test('抢单成功后按 order.matching.changed 刷新对应订单', () async {
    final socket = _FakeSocket();
    addTearDown(socket.dispose);
    final hints = <OrderRealtimeHint>[];
    final coordinator = OrderRealtimeCoordinator(
      socket: socket,
      debounce: Duration.zero,
      onOrderHint: (hint) async => hints.add(hint),
    );
    addTearDown(coordinator.detach);
    coordinator.attach();
    await Future<void>.delayed(Duration.zero);

    socket.messagesController.add(
      const RealtimeEnvelope(
        event: 'order.matching.changed',
        data: {
          'eventId': 'grab-1',
          'orderId': 'ord-22',
          'orderVersion': 2,
          'matchingStatus': 'PLAYER_CONFIRMING',
          'status': 50,
        },
      ),
    );
    await Future<void>.delayed(Duration.zero);

    expect(hints, hasLength(1));
    expect(hints.single.resolvedOrderId, 'ord-22');
    expect(hints.single.matchingStatus, 'PLAYER_CONFIRMING');
    expect(socket.connectCount, 1);
  });

  test('聊天事件会交给房间回调而不是订单刷新', () async {
    final socket = _FakeSocket();
    addTearDown(socket.dispose);
    final rooms = <String>[];
    final coordinator = OrderRealtimeCoordinator(
      socket: socket,
      debounce: Duration.zero,
      onOrderHint: (_) async {},
      onRoomEvent: (envelope) async => rooms.add(envelope.event),
    );
    addTearDown(coordinator.detach);
    coordinator.attach();
    await Future<void>.delayed(Duration.zero);

    socket.messagesController.add(
      const RealtimeEnvelope(
        event: 'chat.message.created',
        data: {'roomId': '8001', 'content': '2222'},
      ),
    );
    socket.messagesController.add(
      const RealtimeEnvelope(
        event: 'chat.message.ack',
        requestId: 'chat-1',
        data: {'roomId': '8001', 'content': '111'},
      ),
    );
    await Future<void>.delayed(Duration.zero);

    expect(rooms, ['chat.message.created', 'chat.message.ack']);
  });

  test('相同 eventId 与更旧 version 会被丢弃', () async {
    final socket = _FakeSocket();
    addTearDown(socket.dispose);
    final hints = <OrderRealtimeHint>[];
    final coordinator = OrderRealtimeCoordinator(
      socket: socket,
      debounce: Duration.zero,
      onOrderHint: (hint) async => hints.add(hint),
    );
    addTearDown(coordinator.detach);
    coordinator.attach();
    await Future<void>.delayed(Duration.zero);

    void emit(String eventId, int version) {
      socket.messagesController.add(
        RealtimeEnvelope(
          event: 'order.changed',
          data: {
            'eventId': eventId,
            'resourceType': 'ORDER',
            'resourceId': 'ord-22',
            'resourceVersion': version,
            'orderId': 'ord-22',
            'orderVersion': version,
          },
        ),
      );
    }

    emit('evt-a', 4);
    emit('evt-a', 5);
    emit('evt-b', 3);
    emit('evt-c', 6);
    await Future<void>.delayed(Duration.zero);

    expect(hints.map((item) => item.resolvedVersion), [4, 6]);
  });

  test('短时间连续提示会合并成一次刷新', () async {
    final socket = _FakeSocket();
    addTearDown(socket.dispose);
    final hints = <OrderRealtimeHint>[];
    final coordinator = OrderRealtimeCoordinator(
      socket: socket,
      debounce: const Duration(milliseconds: 40),
      onOrderHint: (hint) async => hints.add(hint),
    );
    addTearDown(coordinator.detach);
    coordinator.attach();

    socket.messagesController.add(
      const RealtimeEnvelope(
        event: 'order.matching.changed',
        data: {'eventId': 'e1', 'orderId': 'ord-1', 'orderVersion': 1},
      ),
    );
    socket.messagesController.add(
      const RealtimeEnvelope(
        event: 'order.changed',
        data: {'eventId': 'e2', 'orderId': 'ord-1', 'orderVersion': 2},
      ),
    );
    await Future<void>.delayed(const Duration(milliseconds: 10));
    expect(hints, isEmpty);

    await Future<void>.delayed(const Duration(milliseconds: 50));
    expect(hints, hasLength(1));
    expect(hints.single.resolvedOrderId, 'ord-1');
    expect(hints.single.resolvedVersion, 2);
  });
}
