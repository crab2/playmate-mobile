import 'package:flutter/material.dart';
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
import 'package:origin_club/main.dart';
import 'package:origin_club/screens/voice_room_screen.dart';
import 'package:origin_club/widgets/voice_room_exit_dialog.dart';
import 'package:origin_club/widgets/voice_room_floating_bubble.dart';

void main() {
  testWidgets('点击右上角 X 最小化订单语音房为旋转圆形浮球，语音保持在线且点击浮球可重新打开', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final state = ClubState();
    addTearDown(state.dispose);

    await _enterDemoOrderVoiceRoom(tester, state);
    final initialSession = state.activeVoiceRoom!;

    expect(find.byKey(const Key('minimize-voice-room')), findsOneWidget);
    expect(find.byIcon(Icons.close_rounded), findsOneWidget);

    await tester.tap(find.byKey(const Key('minimize-voice-room')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));

    expect(state.activeVoiceRoom, same(initialSession));
    expect(state.isVoiceOnline, isTrue);
    expect(state.voiceRoomMinimized, isTrue);
    expect(state.hasMinimizedVoiceBubble, isTrue);
    expect(find.byKey(const Key('voice-room-mini-bar')), findsNothing);
    expect(find.byKey(voiceRoomFloatingBubbleKey), findsOneWidget);

    final bubbleRect = tester.getRect(find.byKey(voiceRoomFloatingBubbleKey));
    expect(bubbleRect.width, VoiceRoomFloatingBubbleLayer.bubbleSize);
    expect(bubbleRect.height, VoiceRoomFloatingBubbleLayer.bubbleSize);

    // 验证圆形图标处于持续旋转状态。
    final spinner = tester.widget<RotationTransition>(
      find.byKey(voiceRoomFloatingSpinnerKey),
    );
    final turnBefore = spinner.turns.value;
    await tester.pump(const Duration(milliseconds: 1200));
    final turnAfter = spinner.turns.value;
    expect((turnAfter - turnBefore).abs(), greaterThan(0.05));

    // 从订单详情返回主壳并切换底部 tab，旋转圆形浮球仍全程保持可见。
    Navigator.of(tester.element(find.text('订单详情'))).pop();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    await tester.tap(find.byKey(const Key('tab-home')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    expect(find.byKey(voiceRoomFloatingBubbleKey), findsOneWidget);

    // 点击圆形图标重新打开原语音房，且保持原会话不断线。
    await tester.tap(find.byKey(voiceRoomFloatingBubbleKey));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(find.byType(VoiceRoomScreen), findsOneWidget);
    expect(find.byKey(voiceRoomFloatingBubbleKey), findsNothing);
    expect(state.voiceRoomMinimized, isFalse);
    expect(state.activeVoiceRoom, same(initialSession));
    expect(state.isVoiceOnline, isTrue);
  });

  testWidgets('点击退出房间弹出弹框，支持取消、最小化房间与退出房间', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final state = ClubState();
    addTearDown(state.dispose);

    await _enterDemoOrderVoiceRoom(tester, state);
    final initialSession = state.activeVoiceRoom!;

    // 1. 点击退出房间弹出确认弹框，验证两个选项都存在，点击关闭取消留在房内。
    await tester.tap(find.byKey(const Key('voice-end-button')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byKey(voiceExitDialogKey), findsOneWidget);
    expect(find.byKey(voiceExitDialogMinimizeKey), findsOneWidget);
    expect(find.byKey(voiceExitDialogLeaveKey), findsOneWidget);
    expect(find.text('最小化房间'), findsOneWidget);

    await tester.tap(find.byKey(voiceExitDialogCancelKey));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byKey(voiceExitDialogKey), findsNothing);
    expect(find.byType(VoiceRoomScreen), findsOneWidget);
    expect(state.activeVoiceRoom, same(initialSession));

    // 2. 再次点击退出房间 -> 选择「最小化房间」，保持语音并显示悬浮球。
    await tester.tap(find.byKey(const Key('voice-end-button')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.byKey(voiceExitDialogMinimizeKey));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 900));
    await tester.pump();

    expect(find.byType(VoiceRoomScreen), findsNothing);
    expect(state.activeVoiceRoom, same(initialSession));
    expect(state.isVoiceOnline, isTrue);
    expect(state.voiceRoomMinimized, isTrue);
    expect(find.byKey(voiceRoomFloatingBubbleKey), findsOneWidget);

    // 3. 点浮球重新打开 -> 点击退出房间 -> 选择「退出房间」，彻底断开语音并清除浮球。
    await tester.tap(find.byKey(voiceRoomFloatingBubbleKey));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byType(VoiceRoomScreen), findsOneWidget);

    await tester.tap(find.byKey(const Key('voice-end-button')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.byKey(voiceExitDialogLeaveKey));
    await tester.pumpAndSettle();

    expect(state.activeVoiceRoom, isNull);
    expect(state.voiceRoomMinimized, isFalse);
    expect(find.byKey(voiceRoomFloatingBubbleKey), findsNothing);
    expect(find.text('订单详情'), findsOneWidget);
  });

  testWidgets('圆形悬浮球支持手指拖动并自动吸附到靠近的左边缘或右边缘，且记住停靠侧', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final state = ClubState();
    addTearDown(state.dispose);

    await _enterDemoOrderVoiceRoom(tester, state);
    await tester.tap(find.byKey(const Key('minimize-voice-room')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));

    const expectedLeftX = VoiceRoomFloatingBubbleLayer.edgeMargin;
    const expectedRightX =
        390.0 -
        VoiceRoomFloatingBubbleLayer.edgeMargin -
        VoiceRoomFloatingBubbleLayer.bubbleSize;

    // 默认吸附在右边缘。
    final initialRect = tester.getRect(find.byKey(voiceRoomFloatingBubbleKey));
    expect(initialRect.left, closeTo(expectedRightX, 0.5));

    // 向左轻微拖动但仍靠近右半区 -> 松手吸附回右边缘，同时保留新的纵向高度。
    await tester.drag(
      find.byKey(voiceRoomFloatingBubbleKey),
      const Offset(-70, -90),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    final stayedRightRect = tester.getRect(
      find.byKey(voiceRoomFloatingBubbleKey),
    );
    expect(stayedRightRect.left, closeTo(expectedRightX, 0.5));
    expect(stayedRightRect.top, lessThan(initialRect.top - 40));

    // 拖过中线到左半区 -> 松手自动吸附到左边缘。
    await tester.drag(
      find.byKey(voiceRoomFloatingBubbleKey),
      const Offset(-260, -40),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    final dockedLeftRect = tester.getRect(
      find.byKey(voiceRoomFloatingBubbleKey),
    );
    expect(dockedLeftRect.left, closeTo(expectedLeftX, 0.5));

    // 点击浮球打开再最小化 -> 仍保持在左侧停靠位置。
    await tester.tap(find.byKey(voiceRoomFloatingBubbleKey));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    expect(find.byType(VoiceRoomScreen), findsOneWidget);

    await tester.tap(find.byKey(const Key('minimize-voice-room')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    final reopenedLeftRect = tester.getRect(
      find.byKey(voiceRoomFloatingBubbleKey),
    );
    expect(reopenedLeftRect.left, closeTo(expectedLeftX, 0.5));

    // 从左侧拖过中线到右半区 -> 松手自动吸附回右边缘。
    await tester.drag(
      find.byKey(voiceRoomFloatingBubbleKey),
      const Offset(260, 80),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    final dockedRightAgain = tester.getRect(
      find.byKey(voiceRoomFloatingBubbleKey),
    );
    expect(dockedRightAgain.left, closeTo(expectedRightX, 0.5));
  });

  testWidgets('宽屏视口下悬浮球严格吸附在 560px AppFrame 左右边缘内', (tester) async {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final state = ClubState();
    addTearDown(state.dispose);
    final order = MockData.orders.firstWhere(
      (item) => item.id == 'ord-in-service',
    );
    state.startPlayerOrderVoice(order);
    state.minimizeVoiceRoom();

    await tester.pumpWidget(OriginClubApp(state: state));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 250));

    // 1280 宽屏中 AppFrame 居中 560px: left=360, right=920。
    const frameLeftSnapX = 360.0 + VoiceRoomFloatingBubbleLayer.edgeMargin;
    const frameRightSnapX =
        920.0 -
        VoiceRoomFloatingBubbleLayer.edgeMargin -
        VoiceRoomFloatingBubbleLayer.bubbleSize;

    final rightRect = tester.getRect(find.byKey(voiceRoomFloatingBubbleKey));
    expect(rightRect.left, closeTo(frameRightSnapX, 0.5));

    await tester.drag(
      find.byKey(voiceRoomFloatingBubbleKey),
      const Offset(-360, 0),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));

    final leftRect = tester.getRect(find.byKey(voiceRoomFloatingBubbleKey));
    expect(leftRect.left, closeTo(frameLeftSnapX, 0.5));
  });

  testWidgets('最小化订单语音房保持 TRTC 连接与在线状态，退出房间才真正断连并上报离线', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final rooms = _RecordingRooms();
    final voice = _RecordingVoice()..connected = true;
    final state = ClubState(
      container: _testContainer(rooms: rooms, voice: voice),
    );
    addTearDown(state.dispose);
    _bindLiveOrderRoom(state);

    await tester.pumpWidget(OriginClubApp(state: state));
    await tester.pump();
    final nav = Navigator.of(tester.element(find.byKey(const Key('tab-home'))));
    nav.push<void>(MaterialPageRoute(builder: (_) => const VoiceRoomScreen()));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));

    // 点击右上角 X 最小化 -> TRTC 保持连接，不上报 DISCONNECTED。
    await tester.tap(find.byKey(const Key('minimize-voice-room')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));

    expect(state.voiceRoomMinimized, isTrue);
    expect(state.isVoiceOnline, isTrue);
    expect(voice.connected, isTrue);
    expect(voice.exitCount, 0);
    expect(rooms.presences, isEmpty);
    expect(find.byKey(voiceRoomFloatingBubbleKey), findsOneWidget);

    // 点浮球重新打开 -> 点击退出房间 -> 选「退出房间」-> 真正断开语音并上报 DISCONNECTED。
    await tester.tap(find.byKey(voiceRoomFloatingBubbleKey));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));

    await tester.tap(find.byKey(const Key('voice-end-button')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(find.byKey(voiceExitDialogLeaveKey));
    await tester.pumpAndSettle();

    expect(state.activeVoiceRoom, isNull);
    expect(state.isVoiceOnline, isFalse);
    expect(voice.connected, isFalse);
    expect(voice.exitCount, 1);
    expect(rooms.presences, ['DISCONNECTED']);
  });

  testWidgets('系统返回手势离开语音房页面时默认最小化而非断开语音', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final state = ClubState();
    addTearDown(state.dispose);

    await _enterDemoOrderVoiceRoom(tester, state);
    final initialSession = state.activeVoiceRoom!;

    await Navigator.of(tester.element(find.byType(VoiceRoomScreen))).maybePop();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 900));
    await tester.pump();

    expect(find.byType(VoiceRoomScreen), findsNothing);
    expect(state.activeVoiceRoom, same(initialSession));
    expect(state.isVoiceOnline, isTrue);
    expect(state.voiceRoomMinimized, isTrue);
    expect(find.byKey(voiceRoomFloatingBubbleKey), findsOneWidget);
  });
}

Future<void> _enterDemoOrderVoiceRoom(
  WidgetTester tester,
  ClubState state,
) async {
  await tester.pumpWidget(OriginClubApp(state: state));
  await tester.tap(find.byKey(const Key('tab-orders')));
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(const Key('order-filter-active')));
  await tester.pumpAndSettle();
  await tester.scrollUntilVisible(
    find.text('OY202607240008'),
    260,
    scrollable: find.byType(Scrollable).first,
  );
  await tester.tap(find.text('OY202607240008'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('进入订单语音室'));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 400));
}

void _bindLiveOrderRoom(ClubState state) {
  state.voicePhase = 'connected';
  state.voiceStatusLabel = '语音已连接';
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
    playerName: 'fD.',
    companionId: 'playmate-1',
    companionName: '牧马人',
    companionAvatarAsset: '',
    startedAt: DateTime.now(),
    companionJoined: true,
    orderNumber: 'ORD-CJZQ-20261209-000016',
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
  Future<void> reportPresence(String roomId, String presenceStatus) async {
    presences.add(presenceStatus);
  }
}

class _RecordingVoice implements VoiceEngine {
  @override
  bool connected = false;

  int exitCount = 0;

  @override
  Future<void> enter(TrtcCredential credential) async {
    connected = true;
  }

  @override
  Future<void> exit() async {
    exitCount += 1;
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
