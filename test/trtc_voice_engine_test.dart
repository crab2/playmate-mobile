import 'dart:async';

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
import 'package:origin_club/features/orders/room_models.dart';
import 'package:origin_club/features/orders/room_repository.dart';
import 'package:origin_club/features/voice/trtc_models.dart';
import 'package:origin_club/features/voice/trtc_voice_engine.dart';
import 'package:origin_club/features/voice/voice_engine.dart';
import 'package:origin_club/features/wallet/wallet_repository.dart';
import 'package:tencent_rtc_sdk/trtc_cloud.dart';
import 'package:tencent_rtc_sdk/trtc_cloud_def.dart';
import 'package:tencent_rtc_sdk/trtc_cloud_listener.dart';

const _credential = TrtcCredential(
  sdkAppId: 1400000001,
  rtcUserId: 'player-1',
  strRoomId: 'room-1',
  userSig: 'sig-1',
);

void main() {
  test('退出房间与立即重新进房严格串行，旧 exit 不会注销新 enter 的监听器', () async {
    final bridge = _FakeTrtcBridge();
    final engine = TrtcVoiceEngine(
      bridge: bridge,
      enterTimeout: const Duration(milliseconds: 120),
      retryEnterTimeout: const Duration(milliseconds: 120),
      exitTimeout: const Duration(milliseconds: 200),
      resetCooldown: Duration.zero,
      resetNativeOnFirstEnter: false,
    );
    addTearDown(engine.dispose);

    // 首次进房成功。
    bridge.autoCompleteEnter = true;
    await engine.enter(_credential);
    expect(engine.connected, isTrue);
    expect(bridge.activeCloud!.listeners.length, 1);

    // 触发退房但暂缓 onExitRoom 回调，同时立即发起下一次 enter。
    bridge.autoCompleteExit = false;
    final exitFuture = engine.exit();
    final reenterFuture = engine.enter(_credential);

    await Future<void>.delayed(const Duration(milliseconds: 20));
    expect(bridge.activeCloud!.exitCalls, 1);
    expect(bridge.activeCloud!.enterCalls, 1);

    // 放行旧退房的 onExitRoom，随后第二次 enter 才执行并成功连接。
    bridge.activeCloud!.emitExitRoom(0);
    await exitFuture;
    await reenterFuture;

    expect(engine.connected, isTrue);
    expect(bridge.activeCloud!.enterCalls, 2);
    expect(bridge.activeCloud!.listeners.length, 1);
  });

  test('首次进房超时会配对 exitRoom、销毁重建原生单例并自动重试成功', () async {
    final bridge = _FakeTrtcBridge()..failFirstEnterByHanging = true;
    final engine = TrtcVoiceEngine(
      bridge: bridge,
      enterTimeout: const Duration(milliseconds: 60),
      retryEnterTimeout: const Duration(milliseconds: 120),
      exitTimeout: const Duration(milliseconds: 80),
      resetCooldown: Duration.zero,
      resetNativeOnFirstEnter: false,
    );
    addTearDown(engine.dispose);

    await engine.enter(_credential);

    expect(engine.connected, isTrue);
    expect(bridge.destroyCount, 1);
    expect(bridge.createdClouds.length, 2);
    expect(bridge.createdClouds.first.exitCalls, greaterThanOrEqualTo(1));
    expect(bridge.createdClouds.first.listeners, isEmpty);
    expect(bridge.createdClouds.last.listeners.length, 1);
    expect(bridge.createdClouds.last.localAudioStarted, isTrue);
  });

  test('热重启保护在首次进房前主动清理遗留原生单例，避免卡死超时', () async {
    final bridge = _FakeTrtcBridge()..autoCompleteEnter = true;
    final engine = TrtcVoiceEngine(
      bridge: bridge,
      enterTimeout: const Duration(milliseconds: 120),
      retryEnterTimeout: const Duration(milliseconds: 120),
      exitTimeout: const Duration(milliseconds: 120),
      resetCooldown: Duration.zero,
      resetNativeOnFirstEnter: true,
    );
    addTearDown(engine.dispose);

    await engine.enter(_credential);

    expect(engine.connected, isTrue);
    expect(bridge.destroyCount, 1);
    expect(bridge.createdClouds.length, 2);
    expect(bridge.createdClouds.first.exitCalls, 1);
    expect(bridge.createdClouds.last.enterCalls, 1);
  });

  test('进房返回错误码时清理监听器并配对 exitRoom，后续重试可正常连接', () async {
    final bridge = _FakeTrtcBridge()..nextEnterResult = -3301;
    final engine = TrtcVoiceEngine(
      bridge: bridge,
      enterTimeout: const Duration(milliseconds: 120),
      retryEnterTimeout: const Duration(milliseconds: 120),
      exitTimeout: const Duration(milliseconds: 120),
      resetCooldown: Duration.zero,
      resetNativeOnFirstEnter: false,
    );
    addTearDown(engine.dispose);

    await expectLater(engine.enter(_credential), throwsStateError);
    expect(engine.connected, isFalse);
    expect(bridge.activeCloud!.exitCalls, 1);
    expect(bridge.activeCloud!.listeners, isEmpty);

    bridge.nextEnterResult = 28;
    await engine.enter(_credential);
    expect(engine.connected, isTrue);
    expect(bridge.activeCloud!.listeners.length, 1);
  });

  test('连接等待期间调用 exit() 立即中断进房等待而不卡满超时', () async {
    final bridge = _FakeTrtcBridge()..autoCompleteEnter = false;
    final engine = TrtcVoiceEngine(
      bridge: bridge,
      enterTimeout: const Duration(seconds: 10),
      retryEnterTimeout: const Duration(seconds: 10),
      exitTimeout: const Duration(milliseconds: 120),
      resetCooldown: Duration.zero,
      resetNativeOnFirstEnter: false,
    );
    addTearDown(engine.dispose);

    final enterFuture = engine.enter(_credential);
    await Future<void>.delayed(const Duration(milliseconds: 20));

    final watch = Stopwatch()..start();
    final exitFuture = engine.exit();
    await expectLater(enterFuture, throwsStateError);
    await exitFuture;
    watch.stop();

    expect(watch.elapsedMilliseconds, lessThan(1500));
    expect(engine.connected, isFalse);
    expect(bridge.activeCloud!.listeners, isEmpty);
  });

  testWidgets('ClubState 连续点击重连自动去重，且退出后立刻重进不被旧 DISCONNECTED 覆盖', (
    tester,
  ) async {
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
    final slowExit = Completer<void>();
    final slowEnter = Completer<void>();
    final voice = _ControllableVoice()
      ..connected = true
      ..pendingExit = slowExit;
    final state = ClubState(
      container: _testContainer(rooms: rooms, voice: voice),
    );
    addTearDown(state.dispose);
    _bindRoom(state);

    // 1. 退出房间（voice.exit 尚未完成）后立刻重新进入同一订单房。
    state.endVoiceRoom();
    expect(state.voicePhase, 'idle');
    _bindRoom(state, phase: 'idle');
    voice.pendingEnter = slowEnter;

    final firstRetry = state.retryOrderVoice();
    final secondRetry = state.retryOrderVoice();
    await tester.pump();

    // 放行旧 exit 与新 enter。
    slowExit.complete();
    slowEnter.complete();
    await Future.wait([firstRetry, secondRetry]);

    expect(voice.enterCount, 1);
    expect(state.voicePhase, 'connected');
    expect(state.isVoiceOnline, isTrue);
    expect(rooms.presences, ['CONNECTED']);

    state.endVoiceRoom();
    await tester.pump();
  });
}

class _FakeTrtcBridge implements TrtcCloudBridge {
  final List<_FakeTrtcCloud> createdClouds = [];
  _FakeTrtcCloud? activeCloud;
  int destroyCount = 0;

  bool autoCompleteEnter = true;
  bool autoCompleteExit = true;
  bool failFirstEnterByHanging = false;
  int? nextEnterResult;

  @override
  Future<TRTCCloud> sharedInstance() async {
    activeCloud ??= _FakeTrtcCloud(this);
    if (!createdClouds.contains(activeCloud)) {
      createdClouds.add(activeCloud!);
    }
    return activeCloud!;
  }

  @override
  void destroySharedInstance() {
    destroyCount += 1;
    activeCloud = null;
  }
}

class _FakeTrtcCloud extends Fake implements TRTCCloud {
  _FakeTrtcCloud(this.bridge);

  final _FakeTrtcBridge bridge;
  final List<TRTCCloudListener> listeners = [];
  int enterCalls = 0;
  int exitCalls = 0;
  bool localAudioStarted = false;
  bool localAudioMuted = true;
  bool remoteAudioMuted = true;

  @override
  void registerListener(TRTCCloudListener func) {
    listeners.add(func);
  }

  @override
  void unRegisterListener(TRTCCloudListener func) {
    listeners.remove(func);
  }

  @override
  void enterRoom(TRTCParams param, TRTCAppScene scene) {
    enterCalls += 1;
    if (bridge.failFirstEnterByHanging &&
        bridge.createdClouds.length == 1 &&
        enterCalls == 1) {
      return;
    }
    if (bridge.nextEnterResult != null) {
      final result = bridge.nextEnterResult!;
      bridge.nextEnterResult = null;
      scheduleMicrotask(() => emitEnterRoom(result));
      return;
    }
    if (bridge.autoCompleteEnter) {
      scheduleMicrotask(() => emitEnterRoom(32));
    }
  }

  @override
  void exitRoom() {
    exitCalls += 1;
    if (bridge.autoCompleteExit) {
      scheduleMicrotask(() => emitExitRoom(0));
    }
  }

  @override
  void enableAudioVolumeEvaluation(
    bool enable,
    TRTCAudioVolumeEvaluateParams params,
  ) {}

  @override
  void startLocalAudio(TRTCAudioQuality quality) {
    localAudioStarted = true;
  }

  @override
  void stopLocalAudio() {
    localAudioStarted = false;
  }

  @override
  void muteLocalAudio(bool mute) {
    localAudioMuted = mute;
  }

  @override
  void muteAllRemoteAudio(bool mute) {
    remoteAudioMuted = mute;
  }

  void emitEnterRoom(int result) {
    for (final listener in List<TRTCCloudListener>.from(listeners)) {
      listener.onEnterRoom?.call(result);
    }
  }

  void emitExitRoom(int reason) {
    for (final listener in List<TRTCCloudListener>.from(listeners)) {
      listener.onExitRoom?.call(reason);
    }
  }
}

void _bindRoom(ClubState state, {String phase = 'connected'}) {
  state.voicePhase = phase;
  state.voiceStatusLabel = phase == 'connected' ? '语音已连接' : '';
  state.currentUser = const CurrentAccount(
    id: 'player-1',
    mobile: '13800000000',
    identityCodes: ['PLAYER'],
    nickname: 'fD.',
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
        name: 'fD.',
        role: '玩家',
        voiceOnline: true,
      ),
    ],
  );
  state.activeVoiceRoom = VoiceRoomSession(
    id: 'room-1',
    kind: VoiceRoomKind.order,
    playerName: 'fD.',
    companionId: 'playmate-1',
    companionName: '牧马人',
    companionAvatarAsset: '',
    startedAt: DateTime.now(),
    companionJoined: true,
    orderNumber: 'ORD-1',
    orderId: 'order-1',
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
  Future<TrtcCredential> trtcCredential(String roomId) async => _credential;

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
      orderId: 'order-1',
      members: [
        OrderRoomMember(
          userId: 'player-1',
          name: 'fD.',
          role: '玩家',
          voiceOnline: true,
        ),
      ],
    );
  }
}

class _ControllableVoice implements VoiceEngine {
  @override
  bool connected = false;

  int enterCount = 0;
  int exitCount = 0;
  Completer<void>? pendingEnter;
  Completer<void>? pendingExit;

  @override
  Future<void> enter(TrtcCredential credential) async {
    enterCount += 1;
    await pendingEnter?.future;
    connected = true;
  }

  @override
  Future<void> exit() async {
    exitCount += 1;
    await pendingExit?.future;
    connected = false;
  }

  @override
  Future<void> setMicrophoneEnabled(bool enabled) async {}

  @override
  Future<void> setSpeakerEnabled(bool enabled) async {}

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
