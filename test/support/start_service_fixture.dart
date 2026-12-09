import 'dart:async';

import 'package:origin_club/core/app_state.dart';
import 'package:origin_club/core/voice_room_models.dart';
import 'package:origin_club/features/orders/room_repository.dart';

import 'checkout_fixture.dart';

Map<String, dynamic> startServiceOrderDto({
  int status = 60,
  int version = 3,
  String confirmation = 'NOT_REQUESTED',
  String customerUserId = 'player-1',
  String currentRoundId = 'round-1',
  String gameName = '三角洲行动',
  int memberCount = 1,
  List<String> actions = const ['ENTER_ORDER_ROOM', 'REQUEST_START_SERVICE'],
  List<Map<String, dynamic>>? fulfillments,
}) => {
  ...checkoutOrderDto(status: status, version: version),
  'customerUserId': customerUserId,
  if (currentRoundId.isNotEmpty) 'currentRoundId': currentRoundId,
  'gameName': gameName,
  'memberCount': memberCount,
  'startConfirmation': {'status': confirmation},
  'availableActions': actions,
  'fulfillments': ?fulfillments,
};

class StartServiceFixture {
  StartServiceFixture() {
    transport = CheckoutTransport((request) async {
      if (request.path == '/client/order/start/request') {
        if (onRequestStart != null) return await onRequestStart!(request);
        orderDto = startServiceOrderDto(
          status: 60,
          version: (orderDto['version'] as int) + 1,
          confirmation: 'AWAITING_PLAYMATES',
          currentRoundId: (orderDto['currentRoundId'] as String?) ?? 'round-1',
          actions: const ['ENTER_ORDER_ROOM', 'CANCEL_START_SERVICE_REQUEST'],
        );
        roomDto = {
          ...roomDto,
          'version': (roomDto['version'] as int? ?? 1) + 1,
          'status': 'PREPARING',
          'orderActions': ['CANCEL_START_SERVICE_REQUEST'],
        };
        return orderDto;
      }
      if (request.path == '/client/order/start/cancel') {
        if (onCancelStart != null) return await onCancelStart!(request);
        orderDto = startServiceOrderDto(
          status: 60,
          version: (orderDto['version'] as int) + 1,
          confirmation: 'NOT_REQUESTED',
          currentRoundId: (orderDto['currentRoundId'] as String?) ?? 'round-1',
          actions: const ['ENTER_ORDER_ROOM', 'REQUEST_START_SERVICE'],
        );
        roomDto = {
          ...roomDto,
          'version': (roomDto['version'] as int? ?? 1) + 1,
          'status': 'PREPARING',
          'orderActions': ['REQUEST_START_SERVICE'],
        };
        return orderDto;
      }
      if (request.path == '/client/order/get') return orderDto;
      if (request.path == '/client/room/get') return roomDto;
      if (request.path.endsWith('/messages/page')) {
        final confirmation =
            (orderDto['startConfirmation'] as Map?)?['status'] as String?;
        return {
          'list': orderDto['status'] == 70
              ? [
                  {
                    'id': 'message-started',
                    'content': '服务已开始计时。',
                    'senderName': '系统',
                    'messageType': 7,
                    'mine': false,
                  },
                ]
              : confirmation == 'AWAITING_PLAYMATES'
              ? [
                  {
                    'id': 'message-requested',
                    'content': '我准备好了，请确认开始。',
                    'senderName': '测试玩家',
                    'mine': true,
                  },
                ]
              : [
                  {
                    'id': 'message-paid',
                    'content': '支付成功，等待玩家通知开始。',
                    'senderName': '系统',
                    'messageType': 7,
                    'mine': false,
                  },
                ],
        };
      }
      return <String, dynamic>{};
    });
    state = checkoutState(transport);
  }

  Map<String, dynamic> orderDto = startServiceOrderDto();
  Map<String, dynamic> roomDto = {
    'id': 'fulfillment-room',
    'orderId': 'order-1',
    'chatRoomId': 'chat-1',
    'version': 1,
    'name': '订单履约房',
    'status': 'PREPARING',
    'orderActions': ['REQUEST_START_SERVICE'],
    'members': [
      {'userId': 'player-1', 'displayName': '测试玩家', 'memberRole': 'PLAYER'},
      {'userId': 'coach-user', 'displayName': '测试陪玩', 'memberRole': 'PLAYMATE'},
    ],
  };
  FutureOr<Object?> Function(RecordedRequest)? onRequestStart;
  FutureOr<Object?> Function(RecordedRequest)? onCancelStart;
  late final CheckoutTransport transport;
  late final ClubState state;

  List<RecordedRequest> get startRequests => transport.calls
      .where((call) => call.path == '/client/order/start/request')
      .toList();

  List<RecordedRequest> get startCancellations => transport.calls
      .where((call) => call.path == '/client/order/start/cancel')
      .toList();

  Future<void> load({VoiceRoomKind kind = VoiceRoomKind.order}) async {
    await state.refreshOrder('order-1');
    state.activeOrderRoom = mapOrderRoomSnapshot(roomDto);
    state.activeVoiceRoom = VoiceRoomSession(
      id: 'session-1',
      kind: kind,
      playerName: '测试玩家',
      companionId: 'coach-1',
      companionName: '测试陪玩',
      companionAvatarAsset: '',
      startedAt: DateTime.now(),
      companionJoined: true,
      orderId: 'order-1',
      orderNumber: 'ORDER202609070001',
      roomId: 'fulfillment-room',
      chatRoomId: 'chat-1',
      live: true,
    );
    state.voiceMicrophoneMuted = true;
    state.voicePhase = 'idle';
  }
}
