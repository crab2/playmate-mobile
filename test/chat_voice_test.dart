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
import 'package:origin_club/features/account/account_repository.dart';
import 'package:origin_club/features/auth/auth_models.dart';
import 'package:origin_club/features/auth/auth_repository.dart';
import 'package:origin_club/features/auth/club_brand_repository.dart';
import 'package:origin_club/features/discovery/home_repository.dart';
import 'package:origin_club/features/discovery/playmate_catalog_repository.dart';
import 'package:origin_club/features/discovery/service_catalog_repository.dart';
import 'package:origin_club/features/orders/order_repository.dart';
import 'package:origin_club/features/orders/room_repository.dart';
import 'package:origin_club/features/voice/trtc_models.dart';
import 'package:origin_club/features/voice/voice_engine.dart';
import 'package:origin_club/features/wallet/wallet_repository.dart';
import 'package:origin_club/screens/main_shell.dart';
import 'package:origin_club/screens/room_text_chat_screen.dart';
import 'package:origin_club/screens/support_chat_screen.dart';

class _RecordedRequest {
  _RecordedRequest({
    required this.method,
    required this.path,
    required this.query,
    required this.body,
    required this.options,
  });

  final String method;
  final String path;
  final Map<String, dynamic>? query;
  final Object? body;
  final HttpRequestOptions options;
}

typedef _HttpHandler =
    FutureOr<HttpResponse> Function(
      String method,
      String path,
      Map<String, dynamic>? query,
      Object? body,
      HttpRequestOptions options,
    );

class _ChatVoiceTransport implements HttpTransport {
  _ChatVoiceTransport(this.handler);

  final _HttpHandler handler;
  final List<_RecordedRequest> calls = [];

  @override
  Future<HttpResponse> request({
    required String method,
    required String path,
    Map<String, dynamic>? query,
    Object? body,
    HttpRequestOptions options = const HttpRequestOptions(),
  }) async {
    calls.add(
      _RecordedRequest(
        method: method,
        path: path,
        query: query,
        body: body,
        options: options,
      ),
    );
    return handler(method, path, query, body, options);
  }
}

class _FakeSocket implements RealtimeSocket {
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

  void open() {
    status = RealtimeSocketStatus.open;
    _statuses.add(status);
  }

  void emit(String event, Object? data, {String? requestId}) {
    _messages.add(
      RealtimeEnvelope(event: event, data: data, requestId: requestId),
    );
  }

  @override
  Future<void> close({bool stopReconnect = true}) async {
    status = RealtimeSocketStatus.closed;
    _statuses.add(status);
  }

  @override
  void send({required String event, Object? data, String? requestId}) {}

  @override
  void dispose() {
    _messages.close();
    _statuses.close();
  }
}

class _ObservableFakeVoice implements ObservableVoiceEngine {
  final _events = StreamController<VoiceEngineEvent>.broadcast();
  final Set<String> _remotes = <String>{};

  @override
  bool connected = false;

  int enterCount = 0;
  int exitCount = 0;
  bool microphoneEnabled = true;
  bool speakerEnabled = true;

  @override
  Stream<VoiceEngineEvent> get events => _events.stream;

  @override
  Set<String> get remoteUserIds => Set.unmodifiable(_remotes);

  @override
  Future<void> enter(TrtcCredential credential) async {
    enterCount += 1;
    connected = true;
  }

  @override
  Future<void> exit() async {
    exitCount += 1;
    connected = false;
    _remotes.clear();
  }

  void simulateRemoteJoin(String rtcUserId) {
    _remotes.add(rtcUserId);
    _events.add(
      VoiceEngineEvent(
        kind: VoiceEngineEventKind.remoteUserEntered,
        rtcUserId: rtcUserId,
      ),
    );
  }

  void simulateRemoteLeave(String rtcUserId) {
    _remotes.remove(rtcUserId);
    _events.add(
      VoiceEngineEvent(
        kind: VoiceEngineEventKind.remoteUserLeft,
        rtcUserId: rtcUserId,
      ),
    );
  }

  @override
  Future<void> setMicrophoneEnabled(bool enabled) async {
    microphoneEnabled = enabled;
  }

  @override
  Future<void> setSpeakerEnabled(bool enabled) async {
    speakerEnabled = enabled;
  }

  @override
  void dispose() {
    _events.close();
  }
}

HttpResponse _ok(Object? data) => HttpResponse(
  status: 200,
  body: <String, dynamic>{'code': 0, 'msg': '', 'data': data},
);

HttpResponse _err(int code, String msg) => HttpResponse(
  status: 200,
  body: <String, dynamic>{'code': code, 'msg': msg, 'data': null},
);

void _mockMicrophonePermission() {
  const channel = MethodChannel('flutter.baseflow.com/permissions/methods');
  TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .setMockMethodCallHandler(channel, (call) async {
        if (call.method == 'requestPermissions') {
          final args = call.arguments as List? ?? const [];
          return <int, int>{for (final item in args) item as int: 1};
        }
        if (call.method == 'checkPermissionStatus') {
          return 1;
        }
        return null;
      });
  addTearDown(() {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
  });
}

ClubState _buildLiveState({
  required _ChatVoiceTransport transport,
  required _FakeSocket socket,
  required _ObservableFakeVoice voice,
  bool startRealtime = true,
}) {
  final api = ApiClient(transport);
  final session = SessionStore();
  final container = AppContainer(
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
    rooms: RoomRepository(api),
    realtime: socket,
    voice: voice,
  );
  final state = ClubState(container: container);
  state.currentUser = const CurrentAccount(
    id: 'player-1',
    mobile: '13800000001',
    identityCodes: ['PLAYER'],
    nickname: '星际旅人',
    avatarUrl: '',
    enabled: true,
    realname: true,
    playmate: false,
  );
  state.identityBound = true;
  state.realNameVerified = true;
  if (startRealtime) {
    state.startRealtimeForTesting();
    socket.open();
  }
  return state;
}

Future<void> _disposeTestSession(
  WidgetTester tester,
  ClubState state,
  _FakeSocket socket,
) async {
  await tester.pumpWidget(const SizedBox.shrink());
  state.dispose();
  socket.dispose();
  await tester.pump();
}

Map<String, dynamic> _roomDto({
  String id = 'room-chat-1',
  String chatRoomId = 'chat-1',
  String roomPurpose = 'PLAYMATE_PRIVATE',
  String contextLabel = 'pm-private:p-1:u-1',
  String status = 'OPEN',
  bool joined = true,
  bool peerRtcConnected = false,
  String peerRole = 'PLAYMATE',
  String peerUserId = 'playmate-1',
  int peerUserType = 2,
  String peerName = '南风',
  String peerRtcUserId = 'rtc-pm-1',
}) => {
  'id': id,
  'name': peerName,
  'chatRoomId': chatRoomId,
  'roomPurpose': roomPurpose,
  'contextLabel': contextLabel,
  'status': status,
  'joined': joined,
  'permissions': ['READ_MESSAGE', 'SEND_MESSAGE'],
  'availableActions': ['SEND_MESSAGE'],
  'members': [
    {
      'userId': 'player-1',
      'userType': 2,
      'displayName': '星际旅人',
      'memberRole': 'PLAYER',
      'membershipStatus': 'JOINED',
      'rtcConnected': false,
      'rtcUserId': 'rtc-player-1',
    },
    {
      'userId': peerUserId,
      'userType': peerUserType,
      'displayName': peerName,
      'memberRole': peerRole,
      'membershipStatus': 'JOINED',
      'rtcConnected': peerRtcConnected,
      'rtcUserId': peerRtcUserId,
    },
  ],
};

Map<String, dynamic> _trtcDto({String strRoomId = 'room-chat-1'}) => {
  'sdkAppId': 1400000001,
  'rtcUserId': 'rtc-player-1',
  'strRoomId': strRoomId,
  'userSig': 'sig-1',
  'privateMapKey': 'key-1',
  'scene': 'AUDIO_CALL',
  'role': 'ANCHOR',
};

void main() {
  testWidgets(
    '私聊进入不自动连语音，点击语音聊天连接 TRTC 并发起呼叫，取消后不退房且可继续文字聊',
    (tester) async {
      _mockMicrophonePermission();
      var peerOnline = false;
      final transport = _ChatVoiceTransport((method, path, query, body, opts) {
        if (path == '/client/room/get') {
          return _ok(_roomDto(peerRtcConnected: peerOnline));
        }
        if (path == '/client/customer-service/messages/messages/page') {
          return _ok({'list': [], 'total': 0});
        }
        if (path == '/client/room/trtc-credential/get') {
          return _ok(_trtcDto());
        }
        if (path == '/client/room/presence/report') {
          return _ok({'ok': true});
        }
        if (path == '/client/room/member/call') {
          return _ok({
            'id': 'call-101',
            'roomId': 'room-chat-1',
            'status': 'RINGING',
            'callerUserId': 'player-1',
            'callerUserType': 2,
            'calleeUserId': 'playmate-1',
            'calleeUserType': 2,
            'expiresTime': DateTime.now()
                .add(const Duration(seconds: 40))
                .toIso8601String(),
          });
        }
        if (path == '/client/voice-call/cancel') {
          return _ok({
            'id': 'call-101',
            'roomId': 'room-chat-1',
            'status': 'CANCELLED',
            'callerUserId': 'player-1',
            'callerUserType': 2,
          });
        }
        return _ok({'list': [], 'total': 0});
      });
      final socket = _FakeSocket();
      final voice = _ObservableFakeVoice();
      final state = _buildLiveState(
        transport: transport,
        socket: socket,
        voice: voice,
      );
      final companion = MockData.companions.first;

      await tester.pumpWidget(
        ClubScope(
          notifier: state,
          child: MaterialApp(
            theme: OriginTheme.dark(),
            home: RoomTextChatScreen(
              owner: state.currentUser,
              roomId: 'room-chat-1',
              companion: companion,
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // 进入私聊不得触发任何 TRTC、在线上报或呼叫请求。
      expect(
        transport.calls.any(
          (c) =>
              c.path.contains('trtc') ||
              c.path.contains('presence') ||
              c.path.contains('/call'),
        ),
        isFalse,
      );
      expect(voice.enterCount, 0);

      await tester.tap(find.byKey(const Key('chat-voice-start-button')));
      await tester.pumpAndSettle();

      expect(voice.enterCount, 1);
      expect(voice.connected, isTrue);
      expect(state.isVoiceOnline, isTrue);
      expect(
        transport.calls.where((c) => c.path == '/client/room/presence/report')
            .map((c) => (c.body as Map)['presenceStatus']),
        contains('CONNECTED'),
      );
      expect(
        transport.calls.any((c) => c.path == '/client/room/member/call'),
        isTrue,
      );
      expect(find.byKey(const Key('chat-voice-cancel-button')), findsOneWidget);

      await tester.tap(find.byKey(const Key('chat-voice-cancel-button')));
      await tester.pumpAndSettle();

      expect(
        transport.calls.any((c) => c.path == '/client/voice-call/cancel'),
        isTrue,
      );
      expect(
        transport.calls.any((c) => c.path == '/client/room/leave'),
        isFalse,
      );
      expect(voice.exitCount, 1);
      expect(voice.connected, isFalse);
      expect(state.isVoiceOnline, isFalse);
      expect(find.text('已取消语音呼叫'), findsOneWidget);
      expect(find.byType(TextField), findsOneWidget);
      await _disposeTestSession(tester, state, socket);
    },
  );

  test('陪玩忙线 1002027024 退出本地语音并提示忙线；1002027023 对方已在房则保持接通', () async {
    _mockMicrophonePermission();
    var busy = true;
    final transport = _ChatVoiceTransport((method, path, query, body, opts) {
      if (path == '/client/room/get') {
        return _ok(_roomDto(peerRtcConnected: !busy));
      }
      if (path == '/client/room/trtc-credential/get') {
        return _ok(_trtcDto());
      }
      if (path == '/client/room/presence/report') {
        return _ok({'ok': true});
      }
      if (path == '/client/room/member/call') {
        return busy ? _err(1002027024, '对方正在通话中') : _err(1002027023, '已在语音中');
      }
      return _ok({'list': []});
    });
    final socket = _FakeSocket();
    final voice = _ObservableFakeVoice();
    final state = _buildLiveState(
      transport: transport,
      socket: socket,
      voice: voice,
      startRealtime: false,
    );
    final room = mapOrderRoomSnapshot(_roomDto());

    await state.startChatVoice(room: room, companion: MockData.companions.first);
    expect(state.isVoiceOnline, isFalse);
    expect(voice.exitCount, 1);
    expect(state.chatBusyByRoom['room-chat-1'], isTrue);
    expect(state.chatVoiceNotices['room-chat-1'], '对方正在通话中');

    busy = false;
    await state.startChatVoice(room: room, companion: MockData.companions.first);
    expect(state.isVoiceOnline, isTrue);
    expect(state.chatBusyByRoom['room-chat-1'], isNull);
    expect(state.activeVoiceRoom?.companionJoined, isTrue);
    state.dispose();
    socket.dispose();
  });

  test('一对一语音在对方挂断推送和 TRTC 远端离开时自动联断', () async {
    _mockMicrophonePermission();
    var peerOnline = true;
    final transport = _ChatVoiceTransport((method, path, query, body, opts) {
      if (path == '/client/room/get') {
        return _ok(_roomDto(peerRtcConnected: peerOnline));
      }
      if (path == '/client/room/trtc-credential/get') {
        return _ok(_trtcDto());
      }
      if (path == '/client/room/presence/report') {
        return _ok({'ok': true});
      }
      return _ok({'list': []});
    });
    final socket = _FakeSocket();
    final voice = _ObservableFakeVoice();
    final state = _buildLiveState(
      transport: transport,
      socket: socket,
      voice: voice,
    );
    final room = mapOrderRoomSnapshot(_roomDto(peerRtcConnected: true));

    // 场景 1：WebSocket 收到 oneOnOneEnded。
    await state.startChatVoice(room: room, companion: MockData.companions.first);
    expect(state.isVoiceOnline, isTrue);
    peerOnline = false;
    socket.emit('voice.room.presence.changed', {
      'roomId': 'room-chat-1',
      'userId': 'playmate-1',
      'presenceStatus': 'DISCONNECTED',
      'oneOnOneEnded': true,
    });
    await Future<void>.delayed(Duration.zero);
    await Future<void>.delayed(Duration.zero);
    expect(state.isVoiceOnline, isFalse);
    expect(state.chatVoiceNotices['room-chat-1'], '对方已退出语音');

    // 场景 2：TRTC onRemoteUserLeaveRoom 且服务端房间同步已无人在线。
    peerOnline = true;
    await state.startChatVoice(
      room: mapOrderRoomSnapshot(_roomDto(peerRtcConnected: true)),
      companion: MockData.companions.first,
    );
    voice.simulateRemoteJoin('rtc-pm-1');
    await Future<void>.delayed(Duration.zero);
    var globalUpdates = 0;
    var speakerUpdates = 0;
    state.addListener(() => globalUpdates++);
    state.speakers.addListener(() => speakerUpdates++);
    voice._events.add(
      VoiceEngineEvent(
        kind: VoiceEngineEventKind.speakingChanged,
        speakingUserIds: {'rtc-pm-1'},
      ),
    );
    await Future<void>.delayed(Duration.zero);
    expect(state.isSpeakingRtcUser('rtc-pm-1'), isTrue);
    expect(speakerUpdates, 1);
    expect(globalUpdates, 0);
    peerOnline = false;
    voice.simulateRemoteLeave('rtc-pm-1');
    await Future<void>.delayed(Duration.zero);
    await Future<void>.delayed(Duration.zero);
    expect(state.isVoiceOnline, isFalse);
    expect(state.chatVoiceNotices['room-chat-1'], '对方已结束语音');
    state.dispose();
    socket.dispose();
  });

  testWidgets('客服聊天待接入禁用发起语音，接待中发起 support/call 携带协议头并支持对方挂断联动', (
    tester,
  ) async {
    _mockMicrophonePermission();
    var workStatus = 1;
    var csOnline = false;
    final transport = _ChatVoiceTransport((method, path, query, body, opts) {
      if (path == '/client/room/get') {
        return _ok(
          _roomDto(
            id: 'room-cs-1',
            chatRoomId: 'chat-cs-1',
            roomPurpose: 'CUSTOMER_SERVICE',
            contextLabel: 'cs-profile:998:player:player-1',
            peerRole: 'ADMIN',
            peerUserId: 'cs-1',
            peerUserType: 1,
            peerName: '客服小北',
            peerRtcConnected: csOnline,
          ),
        );
      }
      if (path == '/client/customer-service/messages/messages/page') {
        return _ok({'list': [], 'total': 0});
      }
      if (path == '/client/customer/reception-state') {
        return _ok({
          'receptionRequestVersion': 1,
          'receptionRequest': {
            'id': 'req-1',
            'roomId': 'room-cs-1',
            'version': 1,
            'status': workStatus == 1 ? 1 : 2,
          },
          'workSession': {
            'sessionId': 'ws-1',
            'roomId': 'room-cs-1',
            'status': workStatus,
          },
        });
      }
      if (path == '/client/reception/support/call') {
        return _ok({
          'id': 'call-cs-1',
          'roomId': 'room-cs-1',
          'status': 'RINGING',
          'callerUserId': 'player-1',
          'callerUserType': 2,
          'calleeUserId': 'cs-1',
          'calleeUserType': 1,
          'supportCall': true,
        });
      }
      if (path == '/client/room/trtc-credential/get') {
        return _ok(_trtcDto(strRoomId: 'room-cs-1'));
      }
      if (path == '/client/room/presence/report') {
        return _ok({'ok': true});
      }
      return _ok({'list': [], 'total': 0});
    });
    final socket = _FakeSocket();
    final voice = _ObservableFakeVoice();
    final state = _buildLiveState(
      transport: transport,
      socket: socket,
      voice: voice,
    );

    await tester.pumpWidget(
      ClubScope(
        notifier: state,
        child: MaterialApp(
          theme: OriginTheme.dark(),
          home: SupportChatScreen(
            owner: state.currentUser,
            roomId: 'room-cs-1',
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // 等待接入阶段禁止发起语音。
    expect(find.text('待接入'), findsOneWidget);
    expect(find.byKey(const Key('chat-voice-start-button')), findsNothing);

    // 切换为客服接待中后刷新。
    workStatus = 2;
    await tester.tap(find.byIcon(Icons.refresh));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('chat-voice-start-button')), findsOneWidget);

    await tester.tap(find.byKey(const Key('chat-voice-start-button')));
    await tester.pumpAndSettle();

    final supportCall = transport.calls.singleWhere(
      (c) => c.path == '/client/reception/support/call',
    );
    expect(supportCall.options.receptionRequestVersion, 1);
    expect((supportCall.body as Map).containsKey('agentId'), isFalse);
    expect(voice.enterCount, 1);
    expect(state.isVoiceOnline, isTrue);

    // 客服挂断事件联动退出本地 TRTC。
    socket.emit('voice.room.member.hangup', {
      'roomId': 'room-cs-1',
      'userId': 'cs-1',
      'userType': 1,
    });
    await tester.pumpAndSettle();
    expect(state.isVoiceOnline, isFalse);
    expect(find.text('对方已挂断，语音已结束'), findsOneWidget);
    await _disposeTestSession(tester, state, socket);
  });

  testWidgets('全局来电横幅支持拒绝后防止脏回弹，以及接听并进入聊天语音页', (tester) async {
    _mockMicrophonePermission();
    final pendingFromServer = <Map<String, dynamic>>[];
    final transport = _ChatVoiceTransport((method, path, query, body, opts) {
      if (path == '/client/voice-call/pending-page') {
        return _ok({'list': pendingFromServer, 'total': pendingFromServer.length});
      }
      if (path == '/client/voice-call/get') {
        final callId = query?['id']?.toString() ?? 'in-1';
        return _ok({
          'id': callId,
          'roomId': 'room-in-1',
          'chatRoomId': 'chat-in-1',
          'status': 'RINGING',
          'callerUserId': 'playmate-2',
          'callerUserType': 2,
          'callerDisplayName': '清欢',
          'calleeUserId': 'player-1',
          'calleeUserType': 2,
          'roomPurpose': 'PLAYMATE_PRIVATE',
          'expiresTime': DateTime.now()
              .add(const Duration(seconds: 40))
              .toIso8601String(),
        });
      }
      if (path == '/client/voice-call/reject') {
        return _ok({
          'id': (body as Map)['callId'],
          'roomId': 'room-in-1',
          'status': 'REJECTED',
        });
      }
      if (path == '/client/voice-call/accept') {
        return _ok({
          'id': (body as Map)['callId'],
          'roomId': 'room-in-1',
          'chatRoomId': 'chat-in-1',
          'status': 'ACCEPTED',
          'callerDisplayName': '清欢',
        });
      }
      if (path == '/client/room/get' || path == '/client/room/join') {
        return _ok(
          _roomDto(
            id: 'room-in-1',
            chatRoomId: 'chat-in-1',
            peerUserId: 'playmate-2',
            peerName: '清欢',
            peerRtcConnected: true,
          ),
        );
      }
      if (path == '/client/room/trtc-credential/get') {
        return _ok(_trtcDto(strRoomId: 'room-in-1'));
      }
      if (path == '/client/room/presence/report') {
        return _ok({'ok': true});
      }
      if (path == '/client/customer-service/messages/messages/page') {
        return _ok({'list': [], 'total': 0});
      }
      return _ok({'list': [], 'total': 0});
    });
    final socket = _FakeSocket();
    final voice = _ObservableFakeVoice();
    final state = _buildLiveState(
      transport: transport,
      socket: socket,
      voice: voice,
    );

    await tester.pumpWidget(
      ClubScope(
        notifier: state,
        child: MaterialApp(theme: OriginTheme.dark(), home: const MainShell()),
      ),
    );
    await tester.pumpAndSettle();

    final call1 = {
      'id': 'in-1',
      'roomId': 'room-in-1',
      'chatRoomId': 'chat-in-1',
      'status': 'RINGING',
      'callerUserId': 'playmate-2',
      'callerUserType': 2,
      'callerDisplayName': '清欢',
      'calleeUserId': 'player-1',
      'calleeUserType': 2,
    };
    pendingFromServer.add(call1);
    socket.emit('voice.call.created', call1);
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('global-incoming-call-banner')), findsOneWidget);
    expect(find.text('清欢'), findsOneWidget);

    await tester.tap(find.byKey(const Key('global-incoming-reject')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('global-incoming-call-banner')), findsNothing);

    // 即使轮询暂时仍返回同一条 RINGING 脏数据，TerminationGate 也能抑制回弹。
    await state.reconcilePendingVoiceCalls();
    await tester.pump();
    expect(state.incomingVoiceCalls, isEmpty);

    // 新一通来电被接听后，进入私聊房间并保持聊天语音在线。
    socket.emit('voice.call.created', {
      'id': 'in-2',
      'roomId': 'room-in-1',
      'chatRoomId': 'chat-in-1',
      'status': 'RINGING',
      'callerUserId': 'playmate-2',
      'callerUserType': 2,
      'callerDisplayName': '清欢',
      'calleeUserId': 'player-1',
      'calleeUserType': 2,
    });
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('global-incoming-accept')));
    await tester.pumpAndSettle();

    expect(voice.enterCount, 1);
    expect(state.isVoiceOnline, isTrue);
    expect(find.byKey(const Key('chat-voice-hangup-button')), findsOneWidget);
    expect(find.byKey(const Key('chat-voice-mute-button')), findsOneWidget);
    await _disposeTestSession(tester, state, socket);
  });

  testWidgets('本地演示模式支持开启聊天语音、返回首页最小化浮窗与点开挂断', (tester) async {
    final state = ClubState();
    addTearDown(state.dispose);
    final companion = MockData.companions.first;

    await tester.pumpWidget(
      ClubScope(
        notifier: state,
        child: MaterialApp(
          theme: OriginTheme.dark(),
          home: MainShell(
            key: const Key('main-shell'),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    Navigator.of(tester.element(find.byType(MainShell))).push(
      MaterialPageRoute<void>(
        builder: (_) => RoomTextChatScreen(
          owner: state.currentUser,
          companion: companion,
        ),
      ),
    );
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('chat-voice-start-button')));
    await tester.pumpAndSettle();
    expect(state.isVoiceOnline, isTrue);
    expect(find.byKey(const Key('chat-voice-hangup-button')), findsOneWidget);

    // 返回上一页自动收起成底部迷你条。
    Navigator.of(tester.element(find.byType(RoomTextChatScreen))).pop();
    await tester.pumpAndSettle();
    expect(state.hasMinimizedVoiceRoom, isTrue);
    expect(find.byKey(const Key('voice-room-mini-bar')), findsOneWidget);

    // 点击迷你条重新回到聊天页并挂断。
    await tester.tap(find.byKey(const Key('voice-room-mini-bar')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('chat-voice-hangup-button')), findsOneWidget);

    await tester.tap(find.byKey(const Key('chat-voice-hangup-button')));
    await tester.pumpAndSettle();
    expect(state.isVoiceOnline, isFalse);
  });
}
