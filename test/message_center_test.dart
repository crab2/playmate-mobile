import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:origin_club/core/api/api_error.dart';
import 'package:origin_club/core/app_state.dart';
import 'package:origin_club/screens/main_shell.dart';
import 'package:origin_club/screens/messages_screen.dart';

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
      const MessagesScreen(),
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
          of: find.byType(ListView),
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
    expect(transport.calls.last.query, {'pageNo': 2, 'pageSize': 20});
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
}
