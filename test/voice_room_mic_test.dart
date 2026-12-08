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
import 'package:origin_club/core/mock_data.dart';
import 'package:origin_club/core/theme.dart';
import 'package:origin_club/core/voice_room_models.dart';
import 'package:origin_club/features/account/account_repository.dart';
import 'package:origin_club/features/auth/auth_models.dart';
import 'package:origin_club/features/auth/auth_repository.dart';
import 'package:origin_club/features/auth/club_brand_repository.dart';
import 'package:origin_club/features/discovery/home_repository.dart';
import 'package:origin_club/features/discovery/playmate_catalog_repository.dart';
import 'package:origin_club/features/discovery/service_catalog_repository.dart';
import 'package:origin_club/features/orders/order_repository.dart';
import 'package:origin_club/features/orders/room_models.dart';
import 'package:origin_club/features/orders/room_repository.dart';
import 'package:origin_club/features/voice/trtc_models.dart';
import 'package:origin_club/features/voice/voice_engine.dart';
import 'package:origin_club/features/wallet/wallet_repository.dart';
import 'package:origin_club/screens/voice_room_screen.dart';

void main() {
  test('关闭和重新开启麦克风均保持房间及成员语音在线', () async {
    final state = ClubState();
    _bindLiveLookingRoom(state);

    expect(state.isVoiceOnline, isTrue);
    expect(
      state.activeOrderRoom!.members
          .firstWhere((item) => item.userId == 'player-1')
          .voiceOnline,
      isTrue,
    );

    await state.toggleVoiceMicrophone();

    expect(state.voiceMicrophoneMuted, isTrue);
    expect(state.isVoiceOnline, isTrue);
    expect(state.voicePhase, 'connected');
    expect(state.voiceStatusLabel, '语音已连接');
    expect(
      state.activeOrderRoom!.members
          .firstWhere((item) => item.userId == 'player-1')
          .voiceOnline,
      isTrue,
    );
    expect(
      state.activeOrderRoom!.members
          .firstWhere((item) => item.userId == 'playmate-1')
          .voiceOnline,
      isTrue,
    );

    await state.toggleVoiceMicrophone();

    expect(state.isVoiceOnline, isTrue);
    expect(state.voiceMicrophoneMuted, isFalse);
    expect(
      state.activeOrderRoom!.members
          .firstWhere((item) => item.userId == 'player-1')
          .voiceOnline,
      isTrue,
    );
  });

  testWidgets('关闭麦克风后保持语音在线、可继续聊天且按钮可重新开麦', (tester) async {
    tester.view.physicalSize = const Size(375, 812);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final state = ClubState();
    final order = MockData.orders.firstWhere(
      (item) => item.id == 'ord-in-service',
    );
    state.startPlayerOrderVoice(order);

    await tester.pumpWidget(
      ClubScope(
        notifier: state,
        child: MaterialApp(
          theme: OriginTheme.dark(),
          home: const VoiceRoomScreen(),
        ),
      ),
    );
    await tester.pump();

    expect(state.isVoiceOnline, isTrue);
    expect(find.byKey(const Key('voice-mute-button')), findsOneWidget);

    await tester.tap(find.byKey(const Key('voice-mute-button')));
    await tester.pump();

    expect(state.isVoiceOnline, isTrue);
    expect(state.voiceMicrophoneMuted, isTrue);
    expect(find.text('语音未开启'), findsNothing);
    expect(find.text('麦克风已关闭'), findsOneWidget);
    expect(find.byTooltip('开启麦克风'), findsOneWidget);
    expect(find.byIcon(Icons.mic_off_rounded), findsOneWidget);

    await tester.enterText(
      find.byKey(const Key('voice-message-field')),
      '还在听，先打字',
    );
    await tester.tap(find.byKey(const Key('voice-send-button')));
    await tester.pump();

    expect(find.textContaining('还在听，先打字'), findsOneWidget);
    expect(state.activeVoiceRoom, isNotNull);

    await tester.tap(find.byKey(const Key('voice-mute-button')));
    await tester.pump();

    expect(state.isVoiceOnline, isTrue);
    expect(state.voiceMicrophoneMuted, isFalse);
    expect(find.byTooltip('关闭麦克风'), findsOneWidget);
    expect(find.text('麦克风已开启'), findsOneWidget);
  });

  testWidgets('关麦后本端仍在线但停止发言，对方发言状态不受影响', (tester) async {
    tester.view.physicalSize = const Size(375, 812);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final state = ClubState();
    _bindLiveLookingRoom(state);

    await tester.pumpWidget(
      ClubScope(
        notifier: state,
        child: MaterialApp(
          theme: OriginTheme.dark(),
          home: const VoiceRoomScreen(),
        ),
      ),
    );
    await tester.pump();

    expect(find.byKey(const Key('voice-speaking-count')), findsOneWidget);
    expect(find.text('2人发言'), findsOneWidget);

    await tester.tap(find.byKey(const Key('voice-mute-button')));
    await tester.pump();

    expect(find.text('1人发言'), findsOneWidget);
    expect(find.byKey(const Key('voice-seat-大老板')), findsOneWidget);
    expect(find.byKey(const Key('voice-seat-牧马人')), findsOneWidget);
    expect(state.isVoiceOnline, isTrue);
    expect(
      state.activeOrderRoom!.members.every((item) => item.voiceOnline),
      isTrue,
    );
    expect(find.text('语音已连接'), findsOneWidget);

    await tester.tap(find.byKey(const Key('voice-mute-button')));
    await tester.pump();

    expect(find.text('2人发言'), findsOneWidget);
  });

  test('开关麦只切换本地采集，不上下线、不重连且保留远端声音设置', () async {
    final rooms = _RecordingRooms();
    final voice = _RecordingVoice()..connected = true;
    final state = ClubState(
      container: _testContainer(rooms: rooms, voice: voice),
    );
    _bindLiveLookingRoom(state);
    final room = state.activeOrderRoom;
    final session = state.activeVoiceRoom;

    await state.toggleVoiceMicrophone();

    expect(state.activeOrderRoom, same(room));
    expect(state.activeVoiceRoom, same(session));
    expect(state.isVoiceOnline, isTrue);
    expect(voice.microphoneEnabled, isFalse);
    expect(voice.exitCount, 0);
    expect(voice.connected, isTrue);
    expect(state.voiceSpeakerEnabled, isTrue);
    expect(voice.speakerEnabled, isNull);
    expect(rooms.presences, isEmpty);

    state.toggleVoiceSpeaker();
    expect(voice.speakerEnabled, isFalse);

    await state.toggleVoiceMicrophone();

    expect(state.isVoiceOnline, isTrue);
    expect(voice.microphoneEnabled, isTrue);
    expect(voice.exitCount, 0);
    expect(state.voicePhase, 'connected');
    expect(state.voiceStatusLabel, '语音已连接');
    expect(state.activeOrderRoom, same(room));
    expect(state.activeVoiceRoom, same(session));
    expect(voice.microphoneRequests, [false, true]);
    expect(voice.speakerEnabled, isFalse);
    expect(state.voiceSpeakerEnabled, isFalse);
    expect(voice.enterCount, 0);
    expect(rooms.presences, isEmpty);
  });

  testWidgets('关麦超过在线超时仍持续心跳，主动退出才上报离线', (tester) async {
    const permissions = MethodChannel(
      'flutter.baseflow.com/permissions/methods',
    );
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      permissions,
      (call) async => call.method == 'requestPermissions'
          ? {for (final id in call.arguments as List) id: 1}
          : null,
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        permissions,
        null,
      ),
    );
    final rooms = _RecordingRooms();
    final voice = _RecordingVoice();
    final state = ClubState(
      container: _testContainer(rooms: rooms, voice: voice),
    );
    addTearDown(state.dispose);
    _bindLiveLookingRoom(state);

    await state.retryOrderVoice();
    expect(state.isVoiceOnline, isTrue);
    expect(rooms.presences, ['CONNECTED']);
    expect(voice.enterCount, 1);

    await state.toggleVoiceMicrophone();
    await tester.pump(const Duration(seconds: 46));

    expect(state.voiceMicrophoneMuted, isTrue);
    expect(state.isVoiceOnline, isTrue);
    expect(voice.connected, isTrue);
    expect(rooms.presences, List.filled(4, 'CONNECTED'));

    await state.toggleVoiceMicrophone();
    expect(voice.enterCount, 1);
    expect(rooms.presences, List.filled(4, 'CONNECTED'));

    await state.toggleVoiceMicrophone();
    state.endVoiceRoom();
    await tester.pump();

    expect(state.activeVoiceRoom, isNull);
    expect(state.isVoiceOnline, isFalse);
    expect(voice.connected, isFalse);
    expect(voice.exitCount, 1);
    expect(rooms.presences, [...List.filled(4, 'CONNECTED'), 'DISCONNECTED']);
    await tester.pump(const Duration(seconds: 30));
    expect(rooms.presences.length, 5);
  });

  test('麦克风切换失败保留原状态，随后仍可重试', () async {
    final rooms = _RecordingRooms();
    final voice = _RecordingVoice()
      ..connected = true
      ..failMicrophone = true;
    final state = ClubState(
      container: _testContainer(rooms: rooms, voice: voice),
    );
    _bindLiveLookingRoom(state);

    await expectLater(state.toggleVoiceMicrophone(), throwsStateError);
    expect(state.voiceMicrophoneMuted, isFalse);
    expect(state.isVoiceOnline, isTrue);
    expect(rooms.presences, isEmpty);

    voice.failMicrophone = false;
    await state.toggleVoiceMicrophone();
    expect(state.voiceMicrophoneMuted, isTrue);
    expect(state.isVoiceOnline, isTrue);
    expect(voice.exitCount, 0);
  });

  test('连续点击不会并发切换麦克风', () async {
    final rooms = _RecordingRooms();
    final pending = Completer<void>();
    final voice = _RecordingVoice()
      ..connected = true
      ..microphoneOperation = pending;
    final state = ClubState(
      container: _testContainer(rooms: rooms, voice: voice),
    );
    _bindLiveLookingRoom(state);

    final operation = state.toggleVoiceMicrophone();
    await state.toggleVoiceMicrophone();
    expect(voice.microphoneRequests, [false]);
    expect(state.voiceMicrophoneMuted, isFalse);

    pending.complete();
    await operation;
    expect(state.voiceMicrophoneMuted, isTrue);
    expect(state.isVoiceOnline, isTrue);

    await state.toggleVoiceMicrophone();
    expect(voice.microphoneRequests, [false, true]);
    expect(state.voiceMicrophoneMuted, isFalse);
    expect(rooms.presences, isEmpty);
  });

  test('退出房间后完成的静音操作不会恢复会话或改写麦克风状态', () async {
    final rooms = _RecordingRooms();
    final pending = Completer<void>();
    final voice = _RecordingVoice()
      ..connected = true
      ..microphoneOperation = pending;
    final state = ClubState(
      container: _testContainer(rooms: rooms, voice: voice),
    );
    _bindLiveLookingRoom(state);

    final operation = state.toggleVoiceMicrophone();
    state.endVoiceRoom();
    pending.complete();
    await operation;

    expect(state.activeVoiceRoom, isNull);
    expect(state.voiceMicrophoneMuted, isFalse);
    expect(state.isVoiceOnline, isFalse);
    expect(voice.exitCount, 1);
    expect(rooms.presences, ['DISCONNECTED']);
  });

  test('没有房间或正在连接时忽略麦克风切换', () async {
    final rooms = _RecordingRooms();
    final voice = _RecordingVoice();
    final state = ClubState(
      container: _testContainer(rooms: rooms, voice: voice),
    );
    await state.toggleVoiceMicrophone();
    expect(state.isVoiceOnline, isFalse);

    _bindLiveLookingRoom(state);
    state.voicePhase = 'connecting';
    await state.toggleVoiceMicrophone();
    expect(state.isVoiceOnline, isFalse);
    expect(voice.microphoneRequests, isEmpty);
    expect(voice.enterCount, 0);
    expect(rooms.presences, isEmpty);
  });
}

void _bindLiveLookingRoom(ClubState state) {
  state.voicePhase = 'connected';
  state.voiceStatusLabel = '语音已连接';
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
    members: [
      OrderRoomMember(
        userId: 'player-1',
        name: '大老板',
        role: '玩家',
        voiceOnline: true,
      ),
      OrderRoomMember(
        userId: 'playmate-1',
        name: '牧马人',
        role: '陪玩',
        voiceOnline: true,
      ),
    ],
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
    orderNumber: 'ORD-CJZQ-20260818-000005',
    roomId: 'room-1',
    chatRoomId: 'chat-1',
    live: true,
  );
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

class _FakeSocket implements RealtimeSocket {
  @override
  Stream<RealtimeEnvelope> get messages => const Stream.empty();

  @override
  Stream<RealtimeSocketStatus> get statuses => const Stream.empty();

  @override
  RealtimeSocketStatus status = RealtimeSocketStatus.idle;

  @override
  Future<void> connect() async {}

  @override
  Future<void> close({bool stopReconnect = true}) async {}

  @override
  void send({required String event, Object? data, String? requestId}) {}

  @override
  void dispose() {}
}

class _RecordingRooms extends RoomRepository {
  _RecordingRooms() : super(ApiClient(_FakeTransport()));

  final List<String> presences = [];

  @override
  Future<TrtcCredential> trtcCredential(String roomId) async {
    return const TrtcCredential(
      sdkAppId: 1,
      rtcUserId: 'player-1',
      strRoomId: 'room-1',
      userSig: 'test-signature',
    );
  }

  @override
  Future<void> reportPresence(String roomId, String presenceStatus) async {
    presences.add(presenceStatus);
  }

  @override
  Future<OrderRoomSnapshot> get(String roomId) async {
    return const OrderRoomSnapshot(
      id: 'room-1',
      name: '订单履约房',
      chatRoomId: 'chat-1',
      members: [
        OrderRoomMember(
          userId: 'player-1',
          name: '大老板',
          role: '玩家',
          voiceOnline: true,
        ),
        OrderRoomMember(
          userId: 'playmate-1',
          name: '牧马人',
          role: '陪玩',
          voiceOnline: true,
        ),
      ],
    );
  }
}

class _RecordingVoice implements VoiceEngine {
  @override
  bool connected = false;

  bool? microphoneEnabled;
  bool? speakerEnabled;
  bool failMicrophone = false;
  Completer<void>? microphoneOperation;
  final List<bool> microphoneRequests = [];
  int enterCount = 0;
  int exitCount = 0;

  @override
  Future<void> enter(TrtcCredential credential) async {
    enterCount += 1;
    connected = true;
  }

  @override
  Future<void> exit() async {
    exitCount += 1;
    connected = false;
  }

  @override
  Future<void> setMicrophoneEnabled(bool enabled) async {
    microphoneRequests.add(enabled);
    if (failMicrophone) throw StateError('Microphone unavailable');
    await microphoneOperation?.future;
    microphoneEnabled = enabled;
  }

  @override
  Future<void> setSpeakerEnabled(bool enabled) async {
    speakerEnabled = enabled;
  }

  @override
  void dispose() {}
}

AppContainer _testContainer({
  required RoomRepository rooms,
  required VoiceEngine voice,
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
    realtime: _FakeSocket(),
    voice: voice,
  );
}
