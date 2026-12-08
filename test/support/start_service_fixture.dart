import 'dart:async';

import 'package:origin_club/core/app_state.dart';
import 'package:origin_club/core/voice_room_models.dart';
import 'package:origin_club/features/orders/room_repository.dart';

import 'checkout_fixture.dart';

Map<String, dynamic> startServiceOrderDto({
  int status = 60,
  int version = 3,
  String confirmation = 'AWAITING_PLAYER',
  String customerUserId = 'player-1',
  List<String> actions = const ['ENTER_ORDER_ROOM', 'CONFIRM_START_SERVICE'],
}) => {
  ...checkoutOrderDto(status: status, version: version),
  'customerUserId': customerUserId,
  'startConfirmation': {'status': confirmation},
  'availableActions': actions,
};

class StartServiceFixture {
  StartServiceFixture() {
    transport = CheckoutTransport((request) async {
      if (request.path == '/client/order/start/confirm') {
        if (onConfirm != null) return await onConfirm!(request);
        orderDto = startServiceOrderDto(
          status: 70,
          version: (orderDto['version'] as int) + 1,
          confirmation: 'CONFIRMED',
          actions: const ['ENTER_ORDER_ROOM'],
        );
        roomDto = {
          ...roomDto,
          'status': 'IN_SERVICE',
          'orderActions': <String>[],
        };
        return orderDto;
      }
      if (request.path == '/client/order/get') return orderDto;
      if (request.path == '/client/room/get') return roomDto;
      if (request.path.endsWith('/messages/page')) {
        return {
          'list': orderDto['status'] == 70
              ? [
                  {
                    'id': 'message-confirmed',
                    'content': '好的，开始服务吧。',
                    'senderName': '测试玩家',
                    'mine': true,
                  },
                ]
              : [],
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
    'name': '订单履约房',
    'status': 'PREPARING',
    'orderActions': ['CONFIRM_START_SERVICE'],
    'members': [
      {'userId': 'player-1', 'displayName': '测试玩家', 'memberRole': 'PLAYER'},
      {'userId': 'coach-user', 'displayName': '测试陪玩', 'memberRole': 'PLAYMATE'},
    ],
  };
  FutureOr<Object?> Function(RecordedRequest)? onConfirm;
  late final CheckoutTransport transport;
  late final ClubState state;

  List<RecordedRequest> get confirmations => transport.calls
      .where((call) => call.path == '/client/order/start/confirm')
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
