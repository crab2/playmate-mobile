import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:origin_club/core/api/api_error.dart';
import 'package:origin_club/core/app_state.dart';
import 'package:origin_club/core/companion_workspace_models.dart';
import 'package:origin_club/screens/profile_screen.dart';
import 'package:origin_club/screens/main_shell.dart';
import 'package:origin_club/screens/support_screen.dart';

import 'support/checkout_fixture.dart';

Future<void> open(WidgetTester tester, ClubState state, Widget child) async {
  tester.view.physicalSize = const Size(375, 812);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(state.dispose);
  await tester.pumpWidget(
    ClubScope(
      notifier: state,
      child: MaterialApp(home: Scaffold(body: child)),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  const directory = {
    'total': 1,
    'list': [
      {
        'id': '5',
        'displayName': '小林',
        'status': 'ONLINE',
        'availableActions': ['CALL'],
      },
    ],
  };
  const room = {
    'id': '10',
    'chatRoomId': '20',
    'status': 'OPEN',
    'availableActions': ['SEND_MESSAGE'],
  };
  const serving = {
    'receptionRequestVersion': 1,
    'workSession': {'sessionId': '8', 'roomId': '10', 'status': 2},
  };
  const waiting = {
    'receptionRequestVersion': 1,
    'receptionRequest': {'id': '31', 'version': 4, 'roomId': '10', 'status': 1},
    'queuePosition': 2,
  };
  const active = {
    'interactionVersion': 1,
    'roomId': '10',
    'canSwitch': true,
    'voiceActive': false,
    'voiceConnected': false,
    'agent': {'agentId': '6', 'displayName': '原客服'},
    'reception': waiting,
  };
  testWidgets('在线首页目录失败后重试，只展示接口服务和租户币种', (tester) async {
    var online = false;
    final transport = CheckoutTransport((r) {
      if (!online) throw const ApiError('目录暂不可用', kind: ApiErrorKind.network);
      return switch (r.path) {
        '/client/catalog/service/page' => {
          'list': [checkoutServiceDto()],
          'total': 1,
        },
        '/client/playmate/page' => {'list': [], 'total': 0},
        '/client/featured-service/list' => {'services': []},
        '/client/banner/list' || '/client/star-playmate/list' => [],
        _ => throw StateError(r.path),
      };
    });
    final state = checkoutState(transport)
      ..currentUser = null
      ..playerCurrencyName = '星币';
    await state.loadCatalog();
    await open(tester, state, const MainShell());
    expect(find.text('目录暂不可用'), findsOneWidget);
    expect(state.services, isEmpty);
    expect(state.companions, isEmpty);
    expect(state.unreadCount, isNull);
    online = true;
    await tester.tap(find.text('重新加载'));
    await tester.pumpAndSettle();
    expect(find.text('双人组队'), findsOneWidget);
    expect(find.text('80 星币'), findsOneWidget);
  });

  testWidgets('已认证账号切换工作区后显示本人资料，可以切回玩家端', (tester) async {
    final state = checkoutState(
      CheckoutTransport((r) => throw StateError(r.path)),
    )..companionApplicationStatus = CompanionApplicationStatus.approved;
    expect(state.switchToCompanion(), isTrue);
    await open(tester, state, const MainShell());
    expect(find.text(state.playerDisplayName), findsOneWidget);
    expect(find.text('陪玩 ID PW-2608'), findsNothing);
    expect(find.text('收入账户'), findsNothing);
    expect(find.byKey(const Key('companion-tab-0')), findsNothing);
    await tester.tap(find.byKey(const Key('switch-to-player-profile')));
    await tester.pumpAndSettle();
    expect(find.text('推荐服务'), findsOneWidget);
  });

  testWidgets('客服推荐能按商品 ID 打开实时服务，接待房和消息房各用自己的编号', (tester) async {
    final transport = CheckoutTransport((r) {
      switch (r.path) {
        case '/client/cs-profile/page':
          expect(r.query['tenantCode'], 'CJZQ');
          return directory;
        case '/client/customer/reception/current':
          return null;
        case '/client/reception/support/consultation/start':
          expect(r.body['scene'], 2);
          expect(r.body['agentId'], '5');
          expect(r.body['requestNo'], isNotEmpty);
          return {'roomId': '10'};
        case '/client/room/get':
          expect(r.query['id'], '10');
          return room;
        case '/client/customer/reception-state':
          expect(r.query['roomId'], '10');
          return serving;
        case '/client/customer-service/messages/messages/page':
          expect(r.query['roomId'], '20');
          return {
            'list': [
              {
                'id': '3',
                'messageType': 2,
                'content':
                    '{"productId":"1938475629384756293","displayName":"客服推荐双排"}',
              },
            ],
          };
        case '/client/customer-service/messages/messages/send':
          expect(r.body['roomId'], '20');
          expect(r.body['content'], '想打双排');
          return {...r.body, 'id': '4', 'mine': true};
        case '/client/catalog/service/get':
          expect(r.query['id'], '1938475629384756293');
          return checkoutServiceDto();
        default:
          throw StateError(r.path);
      }
    });
    await open(tester, checkoutState(transport), const SupportScreen());
    await tester.tap(find.text('咨询'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), '想打双排');
    await tester.tap(find.text('发送'));
    await tester.pumpAndSettle();
    expect(find.text('想打双排'), findsOneWidget);
    await tester.tap(find.text('客服推荐双排'));
    await tester.pumpAndSettle();
    expect(find.text('服务详情'), findsOneWidget);
    expect(find.text('双人组队'), findsWidgets);
  });

  testWidgets('其他客服正在接待时保留原房间，继续接待不会新建请求', (tester) async {
    final transport = CheckoutTransport(
      (r) => switch (r.path) {
        '/client/cs-profile/page' => directory,
        '/client/customer/reception/current' => {
          'interactionVersion': 1,
          'roomId': '10',
          'agent': {'agentId': '6', 'displayName': '原客服'},
          'reception': serving,
          'canSwitch': false,
          'voiceActive': false,
          'voiceConnected': false,
        },
        '/client/customer/reception-state' => serving,
        '/client/room/get' => {...room, 'availableActions': []},
        '/client/customer-service/messages/messages/page' => {'list': []},
        _ => throw StateError(r.path),
      },
    );
    await open(tester, checkoutState(transport), const SupportScreen());
    await tester.tap(find.text('咨询'));
    await tester.pumpAndSettle();
    expect(find.text('客服接待'), findsOneWidget);
    await tester.tap(find.text('继续当前咨询'));
    await tester.pumpAndSettle();
    expect(find.text('当前接待仅可查看记录'), findsOneWidget);
    expect(transport.calls.where((r) => r.method == 'POST'), isEmpty);
  });

  testWidgets('游客查看客服先登录，不读取本人接待', (tester) async {
    final transport = CheckoutTransport((r) => throw StateError(r.path));
    await open(
      tester,
      checkoutState(transport)..currentUser = null,
      const SupportScreen(),
    );
    expect(find.text('请先登录'), findsOneWidget);
    expect(transport.calls, isEmpty);
  });

  testWidgets('待接改选须明确确认，丢失回执重试复用原命令，只进入返回的新房', (tester) async {
    final attempts = <Map<String, dynamic>>[];
    final transport = CheckoutTransport((r) {
      switch (r.path) {
        case '/client/cs-profile/page':
          return directory;
        case '/client/customer/reception/current':
          return active;
        case '/client/customer/reception-requests/switch':
          attempts.add(r.body);
          if (attempts.length == 1) {
            throw const ApiError('切换超时', kind: ApiErrorKind.timeout);
          }
          return {
            'sourceRoomId': '10',
            'roomId': '11',
            'request': {'roomId': '11', 'id': '32'},
          };
        case '/client/room/get':
          expect(r.query['id'], '11');
          return {...room, 'id': '11', 'chatRoomId': '21'};
        case '/client/customer-service/messages/messages/page':
          expect(r.query['roomId'], '21');
          return {'list': []};
        case '/client/customer/reception-state':
          return {'receptionRequestVersion': 1};
        default:
          throw StateError(r.path);
      }
    });
    await open(tester, checkoutState(transport), const SupportScreen());
    expect(find.text('等待接待 · 第 2 位'), findsOneWidget);
    await tester.tap(find.text('咨询'));
    await tester.pumpAndSettle();
    expect(attempts, isEmpty);
    await tester.tap(find.text('确认切换客服'));
    await tester.pumpAndSettle();
    expect(find.text('切换至小林的结果待确认'), findsOneWidget);
    await tester.tap(find.text('重试切换'));
    await tester.pumpAndSettle();
    await tester.tap(
      find.descendant(
        of: find.byType(AlertDialog),
        matching: find.text('重试切换'),
      ),
    );
    await tester.pumpAndSettle();
    expect(attempts, hasLength(2));
    expect(attempts.last, attempts.first);
    expect(attempts.first, {
      'requestId': '31',
      'expectedVersion': 4,
      'targetAgentId': '5',
      'requestNo': isNotEmpty,
    });
    expect(find.text('客服咨询'), findsOneWidget);
    expect(
      transport.calls.where(
        (r) => r.path.endsWith('/start') || r.path.endsWith('/cancel'),
      ),
      isEmpty,
    );
  });

  testWidgets('改选确认期间已接入或响铃时保留原咨询', (tester) async {
    var ringing = false;
    final transport = CheckoutTransport(
      (r) => switch (r.path) {
        '/client/cs-profile/page' => directory,
        '/client/customer/reception/current' => {
          ...active,
          if (ringing) ...{
            'callId': '41',
            'callStatus': 'RINGING',
            'callIncoming': true,
          },
        },
        _ => throw StateError(r.path),
      },
    );
    await open(tester, checkoutState(transport), const SupportScreen());
    await tester.tap(find.text('咨询'));
    await tester.pumpAndSettle();
    ringing = true;
    await tester.tap(find.text('确认切换客服'));
    await tester.pumpAndSettle();
    expect(find.text('客服正在呼叫你'), findsOneWidget);
    expect(transport.calls.where((r) => r.method == 'POST'), isEmpty);
  });

  testWidgets('按确认轮次取消等待，保留聊天历史', (tester) async {
    var cancelled = false;
    final closed = {
      ...waiting,
      'receptionRequest': {
        'id': '31',
        'version': 5,
        'roomId': '10',
        'status': 3,
      },
    };
    final transport = CheckoutTransport((r) {
      switch (r.path) {
        case '/client/cs-profile/page':
          return directory;
        case '/client/customer/reception/current':
          return cancelled ? null : active;
        case '/client/customer/reception-state':
          return cancelled ? closed : waiting;
        case '/client/room/get':
          return room;
        case '/client/customer-service/messages/messages/page':
          return {
            'list': [
              {'id': '50', 'content': '你好', 'messageType': 1},
            ],
          };
        case '/client/customer/reception-requests/cancel':
          expect(r.body, {'requestId': '31', 'expectedVersion': 4});
          cancelled = true;
          return closed;
        default:
          throw StateError(r.path);
      }
    });
    await open(tester, checkoutState(transport), const SupportScreen());
    await tester.tap(find.text('继续当前咨询'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('取消等待'));
    await tester.pumpAndSettle();
    expect(cancelled, isFalse);
    await tester.tap(find.text('确认取消'));
    await tester.pumpAndSettle();
    expect(find.text('已取消等待'), findsOneWidget);
    expect(find.text('你好'), findsOneWidget);
    expect(find.text('取消等待'), findsNothing);
  });

  testWidgets('权益加载失败可重试，使用服务端等级、折扣和流水币名快照', (tester) async {
    int attempts = 0;
    final transport = CheckoutTransport((r) {
      if (r.path == '/client/membership/summary') {
        if (++attempts == 1) {
          throw const ApiError('会员信息读取失败', kind: ApiErrorKind.network);
        }
        return {
          'summary': {'name': '黄金会员'},
          'discountBps': 9500,
          'gameBenefits': [
            {'instruction': '双排指导'},
          ],
          'dispatchPriority': 1,
        };
      }
      if (r.path == '/client/account/user/me') {
        return {'id': 'player-1', 'nickname': '测试玩家'};
      }
      if (r.path == '/client/account/wallet/summary') {
        return {'availableBalance': 0, 'fundName': '原石'};
      }
      if (r.path == '/client/membership/home-overview') {
        return {'totalCount': 0, 'deck': []};
      }
      expect(r.path, '/client/account/wallet/flow-page');
      expect(r.query['pageNo'], 1);
      return {
        'total': 1,
        'list': [
          {'title': '服务消费', 'changeAmount': '-70', 'fundName': '星币'},
        ],
      };
    });
    await open(
      tester,
      checkoutState(transport),
      ProfileScreen(onOrders: () {}, onSupport: () {}),
    );
    expect(find.text('暂无已购会员卡'), findsOneWidget);
    expect(find.textContaining('0  原石'), findsOneWidget);
    expect(transport.calls.where((r) => r.path.endsWith('flow-page')), isEmpty);
    expect(find.text('会员信息读取失败'), findsOneWidget);
    await tester.tap(find.text('重试'));
    await tester.pumpAndSettle();
    expect(find.text('黄金会员'), findsOneWidget);
    await tester.tap(find.text('权益详情'));
    await tester.pumpAndSettle();
    expect(find.text('订单 9.5 折'), findsOneWidget);
    expect(attempts, 2);
    await tester.tap(find.byTooltip('返回'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('账户记录'));
    await tester.tap(find.text('账户记录'));
    await tester.pumpAndSettle();
    expect(find.text('-70 星币'), findsOneWidget);
    expect(find.text('充值入账'), findsNothing);
  });
}
