import 'package:flutter_test/flutter_test.dart';
import 'package:origin_club/features/chat/conversation_presentation.dart';
import 'package:origin_club/features/orders/room_models.dart';
import 'package:origin_club/features/orders/room_repository.dart';

void main() {
  group('会话分类与展示辅助', () {
    test('区分私聊、客服、订单群聊、试音群聊、历史只读房与已退役售后房', () {
      final privateCompanion = mapOrderRoomSnapshot({
        'id': '100',
        'name': '阿杰 · 一对一语音沟通',
        'chatRoomId': '200',
        'roomCategory': 'ONE_ON_ONE',
        'roomPurpose': 'PLAYMATE_PRIVATE',
        'contextLabel': 'pm-private:p1',
        'members': [
          {'userId': 'me', 'userType': 2, 'displayName': '星际旅人', 'memberRole': 'PLAYER'},
          {'userId': 'p1', 'userType': 2, 'displayName': '阿杰', 'memberRole': 'PLAYMATE'},
        ],
      });
      final support = mapOrderRoomSnapshot({
        'id': '101',
        'name': '客服咨询',
        'chatRoomId': '201',
        'roomCategory': 'ONE_ON_ONE',
        'roomPurpose': 'CUSTOMER_SERVICE',
        'contextLabel': 'cs-profile:cs-1',
        'members': [
          {'userId': 'me', 'userType': 2, 'displayName': '星际旅人', 'memberRole': 'PLAYER'},
          {'userId': 'cs-1', 'userType': 1, 'displayName': '小林', 'memberRole': 'CS'},
        ],
      });
      final orderGroup = mapOrderRoomSnapshot({
        'id': '102',
        'name': '星际旅人 + 小鹿 + 北辰',
        'chatRoomId': '202',
        'orderId': '900',
        'orderNo': 'ORD-20261210-0018',
        'roomCategory': 'ORDER_FULFILLMENT',
        'roomPurpose': 'ORDER_FULFILLMENT',
        'memberCount': 3,
      });
      final auditionGroup = mapOrderRoomSnapshot({
        'id': '103',
        'name': 'Apex 试音房',
        'chatRoomId': '203',
        'roomCategory': 'FIND_PLAYMATE',
        'roomPurpose': 'AUDITION',
        'memberCount': 4,
      });
      final historyRoom = mapOrderRoomSnapshot({
        'id': '104',
        'name': '星际旅人 + 青禾 - 历史会话',
        'chatRoomId': '204',
        'roomAccessMode': 2,
        'historyMaxMessageSeq': '9007199254740993001',
        'orderId': '999',
        'unreadCount': 5,
        'availableActions': ['SEND_MESSAGE'],
      });
      final retiredAfterSale = mapOrderRoomSnapshot({
        'id': '105',
        'name': '旧售后房',
        'chatRoomId': '205',
        'roomPurpose': 'AFTER_SALE',
      });

      expect(privateCompanion.isPrivateConversation, isTrue);
      expect(privateCompanion.isSupportRoom, isFalse);
      expect(privateCompanion.isGroupConversation, isFalse);
      expect(conversationDisplayTitle(privateCompanion, 'me'), '阿杰');
      expect(conversationTypeLabel(privateCompanion), '私聊');

      expect(support.isPrivateConversation, isTrue);
      expect(support.isSupportRoom, isTrue);
      expect(conversationDisplayTitle(support, 'me'), '客服（小林）');
      expect(conversationTypeLabel(support), '客服');

      expect(orderGroup.isGroupConversation, isTrue);
      expect(orderGroup.isOrderFulfillmentRoom, isTrue);
      expect(conversationDisplayTitle(orderGroup, 'me'), '星际旅人 + 小鹿 + 北辰');
      expect(conversationTypeLabel(orderGroup), '订单群');
      expect(conversationOrderShortLabel(orderGroup.orderNo), '12/10 #0018');

      expect(auditionGroup.isGroupConversation, isTrue);
      expect(auditionGroup.isAuditionRoom, isTrue);
      expect(conversationTypeLabel(auditionGroup), '语音找人');

      expect(historyRoom.isHistoryOnly, isTrue);
      expect(historyRoom.isGroupConversation, isTrue);
      expect(historyRoom.canSendMessages, isFalse);
      expect(historyRoom.orderId, isEmpty);
      expect(historyRoom.unreadCount, 0);
      expect(historyRoom.availableActions, ['VIEW_HISTORY']);
      expect(conversationDisplayTitle(historyRoom, 'me'), '星际旅人 + 青禾 - 历史会话');
      expect(conversationTypeLabel(historyRoom), '历史记录');

      expect(retiredAfterSale.isRetiredAfterSale, isTrue);
      expect(retiredAfterSale.isPrivateConversation, isFalse);
      expect(retiredAfterSale.isGroupConversation, isFalse);
    });

    test('BigInt 历史截止与可见区间过滤不越界', () {
      final historyRoom = mapOrderRoomSnapshot({
        'id': '104',
        'name': '历史会话',
        'chatRoomId': '204',
        'roomAccessMode': 2,
        'historyMaxMessageSeq': '9007199254740993005',
        'messageVisibilityVersion': 1,
        'messageVisibleRanges': [
          {'afterSeq': '9007199254740993000', 'throughSeq': '9007199254740993003'},
          {'afterSeq': '9007199254740993004', 'throughSeq': null},
        ],
      });
      RoomChatMessage msg(String seq) => RoomChatMessage(
        id: seq,
        content: 'msg',
        senderName: '测试',
        mine: false,
        messageSeq: seq,
      );

      expect(historyRoom.isMessageVisible(msg('9007199254740993000')), isFalse);
      expect(historyRoom.isMessageVisible(msg('9007199254740993002')), isTrue);
      expect(historyRoom.isMessageVisible(msg('9007199254740993004')), isFalse);
      expect(historyRoom.isMessageVisible(msg('9007199254740993005')), isTrue);
      expect(historyRoom.isMessageVisible(msg('9007199254740993006')), isFalse);
    });

    test('会话摘要清洗结构化卡片并按最后通信时间稳定排序', () {
      expect(
        conversationMessagePreview('{"type":"EVALUATION_INVITE","sessionId":"1"}'),
        '[服务评价]',
      );
      expect(
        conversationMessagePreview('{"type":"GIFT","giftName":"玫瑰花"}'),
        '[礼物] 玫瑰花',
      );
      expect(
        conversationMessagePreview('{"stickerId":"12","url":"https://a/b.png"}'),
        '[表情]',
      );
      expect(
        conversationMessagePreview('{"fileId":"1","fileName":"战绩.pdf","mimeType":"application/pdf"}'),
        '[文件] 战绩.pdf',
      );
      expect(conversationMessagePreview('你好\n世界'), '你好 世界');

      final now = DateTime(2026, 12, 10, 15, 40);
      expect(formatConversationListTime('2026-12-10 09:05:00', now: now), '09:05');
      expect(formatConversationListTime('2026-12-09 22:00:00', now: now), '昨天');
      expect(formatConversationListTime('2026-12-07 12:00:00', now: now), '星期一');
      expect(formatConversationListTime('2026-10-01 12:00:00', now: now), '10 月 1 日');
      expect(formatConversationListTime('2025-11-20 12:00:00', now: now), '2025 年 11 月 20 日');

      final sorted = sortRoomsByLastCommunication([
        const OrderRoomSnapshot(
          id: '10',
          name: '早',
          lastCommunicationTime: '2026-12-09 10:00:00',
        ),
        const OrderRoomSnapshot(
          id: '12',
          name: '晚-大ID',
          lastCommunicationTime: '2026-12-10 15:00:00',
        ),
        const OrderRoomSnapshot(
          id: '11',
          name: '晚-小ID',
          lastCommunicationTime: '2026-12-10 15:00:00',
        ),
      ]);
      expect(sorted.map((r) => r.id), ['12', '11', '10']);
    });
  });
}
