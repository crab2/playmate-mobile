import 'package:flutter_test/flutter_test.dart';
import 'package:origin_club/features/orders/room_repository.dart';

void main() {
  test('订单房详情映射成员与聊天房 ID', () {
    final room = mapOrderRoomSnapshot({
      'id': '884422',
      'name': '订单履约房',
      'chatRoomId': '8001',
      'orderId': '1938475629384756293',
      'members': [
        {
          'userId': '10086',
          'displayName': '牧马人',
          'memberRole': 'PLAYMATE',
          'membershipStatus': 'JOINED',
          'rtcConnected': true,
        },
        {
          'userId': '9',
          'displayName': '大老板',
          'memberRole': 'PLAYER',
          'membershipStatus': 'JOINED',
          'rtcConnected': false,
        },
      ],
    });
    expect(room.id, '884422');
    expect(room.chatRoomId, '8001');
    expect(room.members.map((item) => item.role), ['陪玩', '玩家']);
    expect(room.members.first.voiceOnline, isTrue);
    expect(room.members.last.voiceOnline, isFalse);
    expect(
      room.members.last.copyWith(voiceOnline: true).voiceOnline,
      isTrue,
    );
  });

  test('聊天消息映射保留房间 ID 与 clientMessageId', () {
    final message = mapRoomChatMessage({
      'id': '9001',
      'roomId': '8001',
      'clientMessageId': 'c-1',
      'messageSeq': '12',
      'senderName': '大老板',
      'content': 'nihao',
      'mine': true,
      'messageType': 1,
      'sendTime': '2026-08-19 10:01:00',
    });
    expect(message.id, '9001');
    expect(message.roomId, '8001');
    expect(message.clientMessageId, 'c-1');
    expect(message.messageSeq, '12');
    expect(message.content, 'nihao');
    expect(message.mine, isTrue);
  });

  test('TRTC 凭证映射保留 rtcUserId 与 strRoomId', () {
    final credential = mapTrtcCredential({
      'sdkAppId': 1400000000,
      'rtcUserId': 'u-cjzq-9',
      'strRoomId': 'room-884422',
      'userSig': 'sig-demo',
      'scene': 'VOICE_CHAT_ROOM',
      'role': 'ANCHOR',
    });
    expect(credential.isValid, isTrue);
    expect(credential.rtcUserId, 'u-cjzq-9');
    expect(credential.strRoomId, 'room-884422');
    expect(credential.isAudioCall, isFalse);
    expect(credential.isAudience, isFalse);
  });
}
