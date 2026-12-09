import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:origin_club/core/app_state.dart';
import 'package:origin_club/main.dart';
import 'package:origin_club/screens/orders_screen.dart';

import 'support/checkout_fixture.dart';

void main() {
  Future<void> pumpApp(
    WidgetTester tester, {
    Size size = const Size(390, 844),
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const OriginClubApp());
    await tester.pumpAndSettle();
  }

  testWidgets('首页展示直播风格头部、右上角余额入口与 Twitch 卡片流', (tester) async {
    await pumpApp(tester);

    expect(find.text('起源电竞'), findsOneWidget);
    expect(find.text('6 在线'), findsOneWidget);
    expect(find.text('今晚开黑'), findsNothing);
    expect(find.text('钻石余额'), findsOneWidget);
    expect(find.text('3480'), findsOneWidget);
    expect(find.text('充值'), findsNothing);
    expect(find.text('客服'), findsNothing);
    expect(find.text('推荐服务'), findsOneWidget);
    expect(find.byKey(const Key('home-screen-tab-1')), findsOneWidget);

    // 切换至首页次屏校验心愿匹配头部精简与全部陪玩入口
    await tester.tap(find.byKey(const Key('home-screen-tab-1')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 650));
    expect(find.text('心愿匹配'), findsOneWidget);
    expect(find.text('在线队友'), findsNothing);
    expect(find.byKey(const Key('home-all-companions-action')), findsOneWidget);

    await tester.tap(find.byKey(const Key('home-screen-tab-0')));
    await tester.pumpAndSettle();

    // 余额位于顶部右上角且在小铃铛左侧
    final balanceRect = tester.getRect(
      find.byKey(const Key('home-balance-entry')),
    );
    final bellRect = tester.getRect(
      find.byIcon(Icons.notifications_none_rounded),
    );
    expect(balanceRect.right, lessThanOrEqualTo(bellRect.left));
    expect((balanceRect.center.dy - bellRect.center.dy).abs(), lessThan(6));

    // 点击余额跳转至余额详情页，并可进入充值页
    await tester.tap(find.byKey(const Key('home-balance-entry')));
    await tester.pumpAndSettle();
    expect(find.text('钻石详情'), findsOneWidget);
    expect(find.text('立即充值'), findsOneWidget);
    expect(find.text('钻石明细'), findsOneWidget);

    await tester.tap(find.byKey(const Key('wallet-detail-recharge')));
    await tester.pumpAndSettle();
    expect(find.text('钻石充值'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('订单页分段切换栏支持全部、待处理、进行中与已完成筛选', (tester) async {
    await pumpApp(tester);

    await tester.tap(find.byKey(const Key('tab-orders')));
    await tester.pumpAndSettle();

    expect(find.text('我的订单'), findsOneWidget);
    expect(find.text('6 笔订单'), findsOneWidget);

    await tester.tap(find.byKey(const Key('order-filter-pending')));
    await tester.pumpAndSettle();
    expect(find.text('OY202607260018'), findsOneWidget);
    expect(find.text('OY202607230027'), findsOneWidget);
    expect(find.text('OY202607200034'), findsNothing);

    await tester.tap(find.byKey(const Key('order-filter-active')));
    await tester.pumpAndSettle();
    expect(find.text('OY202607240008'), findsOneWidget);
    expect(find.text('OY202607260018'), findsNothing);

    await tester.tap(find.byKey(const Key('order-filter-completed')));
    await tester.pumpAndSettle();
    expect(find.text('OY202607200034'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('订单页滚动时顶部标题与状态 Tab 保持固定，列表项不显示预约时间且卡片间距清晰', (tester) async {
    await pumpApp(tester, size: const Size(375, 812));

    await tester.tap(find.byKey(const Key('tab-orders')));
    await tester.pumpAndSettle();

    // 列表项不应展示「预约时间」及各订单的预约时段文本
    expect(find.text('预约时间'), findsNothing);
    for (final slot in const [
      '07-30 19:30',
      '07-31 20:00',
      '07-31 19:00',
      '今天 10:00',
      '07-27 20:00',
      '07-20 19:00',
    ]) {
      expect(find.text(slot), findsNothing);
    }

    // 记录滚动前顶部标题、总数胶囊和筛选栏的位置
    final titleRectBefore = tester.getRect(find.text('我的订单'));
    final countRectBefore = tester.getRect(find.text('6 笔订单'));
    final allTabRectBefore = tester.getRect(
      find.byKey(const Key('order-filter-all')),
    );
    final pendingTabRectBefore = tester.getRect(
      find.byKey(const Key('order-filter-pending')),
    );

    // 验证列表卡片之间有明确间距
    final firstCardRect = tester.getRect(
      find.ancestor(
        of: find.text('OY202607260018'),
        matching: find.byType(Material),
      ).first,
    );
    final secondCardRect = tester.getRect(
      find.ancestor(
        of: find.text('OY202607280031'),
        matching: find.byType(Material),
      ).first,
    );
    expect(secondCardRect.top - firstCardRect.bottom, greaterThanOrEqualTo(16));

    // 向下滚动列表，验证底部订单出现且顶部标题与 Tab 完全固定
    final thirdOrderBeforeScroll = tester.getTopLeft(
      find.text('OY202607270024'),
    );
    await tester.drag(
      find.byKey(const PageStorageKey('orders-scroll')),
      const Offset(0, -320),
    );
    await tester.pumpAndSettle();

    expect(find.text('OY202607240008'), findsOneWidget);
    expect(
      tester.getTopLeft(find.text('OY202607270024')).dy,
      lessThan(thirdOrderBeforeScroll.dy),
    );
    expect(tester.getRect(find.text('我的订单')), titleRectBefore);
    expect(tester.getRect(find.text('6 笔订单')), countRectBefore);
    expect(
      tester.getRect(find.byKey(const Key('order-filter-all'))),
      allTabRectBefore,
    );
    expect(
      tester.getRect(find.byKey(const Key('order-filter-pending'))),
      pendingTabRectBefore,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('订单列表在 320px 窄屏展示长服务名、陪玩名与团队信息时无溢出且隐藏预约时间', (tester) async {
    tester.view.physicalSize = const Size(320, 740);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final transport = CheckoutTransport((request) {
      if (request.path == '/client/order/active-list') {
        return {
          'items': [
            {
              'id': 'live-1',
              'orderNo': 'OY202612030001',
              'productName': '超长服务名称测试 Apex 英雄高强度双排上分陪练',
              'skuName': '90 分钟高阶双排指导规格',
              'status': 50,
              'statusName': '待支付',
              'payFundAmount': 240,
              'fundName': '钻石',
              'scheduledStartTime': '2026-12-03 20:00:00',
              'createdAt': '2026-12-03 10:15:00',
              'playmate': {'id': 'p1', 'displayName': '超长昵称测试陪玩阿杰一号'},
              'availableActions': ['CONFIRM_MATCH_AND_PAY'],
            },
            {
              'id': 'live-2',
              'orderNo': 'OY202612030002',
              'productName': '王者荣耀组队协作陪玩',
              'skuName': '120 分钟五人组队',
              'status': 30,
              'statusName': '匹配中',
              'guideFundAmount': 320,
              'fundName': '钻石',
              'memberCount': 4,
              'scheduledStartTime': '2026-12-03 21:30:00',
              'createdAt': '2026-12-03 09:40:00',
            },
          ],
        };
      }
      if (request.path == '/client/order/page') {
        return {'list': []};
      }
      return {};
    });
    final state = checkoutState(transport);
    addTearDown(state.dispose);

    await tester.pumpWidget(
      ClubScope(
        notifier: state,
        child: const MaterialApp(home: Scaffold(body: OrdersScreen())),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('我的订单'), findsOneWidget);
    expect(find.text('2 笔订单'), findsOneWidget);
    expect(find.text('陪玩 超长昵称测试陪玩阿杰一号'), findsOneWidget);
    expect(find.text('4 人小队'), findsOneWidget);
    expect(find.text('12-03 10:15'), findsOneWidget);
    expect(find.text('预约时间'), findsNothing);
    expect(find.text('12-03 20:00'), findsNothing);
    expect(find.text('12-03 21:30'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('我的页面展示玩家身份卡片、资产概览与菜单入口', (tester) async {
    await pumpApp(tester);

    await tester.tap(find.byKey(const Key('tab-profile')));
    await tester.pumpAndSettle();

    expect(find.text('星际旅人'), findsOneWidget);
    expect(find.text('ID 2608'), findsOneWidget);
    expect(find.text('实名认证'), findsOneWidget);
    expect(find.text('编辑资料'), findsOneWidget);
    expect(find.text('身份'), findsOneWidget);
    expect(find.text('会员等级'), findsOneWidget);
    expect(find.text('账户余额'), findsOneWidget);
    expect(find.text('我的会员卡'), findsOneWidget);
    expect(find.text('账户记录'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('首页、订单与我的在 320px 窄屏与 1280px 桌面端均无溢出', (tester) async {
    for (final size in const [Size(320, 740), Size(1280, 900)]) {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;

      await tester.pumpWidget(const OriginClubApp());
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      await tester.tap(find.byKey(const Key('tab-orders')));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      await tester.tap(find.byKey(const Key('tab-profile')));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    }
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
  });
}
