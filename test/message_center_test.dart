import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:origin_club/core/api/api_error.dart';
import 'package:origin_club/core/api/realtime_socket.dart';
import 'package:origin_club/core/app_state.dart';
import 'package:origin_club/screens/main_shell.dart';
import 'package:origin_club/screens/messages_screen.dart';
import 'package:origin_club/screens/room_text_chat_screen.dart';

import 'support/checkout_fixture.dart';

const _systemId = '1938475629384756293';
const _moneyId = '1938475629384756294';

Finder bellWithUnreadCount(int count) => find.byWidgetPredicate(
  (widget) => widget is Semantics && widget.properties.label == '消息，$count 条未读',
);

Map<String, Object> notice(
  String id,
  String title, {
  String category = 'SYSTEM',
  bool read = false,
}) => {
  'id': id,
  'category': category,
  'title': title,
  'content': '这是一条服务端通知。',
  'read': read,
  'createdTime': '2026-12-01 10:35:20',
};

Map<String, Object?> privateRoomDto({
  String id = '1001',
  String chatRoomId = '2001',
  String peerName = '阿杰',
  int unreadCount = 2,
  String preview = '晚上 8 点准时开黑！',
  String lastTime = '2026-12-10 15:20:00',
}) => {
  'id': id,
  'chatRoomId': chatRoomId,
  'name': '$peerName · 一对一语音沟通',
  'roomType': 'ONE_ON_ONE',
  'roomPurpose': 'PLAYMATE_PRIVATE',
  'roomCategory': 'ONE_ON_ONE',
  'roomCategoryLabel': '一对一',
  'contextLabel': 'pm-private:pm-1',
  'status': 'OPEN',
  'version': 3,
  'unreadCount': unreadCount,
  'lastMessagePreview': preview,
  'lastCommunicationTime': lastTime,
  'permissions': ['VIEW', 'JOIN', 'READ_MESSAGE', 'SEND_MESSAGE', 'USE_RTC'],
  'availableActions': ['SEND_MESSAGE', 'CALL_MEMBER'],
  'members': [
    {
      'userId': 'player-1',
      'userType': 2,
      'displayName': '测试玩家',
      'memberRole': 'PLAYER',
      'membershipStatus': 'JOINED',
    },
    {
      'userId': 'pm-1',
      'userType': 2,
      'displayName': peerName,
      'memberRole': 'PLAYMATE',
      'membershipStatus': 'JOINED',
    },
  ],
};

Map<String, Object?> orderGroupRoomDto({
  String id = '1002',
  String chatRoomId = '2002',
  String name = '测试玩家 + 小鹿 + 北辰',
  String orderId = 'order-1',
  String orderNo = 'ORD-20261210-0018',
  int unreadCount = 1,
  String preview = '我们已进房，随时开打',
  String lastTime = '2026-12-10 14:40:00',
}) => {
  'id': id,
  'chatRoomId': chatRoomId,
  'name': name,
  'orderId': orderId,
  'orderNo': orderNo,
  'roomType': 'GROUP',
  'roomPurpose': 'ORDER_FULFILLMENT',
  'roomCategory': 'ORDER_FULFILLMENT',
  'roomCategoryLabel': '订单履约',
  'status': 'OPEN',
  'version': 5,
  'memberCount': 3,
  'unreadCount': unreadCount,
  'lastMessagePreview': preview,
  'lastCommunicationTime': lastTime,
  'permissions': ['VIEW', 'JOIN', 'READ_MESSAGE', 'SEND_MESSAGE', 'USE_RTC'],
  'availableActions': ['SEND_MESSAGE'],
  'members': [
    {
      'userId': 'player-1',
      'userType': 2,
      'displayName': '测试玩家',
      'memberRole': 'PLAYER',
      'membershipStatus': 'JOINED',
    },
    {
      'userId': 'pm-2',
      'userType': 2,
      'displayName': '小鹿',
      'memberRole': 'PLAYMATE',
      'membershipStatus': 'JOINED',
      'rtcConnected': true,
    },
    {
      'userId': 'pm-3',
      'userType': 2,
      'displayName': '北辰',
      'memberRole': 'PLAYMATE',
      'membershipStatus': 'JOINED',
    },
  ],
};

Map<String, Object?> auditionGroupRoomDto({
  String id = '1003',
  String chatRoomId = '2003',
  String name = 'Apex 英雄 · 试音房',
  String lastTime = '2026-12-09 20:00:00',
}) => {
  'id': id,
  'chatRoomId': chatRoomId,
  'name': name,
  'roomType': 'GROUP',
  'roomPurpose': 'AUDITION',
  'roomCategory': 'FIND_PLAYMATE',
  'roomCategoryLabel': '语音找人',
  'status': 'OPEN',
  'version': 2,
  'memberCount': 4,
  'unreadCount': 0,
  'lastMessagePreview': '回声：主打转点指挥',
  'lastCommunicationTime': lastTime,
  'permissions': ['VIEW', 'JOIN', 'READ_MESSAGE', 'SEND_MESSAGE'],
  'availableActions': ['SEND_MESSAGE'],
};

Map<String, Object?> historyOnlyRoomDto({
  String id = '1004',
  String chatRoomId = '2004',
  String name = '测试玩家 + 青禾 - 历史会话',
  String cutoff = '2',
}) => {
  'id': id,
  'chatRoomId': chatRoomId,
  'name': name,
  'roomPurpose': 'ORDER_FULFILLMENT',
  'roomCategory': 'ORDER_FULFILLMENT',
  'status': 'CLOSED',
  'version': 9,
  'roomAccessMode': 2,
  'historyMaxMessageSeq': cutoff,
  'lastMessagePreview': '复盘记录已留档',
  'lastCommunicationTime': '2026-12-01 21:00:00',
};

Future<void> open(
  WidgetTester tester,
  ClubState state,
  Widget screen, {
  Size size = const Size(390, 844),
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(state.dispose);
  await tester.pumpWidget(
    ClubScope(
      notifier: state,
      child: MaterialApp(home: screen),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('首页和我的打开同一消息中心，服务端确认已读后共享角标', (tester) async {
    final readIds = <String>{};
    var rejectMarkAll = true;
    final transport = CheckoutTransport((request) {
      switch (request.path) {
        case '/client/notice/unread-count':
          return {'total': '${2 - readIds.length}'};
        case '/client/room/unread-summary':
          return {'unreadMessages': 0, 'unreadRooms': 0, 'unreadByRoomId': {}};
        case '/client/room/page':
          return {'list': [], 'total': '0'};
        case '/client/notice/page':
          final category = request.query['category'];
          final list = [
            if (category == null || category == 'SYSTEM')
              notice(_systemId, '俱乐部公告', read: readIds.contains(_systemId)),
            if (category == null || category == 'MONEY')
              notice(
                _moneyId,
                '账户到账通知',
                category: 'MONEY',
                read: readIds.contains(_moneyId),
              ),
          ];
          return {'list': list, 'total': '${list.length}'};
        case '/client/notice/read':
          expect(request.method, 'PUT');
          expect(request.body, {'noticeId': _systemId});
          return readIds.add(_systemId);
        case '/client/notice/read-all':
          expect(request.method, 'PUT');
          expect(request.body, isEmpty);
          if (rejectMarkAll) return false;
          readIds.addAll([_systemId, _moneyId]);
          return true;
        default:
          return <String, dynamic>{};
      }
    });
    final state = checkoutState(transport);
    await state.refreshUnreadMessages();
    await open(tester, state, const MainShell());
    expect(bellWithUnreadCount(2), findsOneWidget);

    await tester.tap(find.byTooltip('消息'));
    await tester.pumpAndSettle();
    expect(find.byType(MessagesScreen), findsOneWidget);
    await tester.tap(find.byKey(const Key('messages-tab-notices')));
    await tester.pumpAndSettle();
    expect(find.text('俱乐部公告'), findsOneWidget);
    expect(find.text('2026-12-01 10:35'), findsWidgets);
    await tester.tap(find.text('俱乐部公告'));
    await tester.pumpAndSettle();
    expect(find.text('1 条未读消息'), findsOneWidget);
    expect(readIds, {_systemId});

    await tester.tap(find.byTooltip('返回'));
    await tester.pumpAndSettle();
    expect(bellWithUnreadCount(1), findsOneWidget);
    await tester.tap(find.byKey(const Key('tab-profile')));
    await tester.pumpAndSettle();
    final entry = find.text('消息中心');
    await tester.ensureVisible(entry);
    await tester.pumpAndSettle();
    expect(find.text('1 条未读消息'), findsOneWidget);
    await tester.tap(entry);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('messages-tab-notices')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('资金').first);
    await tester.pumpAndSettle();
    expect(find.text('俱乐部公告'), findsNothing);
    expect(find.text('账户到账通知'), findsOneWidget);

    await tester.tap(find.text('全部已读'));
    await tester.pumpAndSettle();
    expect(find.text('未能确认已读，请刷新后重试'), findsOneWidget);
    expect(state.unreadCount, 1);
    rejectMarkAll = false;
    await tester.tap(find.text('全部已读'));
    await tester.pumpAndSettle();
    expect(find.text('0 条未读消息'), findsOneWidget);
    expect(find.text('全部已读'), findsNothing);
    expect(readIds, {_systemId, _moneyId});

    await tester.tap(find.byTooltip('返回'));
    await tester.pumpAndSettle();
    expect(find.text('0 条未读消息'), findsOneWidget);
    await tester.tap(find.byKey(const Key('tab-home')));
    await tester.pumpAndSettle();
    expect(bellWithUnreadCount(1), findsNothing);
    expect(
      transport.calls
          .where((request) => request.path.startsWith('/client/notice/'))
          .every((request) => request.auth),
      isTrue,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('加载失败可重试，切换分类后丢弃旧请求并按页显示通知', (tester) async {
    var failFirstPage = true;
    final pendingOrders = Completer<Object>();
    final transport = CheckoutTransport((request) {
      if (request.path == '/client/notice/unread-count') return {'total': '0'};
      if (request.path == '/client/room/unread-summary') {
        return {'unreadMessages': 0, 'unreadRooms': 0, 'unreadByRoomId': {}};
      }
      expect(request.path, '/client/notice/page');
      final query = request.query;
      if (query['category'] == 'ORDER') return pendingOrders.future;
      if (query['category'] == 'MONEY') return {'list': [], 'total': '0'};
      if (failFirstPage) {
        throw const ApiError('网络请求超时', kind: ApiErrorKind.timeout);
      }
      return {
        'list': query['pageNo'] == 2
            ? [notice('21', '较早的一条通知', read: true)]
            : [for (var i = 1; i <= 20; i++) notice('$i', '公告 $i', read: true)],
        'total': '21',
      };
    });
    final state = checkoutState(transport);
    await open(
      tester,
      state,
      const MessagesScreen(initialTab: MessagesTab.notices),
      size: const Size(320, 740),
    );
    expect(find.text('网络请求超时'), findsOneWidget);
    expect(find.text('暂无消息'), findsNothing);
    failFirstPage = false;
    await tester.tap(find.text('重试'));
    await tester.pumpAndSettle();
    expect(find.text('公告 1'), findsOneWidget);

    await tester.tap(find.text('订单'));
    await tester.pump();
    await tester.tap(find.text('资金'));
    await tester.pumpAndSettle();
    expect(find.text('当前分类暂无消息'), findsOneWidget);
    pendingOrders.complete({
      'list': [notice('31', '过期查询的通知')],
      'total': '1',
    });
    await tester.pumpAndSettle();
    expect(find.text('过期查询的通知'), findsNothing);

    await tester.tap(find.text('全部'));
    await tester.pumpAndSettle();
    final scrollable = find
        .descendant(
          of: find.byKey(const Key('notice-list-view')),
          matching: find.byType(Scrollable),
        )
        .first;
    await tester.scrollUntilVisible(
      find.text('加载更多'),
      400,
      scrollable: scrollable,
    );
    await tester.tap(find.text('加载更多'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('较早的一条通知'),
      200,
      scrollable: scrollable,
    );
    expect(
      transport.calls
          .where((call) => call.path == '/client/notice/page')
          .last
          .query,
      {'pageNo': 2, 'pageSize': 20},
    );
    expect(tester.takeException(), isNull);
  });

  test('通知变化发生在未读摘要读取期间时重新读取', () async {
    final first = Completer<Object>();
    var reads = 0;
    final state = checkoutState(
      CheckoutTransport((request) {
        expect(request.path, '/client/notice/unread-count');
        return ++reads == 1 ? first.future : {'total': '1'};
      }),
    );
    addTearDown(state.dispose);
    final initial = state.refreshUnreadMessages();
    final updated = state.refreshUnreadMessages(invalidated: true);
    expect(reads, 1);
    first.complete({'total': '5'});
    await Future.wait([initial, updated]);
    expect(reads, 2);
    expect(state.unreadCount, 1);
  });

  testWidgets('消息中心默认展示私聊与群聊对话，支持筛选、搜索、实时更新与标读', (tester) async {
    var unreadPrivate = 2;
    var unreadGroup = 1;
    final readRequests = <Map<String, dynamic>>[];
    final transport = CheckoutTransport((request) {
      switch (request.path) {
        case '/client/notice/unread-count':
          return {'total': '1'};
        case '/client/room/unread-summary':
          return {
            'unreadMessages': unreadPrivate + unreadGroup,
            'unreadRooms':
                (unreadPrivate > 0 ? 1 : 0) + (unreadGroup > 0 ? 1 : 0),
            'unreadByRoomId': {
              if (unreadPrivate > 0) '1001': unreadPrivate,
              if (unreadGroup > 0) '1002': unreadGroup,
            },
          };
        case '/client/room/page':
          expect(request.query['historyAccessVersion'], 1);
          expect(request.query['joinedOnly'], true);
          final category = request.query['roomCategory'];
          final keyword = (request.query['keyword'] ?? '').toString();
          final all = [
            privateRoomDto(unreadCount: unreadPrivate),
            orderGroupRoomDto(unreadCount: unreadGroup),
            auditionGroupRoomDto(),
            historyOnlyRoomDto(),
            {'id': '9999', 'name': '旧售后房', 'roomPurpose': 'AFTER_SALE'},
          ];
          var filtered = all.where((row) {
            if (category == 'ONE_ON_ONE') {
              return row['roomCategory'] == 'ONE_ON_ONE';
            }
            if (category == 'ORDER_FULFILLMENT') {
              return row['roomCategory'] == 'ORDER_FULFILLMENT';
            }
            if (category == 'FIND_PLAYMATE') {
              return row['roomCategory'] == 'FIND_PLAYMATE';
            }
            return true;
          }).toList();
          if (keyword.isNotEmpty) {
            filtered = filtered
                .where(
                  (row) =>
                      row['name'].toString().contains(keyword) ||
                      (row['orderNo'] ?? '').toString().contains(keyword),
                )
                .toList();
          }
          return {'list': filtered, 'total': '${filtered.length}'};
        case '/client/room/get':
          expect(request.query['historyAccessVersion'], 1);
          return privateRoomDto(unreadCount: unreadPrivate);
        case '/client/customer-service/messages/messages/page':
          return {
            'total': 1,
            'list': [
              {
                'id': 'm-1',
                'roomId': '2001',
                'messageSeq': '42',
                'senderName': '阿杰',
                'content': '晚上 8 点准时开黑！',
                'mine': false,
                'messageType': 1,
                'sendTime': '2026-12-10 15:20:00',
              },
            ],
          };
        case '/client/customer-service/messages/messages/read':
          readRequests.add(request.body);
          unreadPrivate = 0;
          return {
            'roomId': '2001',
            'lastReadMessageSeq': '42',
            'unreadCount': 0,
          };
        default:
          return <String, dynamic>{};
      }
    });
    final state = checkoutState(transport);
    await state.refreshAllUnreadCounts();
    await open(tester, state, const MainShell());

    // 首页铃铛合并系统通知（1）+ 对话未读（3）= 4 条未读。
    expect(bellWithUnreadCount(4), findsOneWidget);

    await tester.tap(find.byTooltip('消息'));
    await tester.pumpAndSettle();

    // 默认在「对话消息」展示私聊、订单群聊、试音群聊与历史会话，排除旧售后房。
    expect(find.text('阿杰'), findsOneWidget);
    expect(find.text('测试玩家 + 小鹿 + 北辰'), findsOneWidget);
    expect(find.text('Apex 英雄 · 试音房'), findsOneWidget);
    expect(find.text('旧售后房'), findsNothing);

    // 切换到「私聊」：仅请求 ONE_ON_ONE。
    await tester.tap(find.byKey(const Key('conversation-filter-privateChat')));
    await tester.pumpAndSettle();
    expect(find.text('阿杰'), findsOneWidget);
    expect(find.text('测试玩家 + 小鹿 + 北辰'), findsNothing);

    // 切换到「群聊」：合并 ORDER_FULFILLMENT 与 FIND_PLAYMATE。
    await tester.tap(find.byKey(const Key('conversation-filter-groupChat')));
    await tester.pumpAndSettle();
    expect(find.text('阿杰'), findsNothing);
    expect(find.text('测试玩家 + 小鹿 + 北辰'), findsOneWidget);
    expect(find.text('Apex 英雄 · 试音房'), findsOneWidget);

    // 切回「全部」并按订单号搜索历史群组。
    await tester.tap(find.byKey(const Key('conversation-filter-all')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('conversation-search-input')),
      '0018',
    );
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();
    expect(find.text('测试玩家 + 小鹿 + 北辰'), findsOneWidget);
    expect(find.text('阿杰'), findsNothing);

    // 清空搜索后收到实时新消息，列表摘要与未读角标实时更新。
    await tester.tap(find.byKey(const Key('conversation-search-clear')));
    await tester.pumpAndSettle();
    await state.debugHandleRoomEvent(
      const RealtimeEnvelope(
        event: 'chat.room.updated',
        data: {
          'id': '2001',
          'voiceRoomId': '1001',
          'unreadCount': 5,
          'lastMessageContent': '我上线啦，直接拉我！',
          'lastMessageTime': '2026-12-10 15:35:00',
        },
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('我上线啦，直接拉我！'), findsOneWidget);
    expect(state.chatUnreadCount, 6);

    // 后台即便页面已布局也不能清未读，恢复前台后按实际可见消息提交。
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    await tester.tap(find.byKey(const Key('conversation-tile-1001')));
    await tester.pumpAndSettle();
    expect(find.byType(RoomTextChatScreen), findsOneWidget);
    expect(find.text('晚上 8 点准时开黑！'), findsOneWidget);
    expect(readRequests, isEmpty);
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(readRequests, hasLength(1));
    expect(readRequests.single, {'roomId': '2001', 'lastReadMessageSeq': '42'});
    expect(state.chatUnreadCount, 1);

    // 返回消息中心后该私聊未读已清零。
    await tester.tap(find.byTooltip('返回'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('conversation-unread-1001')), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('群聊支持查看群成员、加载更早历史消息与关键词搜索历史记录', (tester) async {
    final transport = CheckoutTransport((request) {
      switch (request.path) {
        case '/client/notice/unread-count':
          return {'total': '0'};
        case '/client/room/unread-summary':
          return {'unreadMessages': 0, 'unreadRooms': 0, 'unreadByRoomId': {}};
        case '/client/room/page':
          return {
            'list': [orderGroupRoomDto(unreadCount: 0)],
            'total': '1',
          };
        case '/client/room/get':
          return orderGroupRoomDto(unreadCount: 0);
        case '/client/customer-service/messages/messages/page':
          final before = request.query['beforeMessageSeq'];
          if (before == '11') {
            return {
              'total': 10,
              'list': [
                {
                  'id': 'm-old-1',
                  'roomId': '2002',
                  'messageSeq': '5',
                  'senderName': '北辰',
                  'content': '更早的战术安排记录',
                  'mine': false,
                  'messageType': 1,
                  'sendTime': '2026-12-10 13:00:00',
                },
              ],
            };
          }
          return {
            'total': 40,
            'list': [
              for (var seq = 11; seq <= 40; seq++)
                {
                  'id': 'm-$seq',
                  'roomId': '2002',
                  'messageSeq': '$seq',
                  'senderName': seq == 11 ? '系统' : '小鹿',
                  'content': seq == 11 ? '订单群聊已建立' : '群消息 $seq',
                  'mine': false,
                  'messageType': seq == 11 ? 7 : 1,
                  'sendTime':
                      '2026-12-10 14:${(seq % 60).toString().padLeft(2, '0')}:00',
                },
            ],
          };
        case '/client/customer-service/messages/messages/search':
          expect(request.query['roomId'], '2002');
          expect(request.query['keyword'], '战术');
          return {
            'total': 1,
            'list': [
              {
                'id': 'm-old-1',
                'roomId': '2002',
                'messageSeq': '5',
                'senderName': '北辰',
                'content': '更早的战术安排记录',
                'mine': false,
                'messageType': 1,
                'sendTime': '2026-12-10 13:00:00',
              },
            ],
          };
        case '/client/customer-service/messages/messages/read':
          return {
            'roomId': '2002',
            'lastReadMessageSeq': '40',
            'unreadCount': 0,
          };
        default:
          return <String, dynamic>{};
      }
    });

    final state = checkoutState(transport);
    await open(tester, state, const MessagesScreen());
    await tester.tap(find.byKey(const Key('conversation-tile-1002')));
    await tester.pumpAndSettle();

    // 群聊显示关联订单条、群成员入口，不展示一对一语音呼叫与送礼物入口。
    expect(find.text('关联订单 ORD-20261210-0018'), findsOneWidget);
    expect(find.byKey(const Key('chat-voice-start-button')), findsNothing);
    expect(find.byKey(const Key('room-members-button')), findsOneWidget);

    // 打开群成员弹窗。
    await tester.tap(find.byKey(const Key('room-members-button')));
    await tester.pumpAndSettle();
    expect(find.text('群成员（3）'), findsOneWidget);
    expect(find.text('小鹿'), findsWidgets);
    expect(find.text('语音在线'), findsOneWidget);
    expect(find.text('北辰'), findsOneWidget);
    await tester.tap(find.byTooltip('关闭'));
    await tester.pumpAndSettle();

    // 上翻至顶部点击「加载更早消息」，携带 beforeMessageSeq=11。
    final chatScrollable = find
        .descendant(
          of: find.byType(ListView),
          matching: find.byType(Scrollable),
        )
        .first;
    await tester.scrollUntilVisible(
      find.byKey(const Key('room-load-older-button')),
      500,
      scrollable: chatScrollable,
    );
    await tester.tap(find.byKey(const Key('room-load-older-button')));
    await tester.pumpAndSettle();
    expect(find.text('更早的战术安排记录'), findsOneWidget);

    // 打开「查找聊天记录」并搜索关键词。
    await tester.tap(find.byKey(const Key('room-history-search-button')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('room-history-search-input')),
      '战术',
    );
    await tester.testTextInput.receiveAction(TextInputAction.search);
    await tester.pumpAndSettle();
    expect(find.text('共 1 条'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('历史只读会话（roomAccessMode=2）严格截断越界消息且不订阅、不标读、不可发送', (tester) async {
    final socketEvents = <String>[];
    final socket = _SpySocket(socketEvents);
    final transport = CheckoutTransport((request) {
      switch (request.path) {
        case '/client/notice/unread-count':
          return {'total': '0'};
        case '/client/room/unread-summary':
          return {'unreadMessages': 0, 'unreadRooms': 0, 'unreadByRoomId': {}};
        case '/client/room/page':
          return {
            'list': [historyOnlyRoomDto(cutoff: '2')],
            'total': '1',
          };
        case '/client/room/get':
          return historyOnlyRoomDto(cutoff: '2');
        case '/client/customer-service/messages/messages/page':
          return {
            'total': 3,
            'list': [
              {
                'id': 'h-1',
                'roomId': '2004',
                'messageSeq': '2',
                'senderName': '青禾',
                'content': '截止内的历史消息',
                'mine': false,
                'messageType': 1,
              },
              {
                'id': 'h-2',
                'roomId': '2004',
                'messageSeq': '3',
                'senderName': '青禾',
                'content': '越界的新消息不可见',
                'mine': false,
                'messageType': 1,
              },
            ],
          };
        default:
          return <String, dynamic>{};
      }
    });

    final state = checkoutState(transport, socket: socket);
    await open(tester, state, const MessagesScreen());
    await tester.tap(find.byKey(const Key('conversation-tile-1004')));
    await tester.pumpAndSettle();

    expect(find.text('截止内的历史消息'), findsOneWidget);
    expect(find.text('越界的新消息不可见'), findsNothing);
    expect(find.text('历史聊天，仅可查看'), findsOneWidget);
    expect(find.byKey(const Key('chat-voice-start-button')), findsNothing);
    expect(find.byKey(const Key('room-members-button')), findsNothing);
    expect(socketEvents, isEmpty);
    expect(
      transport.calls.where((c) => c.path.endsWith('/messages/read')),
      isEmpty,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('离线演示模式与 320px 窄屏下对话消息和系统通知均可正常筛选与发送', (tester) async {
    final state = ClubState();
    await open(
      tester,
      state,
      const MessagesScreen(),
      size: const Size(320, 740),
    );
    expect(find.text('阿杰'), findsOneWidget);
    expect(find.text('星际旅人 + 小鹿 + 北辰'), findsOneWidget);

    await tester.tap(find.byKey(const Key('conversation-filter-groupChat')));
    await tester.pumpAndSettle();
    expect(find.text('阿杰'), findsNothing);
    expect(find.text('星际旅人 + 小鹿 + 北辰'), findsOneWidget);

    await tester.tap(
      find.byKey(const Key('conversation-tile-demo-group-order-1')),
    );
    await tester.pumpAndSettle();
    expect(find.byType(RoomTextChatScreen), findsOneWidget);
    expect(find.text('我们已进房，随时可以发车～'), findsOneWidget);
    expect(find.text('群成员'), findsNothing);
    expect(find.byKey(const Key('room-members-button')), findsOneWidget);

    await tester.enterText(find.byType(TextField).last, '马上就来');
    await tester.tap(find.text('发送'));
    await tester.pumpAndSettle();
    expect(find.text('马上就来'), findsOneWidget);

    await tester.tap(find.byTooltip('返回'));
    await tester.pumpAndSettle();
    expect(find.text('马上就来'), findsOneWidget);
    expect(
      find.byKey(const Key('conversation-unread-demo-group-order-1')),
      findsNothing,
    );
    expect(tester.takeException(), isNull);
  });
}

class _SpySocket implements RealtimeSocket {
  _SpySocket(this.events);
  final List<String> events;
  final _messages = StreamController<RealtimeEnvelope>.broadcast();
  final _statuses = StreamController<RealtimeSocketStatus>.broadcast();

  @override
  Stream<RealtimeEnvelope> get messages => _messages.stream;

  @override
  Stream<RealtimeSocketStatus> get statuses => _statuses.stream;

  @override
  RealtimeSocketStatus get status => RealtimeSocketStatus.open;

  @override
  Future<void> connect() async {}

  @override
  Future<void> close({bool stopReconnect = true}) async {}

  @override
  void send({required String event, Object? data, String? requestId}) {
    events.add(event);
  }

  @override
  void dispose() {
    _messages.close();
    _statuses.close();
  }
}
