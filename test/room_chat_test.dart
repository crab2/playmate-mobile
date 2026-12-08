import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:origin_club/core/api/api_client.dart';
import 'package:origin_club/core/api/http_transport.dart';
import 'package:origin_club/core/api/realtime_socket.dart';
import 'package:origin_club/core/api/session_store.dart';
import 'package:origin_club/core/app_container.dart';
import 'package:origin_club/core/app_state.dart';
import 'package:origin_club/core/config/app_config.dart';
import 'package:origin_club/core/config/tenant_config.dart';
import 'package:origin_club/core/voice_room_models.dart';
import 'package:origin_club/features/account/account_repository.dart';
import 'package:origin_club/features/auth/auth_models.dart';
import 'package:origin_club/features/auth/auth_repository.dart';
import 'package:origin_club/features/auth/club_brand_repository.dart';
import 'package:origin_club/features/discovery/home_repository.dart';
import 'package:origin_club/features/discovery/playmate_catalog_repository.dart';
import 'package:origin_club/features/discovery/service_catalog_repository.dart';
import 'package:origin_club/features/orders/order_repository.dart';
import 'package:origin_club/features/orders/order_mappers.dart';
import 'package:origin_club/features/orders/room_models.dart';
import 'package:origin_club/features/orders/room_repository.dart';
import 'package:origin_club/features/voice/voice_engine.dart';
import 'package:origin_club/features/wallet/wallet_repository.dart';
import 'package:origin_club/screens/audition_screen.dart';
import 'package:origin_club/screens/support_chat_screen.dart';

import 'support/checkout_fixture.dart';

void main() {
  testWidgets('客服会话订阅文字房，收到回复自动显示，只合并本房消息', (tester) async {
    final socket = _RecordingSocket()..status = RealtimeSocketStatus.open;
    final state = checkoutState(
      CheckoutTransport(
        (r) => switch (r.path) {
          '/client/room/get' => {
            'id': '10',
            'chatRoomId': '20',
            'status': 'OPEN',
            'availableActions': ['SEND_MESSAGE'],
          },
          '/client/customer-service/messages/messages/page' => {'list': []},
          '/client/customer/reception-state' => {'receptionRequestVersion': 1},
          _ => throw StateError(r.path),
        },
      ),
      socket: socket,
    );
    addTearDown(state.dispose);
    await tester.pumpWidget(
      ClubScope(
        notifier: state,
        child: MaterialApp(
          home: SupportChatScreen(roomId: '10', owner: state.currentUser),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(
      socket.events.where((e) => e['event'] == 'chat.room.join').single['data'],
      {'roomId': '20'},
    );
    for (final id in ['20', '20', 'other']) {
      socket._messages.add(
        RealtimeEnvelope(
          event: 'chat.message.created',
          data: {
            'id': '7',
            'roomId': id,
            'senderName': '小林',
            'messageType': 1,
            'content': id == '20' ? '想玩哪个区？' : '其他房间',
          },
        ),
      );
    }
    await tester.pumpAndSettle();
    expect(find.text('想玩哪个区？'), findsOneWidget);
    expect(find.text('其他房间'), findsNothing);
    await tester.pumpWidget(const SizedBox());
    expect(socket.events.last, containsPair('event', 'chat.room.leave'));
  });
  test('PC 发来的消息会追加到当前订单房', () async {
    final socket = _RecordingSocket()..status = RealtimeSocketStatus.open;
    final state = _liveState(socket: socket);
    addTearDown(state.dispose);

    await state.debugHandleRoomEvent(
      const RealtimeEnvelope(
        event: 'chat.message.created',
        data: {
          'id': 'm-pc',
          'roomId': 'chat-1',
          'senderName': '牧马人',
          'content': '2222',
          'mine': false,
          'messageType': 1,
        },
      ),
    );

    expect(state.roomMessages.map((item) => item.content), ['2222']);
    expect(state.roomMessages.single.senderName, '牧马人');
    expect(state.roomMessages.single.mine, isFalse);
  });

  test('发消息走文字房 ID，并写入本端记录', () async {
    final socket = _RecordingSocket()..status = RealtimeSocketStatus.closed;
    final rooms = _RecordingRooms();
    final state = _liveState(socket: socket, rooms: rooms);
    addTearDown(state.dispose);

    await state.sendActiveRoomMessage('nihao wo shi da laoban');

    expect(rooms.sent, [
      {'roomId': 'chat-1', 'content': 'nihao wo shi da laoban'},
    ]);
    expect(state.roomMessages.single.content, 'nihao wo shi da laoban');
    expect(state.roomMessages.single.mine, isTrue);
  });

  test('WebSocket 就绪时按 PC 协议 join 并发送 chat.message.send', () async {
    final socket = _RecordingSocket()..status = RealtimeSocketStatus.open;
    final state = _liveState(socket: socket);
    addTearDown(state.dispose);

    final pending = state.sendActiveRoomMessage('111');
    await Future<void>.delayed(Duration.zero);

    expect(
      socket.events.map((item) => item['event']),
      containsAll(['chat.room.join', 'chat.message.send']),
    );
    final sent = socket.events.firstWhere(
      (item) => item['event'] == 'chat.message.send',
    );
    expect(sent['data'], containsPair('roomId', 'chat-1'));
    expect(sent['data'], containsPair('content', '111'));
    expect(sent['data'], containsPair('messageType', 1));
    expect(sent['data'], containsPair('receptionRequestVersion', 1));

    await state.debugHandleRoomEvent(
      RealtimeEnvelope(
        event: 'chat.message.ack',
        requestId: sent['requestId'] as String?,
        data: {
          'id': 'm-1',
          'roomId': 'chat-1',
          'content': '111',
          'senderName': '大老板',
          'mine': true,
          'messageType': 1,
          'clientMessageId': 'c-1',
        },
      ),
    );
    await pending;

    expect(state.roomMessages.single.content, '111');
  });

  testWidgets('试音房订阅文字房并显示最新回复，历史回读不会覆盖实时消息', (tester) async {
    _mockRoomPermission(tester, granted: false);
    final socket = _RecordingSocket();
    final order = checkoutOrderDto(status: 50, audition: true);
    final initialHistory = [
      for (var seq = 35; seq >= 1; seq--) _roomMessage(seq),
    ];
    final historyResponse = Completer<Object?>();
    var holdHistory = false;
    final transport = CheckoutTransport(
      (request) => switch (request.path) {
        '/client/customer-service/messages/messages/page' =>
          holdHistory ? historyResponse.future : {'list': initialHistory},
        _ => _auditionApi(request, order, _auditionRoom(1)),
      },
    );
    final state = checkoutState(transport, socket: socket);
    state.startRealtimeForTesting();
    await tester.pumpWidget(
      ClubScope(
        notifier: state,
        child: MaterialApp(
          home: AuditionScreen(order: mapClientOrderDetail(order)),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('房间沟通'));
    await tester.pumpAndSettle();
    expect(find.text('房间消息 35'), findsOneWidget);
    expect(find.text('房间消息 1'), findsNothing);

    final join = socket.events
        .where((e) => e['event'] == 'chat.room.join')
        .single;
    expect(join['data'], {'roomId': 'audition-chat'});
    expect(socket.events.where((e) => e['event'] == 'chat.sync'), isEmpty);
    socket._messages.add(
      RealtimeEnvelope(
        event: 'chat.room.joined',
        requestId: join['requestId'] as String,
        data: const {'roomId': 'audition-chat'},
      ),
    );
    await tester.pump();
    final sync = socket.events.where((e) => e['event'] == 'chat.sync').single;
    expect(sync['data'], {'roomId': 'audition-chat', 'lastMessageSeq': '35'});

    holdHistory = true;
    socket._messages.add(
      const RealtimeEnvelope(
        event: 'chat.room.updated',
        data: {'id': 'audition-chat', 'lastMessageSeq': '37'},
      ),
    );
    await tester.pump();
    expect(
      transport.calls.where((r) => r.path.endsWith('/messages/page')),
      hasLength(2),
    );
    for (final roomId in ['audition-chat', 'audition-chat', 'other-chat']) {
      socket._messages.add(
        RealtimeEnvelope(
          event: 'chat.message.created',
          data: _roomMessage(37, roomId: roomId),
        ),
      );
    }
    await tester.pumpAndSettle();
    expect(find.text('房间消息 37'), findsOneWidget);
    historyResponse.complete({
      'list': [_roomMessage(36), ...initialHistory],
    });
    await tester.pumpAndSettle();
    expect(state.roomMessages.map((m) => m.messageSeq), [
      for (var n = 1; n <= 37; n++) '$n',
    ]);
    expect(find.text('房间消息 37'), findsOneWidget);
    expect(find.text('房间消息 36'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    state.dispose();
  });

  testWidgets('试音房掉线后用当前房的历史补回对方消息', (tester) async {
    _mockRoomPermission(tester, granted: false);
    final order = checkoutOrderDto(status: 50, audition: true);
    var messages = <Map<String, Object>>[];
    final transport = CheckoutTransport(
      (request) => switch (request.path) {
        '/client/customer-service/messages/messages/page' => {'list': messages},
        _ => _auditionApi(request, order, _auditionRoom(1)),
      },
    );
    final state = checkoutState(transport);
    await tester.pumpWidget(
      ClubScope(
        notifier: state,
        child: MaterialApp(
          home: AuditionScreen(order: mapClientOrderDetail(order)),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(state.voicePhase, 'failed');
    await tester.tap(find.text('房间沟通'));
    await tester.pumpAndSettle();
    messages = [_roomMessage(1)];
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();
    expect(find.text('房间消息 1'), findsOneWidget);
    expect(
      transport.calls
          .where((r) => r.path.endsWith('/messages/page'))
          .last
          .query['roomId'],
      'audition-chat',
    );
    await tester.pumpWidget(const SizedBox());
    state.dispose();
  });

  testWidgets('玩家可追加陪玩上麦，并让已静音的在麦陪玩下麦', (tester) async {
    _mockRoomPermission(tester, granted: true);
    tester.view.physicalSize = const Size(375, 812);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final order = checkoutOrderDto(status: 50, audition: true);
    var room = _auditionRoom(10);
    final oldRead = Completer<Object?>();
    var delayRoster = false;
    final transport = CheckoutTransport((request) {
      if (request.path == '/client/room/audition/queue') {
        room = switch (request.body['action']) {
          'ADD' => _auditionRoom(11, second: 'CURRENT'),
          'FINISH' => _auditionRoom(12, first: 'DONE', second: 'CURRENT'),
          _ => throw StateError('Unexpected queue action'),
        };
        return room;
      }
      if (request.path == '/client/room/get' && delayRoster) {
        return oldRead.future;
      }
      return _auditionApi(request, order, room);
    });
    final state = checkoutState(transport);
    await tester.pumpWidget(
      ClubScope(
        notifier: state,
        child: MaterialApp(
          home: AuditionScreen(order: mapClientOrderDetail(order)),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(state.isVoiceOnline, isTrue);
    expect(find.textContaining('已上麦 · 静音'), findsOneWidget);

    delayRoster = true;
    final rosterUpdate = state.debugHandleRoomEvent(
      const RealtimeEnvelope(
        event: 'voice.room.audition.queue.changed',
        data: {'roomId': 'audition-room'},
      ),
    );
    await tester.tap(find.text('上麦'));
    await tester.pumpAndSettle();
    expect(find.text('下麦'), findsNWidgets(2));
    oldRead.complete(_auditionRoom(10));
    await rosterUpdate;
    await tester.pumpAndSettle();
    expect(find.text('下麦'), findsNWidgets(2));

    await tester.tap(find.text('下麦').first);
    await tester.pumpAndSettle();
    expect(find.textContaining('已听过'), findsOneWidget);
    expect(find.text('下麦'), findsOneWidget);
    final commands = transport.calls
        .where((r) => r.path == '/client/room/audition/queue')
        .toList();
    expect(commands.map((r) => r.body['action']), ['ADD', 'FINISH']);
    expect(commands.map((r) => r.body['targetUserId']), [
      'member-2',
      'member-1',
    ]);
    expect(commands.map((r) => r.body['expectedRoomVersion']), [10, 11]);
    expect(
      commands.every((r) => (r.body['requestNo'] as String).isNotEmpty),
      isTrue,
    );
    await tester.pumpWidget(const SizedBox());
    state.dispose();
  });
}

void _mockRoomPermission(WidgetTester tester, {required bool granted}) {
  const permission = MethodChannel('flutter.baseflow.com/permissions/methods');
  final messenger = tester.binding.defaultBinaryMessenger;
  messenger.setMockMethodCallHandler(permission, (call) async {
    return call.method == 'requestPermissions'
        ? {for (final id in call.arguments as List) id: granted ? 1 : 0}
        : null;
  });
  addTearDown(() => messenger.setMockMethodCallHandler(permission, null));
}

Map<String, Object> _roomMessage(int seq, {String roomId = 'audition-chat'}) =>
    {
      'id': 'm-$seq',
      'roomId': roomId,
      'messageSeq': '$seq',
      'senderName': '测试陪玩',
      'content': '房间消息 $seq',
      'messageType': 1,
    };

Map<String, Object> _auditionRoom(
  int version, {
  String first = 'CURRENT',
  String second = 'WAITING',
}) => {
  'id': 'audition-room',
  'chatRoomId': 'audition-chat',
  'orderId': 'order-1',
  'roomPurpose': 'AUDITION',
  'status': 'OPEN',
  'version': version,
  'auditionQueueVersion': 2,
  'availableActions': ['CONTROL_AUDITION_QUEUE'],
  'permissions': ['READ_MESSAGE', 'SEND_MESSAGE'],
  'members': [
    for (final entry in [first, second].indexed)
      {
        'userId': 'member-${entry.$1 + 1}',
        'userType': 2,
        'memberRole': 'AUDITION_CANDIDATE',
        'membershipStatus': 'JOINED',
        'rtcConnected': true,
        'microphoneEnabled': entry.$1 == 1 && entry.$2 == 'CURRENT',
        'auditionQueueState': entry.$2,
      },
  ],
};

Object _auditionApi(
  RecordedRequest request,
  Map<String, dynamic> order,
  Map<String, Object> room,
) => switch (request.path) {
  '/client/order/get' => order,
  '/client/order/audition/get' => {
    'auditionRoomVersion': room['version'],
    'candidates': [
      for (final n in [1, 2])
        {
          'playmateId': 'profile-$n',
          'playmateUserId': 'member-$n',
          'displayName': '候选陪玩 $n',
          'availableActions': ['SELECT_AND_PAY'],
        },
    ],
  },
  '/client/order/active-list' => {
    'items': [order],
  },
  '/client/order/page' ||
  '/client/customer-service/messages/messages/page' ||
  '/client/voice-call/pending-page' => {'list': []},
  '/client/room/join' || '/client/room/get' => room,
  '/client/room/trtc-credential/get' => {
    'sdkAppId': 1400000000,
    'rtcUserId': 'test-player',
    'strRoomId': 'test-room',
    'userSig': 'test-sig',
  },
  '/client/room/presence/report' => true,
  '/client/account/wallet/summary' => {'availableBalance': 500},
  _ => throw StateError(request.path),
};

ClubState _liveState({
  required _RecordingSocket socket,
  _RecordingRooms? rooms,
}) {
  final state = ClubState(
    container: _testContainer(
      rooms: rooms ?? _RecordingRooms(),
      realtime: socket,
    ),
  );
  state.currentUser = const CurrentAccount(
    id: 'player-1',
    mobile: '13800000000',
    identityCodes: ['PLAYER'],
    nickname: '大老板',
    avatarUrl: '',
    enabled: true,
    realname: true,
    playmate: false,
  );
  state.activeOrderRoom = const OrderRoomSnapshot(
    id: 'room-1',
    name: '订单履约房',
    chatRoomId: 'chat-1',
    orderId: 'order-1',
  );
  state.activeVoiceRoom = VoiceRoomSession(
    id: 'room-1',
    kind: VoiceRoomKind.order,
    playerName: '大老板',
    companionId: 'playmate-1',
    companionName: '牧马人',
    companionAvatarAsset: '',
    startedAt: DateTime.now(),
    companionJoined: true,
    orderNumber: 'ORD-1',
    roomId: 'room-1',
    chatRoomId: 'chat-1',
    live: true,
  );
  return state;
}

class _FakeTransport implements HttpTransport {
  @override
  Future<HttpResponse> request({
    required String method,
    required String path,
    Map<String, dynamic>? query,
    Object? body,
    HttpRequestOptions options = const HttpRequestOptions(),
  }) async {
    return const HttpResponse(status: 200, body: <String, dynamic>{});
  }
}

class _RecordingSocket implements RealtimeSocket {
  final events = <Map<String, Object?>>[];
  final _messages = StreamController<RealtimeEnvelope>.broadcast();
  final _statuses = StreamController<RealtimeSocketStatus>.broadcast();

  @override
  Stream<RealtimeEnvelope> get messages => _messages.stream;

  @override
  Stream<RealtimeSocketStatus> get statuses => _statuses.stream;

  @override
  RealtimeSocketStatus status = RealtimeSocketStatus.idle;

  @override
  Future<void> connect() async {
    status = RealtimeSocketStatus.open;
    _statuses.add(status);
  }

  @override
  Future<void> close({bool stopReconnect = true}) async {
    status = RealtimeSocketStatus.closed;
    _statuses.add(status);
  }

  @override
  void send({required String event, Object? data, String? requestId}) {
    events.add({'event': event, 'data': data, 'requestId': requestId});
  }

  @override
  void dispose() {
    _messages.close();
    _statuses.close();
  }
}

class _RecordingRooms extends RoomRepository {
  _RecordingRooms() : super(ApiClient(_FakeTransport()));

  final sent = <Map<String, String>>[];

  @override
  Future<RoomChatMessage> sendMessage({
    required String chatRoomId,
    required String content,
    String? clientMessageId,
  }) async {
    sent.add({'roomId': chatRoomId, 'content': content});
    return RoomChatMessage(
      id: 'http-${sent.length}',
      content: content,
      senderName: '大老板',
      mine: true,
      roomId: chatRoomId,
    );
  }
}

AppContainer _testContainer({
  required RoomRepository rooms,
  required RealtimeSocket realtime,
}) {
  final api = ApiClient(_FakeTransport());
  final session = SessionStore();
  return AppContainer(
    config: AppConfig.current,
    tenant: TenantConfig.packaged,
    session: session,
    api: api,
    auth: AuthRepository(api, session),
    brand: ClubBrandRepository(api),
    account: AccountRepository(api),
    wallet: WalletRepository(api),
    home: HomeRepository(api, 'CJZQ'),
    services: ServiceCatalogRepository(api, 'CJZQ'),
    playmates: PlaymateCatalogRepository(api, 'CJZQ'),
    orders: OrderRepository(api),
    rooms: rooms,
    realtime: realtime,
    voice: NoopVoiceEngine(),
  );
}
