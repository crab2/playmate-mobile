import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:origin_club/core/app_state.dart';
import 'package:origin_club/core/models.dart';
import 'package:origin_club/core/theme.dart';
import 'package:origin_club/features/orders/order_mappers.dart';
import 'package:origin_club/screens/order_detail_screen.dart';
import 'package:origin_club/widgets/order_matching_effects.dart';
import 'package:origin_club/widgets/order_matching_painters.dart';

void main() {
  ClubOrder buildGrabMatchingOrder() => mapClientOrderDetail({
    'id': 'ord-grab-13',
    'orderNo': 'ORD-CJZQ-20261209-000013',
    'status': 20,
    'statusName': '待抢单',
    'productName': '英雄联盟 · 无限火力',
    'skuName': '1位陪玩 · 1位玩家 / 白金及以上 / 男 / 388W',
    'guideFundAmount': 10,
    'fundName': '原石',
    'startMode': 'IMMEDIATE',
    'availableActions': ['CANCEL_MATCH'],
    'timeline': [
      {'label': '匹配订单已提交', 'desc': '预计指导价 10，提交时未扣款'},
      {'label': '正在向符合条件的陪玩师派单', 'desc': '等待陪玩师接单确认'},
    ],
  });

  OrderMatchingAuroraPainter findAuroraPainter(WidgetTester tester) {
    final finder = find.byKey(const Key('order-matching-aurora-paint'));
    expect(finder, findsOneWidget);
    final paint = tester.widget<CustomPaint>(finder);
    expect(paint.painter, isA<OrderMatchingAuroraPainter>());
    return paint.painter! as OrderMatchingAuroraPainter;
  }

  testWidgets('点击开始匹配进入订单详情显示匹配中与流光雷达特效，不误显订单已完成', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final state = ClubState();
    addTearDown(state.dispose);
    final order = buildGrabMatchingOrder();

    await tester.pumpWidget(
      ClubScope(
        notifier: state,
        child: MaterialApp(
          theme: OriginTheme.dark(),
          home: OrderDetailScreen(order: order),
        ),
      ),
    );
    await tester.pump();

    expect(find.byKey(const Key('order-matching-hero-card')), findsOneWidget);
    expect(find.byKey(const Key('order-matching-radar-paint')), findsOneWidget);
    expect(find.byKey(const Key('order-matching-energy-track')), findsOneWidget);
    expect(find.text('匹配中'), findsOneWidget);
    expect(find.text('正在匹配中'), findsOneWidget);
    expect(find.text('正在匹配'), findsOneWidget);
    expect(find.text('订单已完成'), findsNothing);
    expect(find.text('待抢单'), findsNothing);

    final aurora = findAuroraPainter(tester);
    final t0 = aurora.currentSeconds;
    await tester.pump(const Duration(milliseconds: 900));
    expect(aurora.currentSeconds, greaterThan(t0 + 0.5));
    expect(tester.takeException(), isNull);
  });

  testWidgets('流光极光与雷达动效在退后台暂停、回前台恢复', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: OriginTheme.dark(),
        home: Scaffold(
          body: OrderMatchingHeroCard(
            statusLabel: '匹配中',
            title: '正在匹配中',
            description: '正按预约时间和规格条件推送给合适陪玩师。',
            orderNumber: 'ORD-CJZQ-20261209-000013',
            onCopyOrderNumber: () {},
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    final aurora = findAuroraPainter(tester);
    final activeSeconds = aurora.currentSeconds;
    expect(activeSeconds, greaterThan(0.8));

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    await tester.pump(const Duration(seconds: 2));
    expect(aurora.currentSeconds, closeTo(activeSeconds, 0.0001));

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 800));
    expect(aurora.currentSeconds, greaterThan(activeSeconds + 0.5));
  });

  testWidgets('开启系统减少动态效果时停止循环动画并可 pumpAndSettle', (tester) async {
    final state = ClubState();
    addTearDown(state.dispose);
    final order = buildGrabMatchingOrder();

    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(disableAnimations: true),
        child: ClubScope(
          notifier: state,
          child: MaterialApp(
            theme: OriginTheme.dark(),
            home: OrderDetailScreen(order: order),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final aurora = findAuroraPainter(tester);
    final rest = aurora.currentSeconds;
    await tester.pump(const Duration(seconds: 2));
    expect(aurora.currentSeconds, closeTo(rest, 0.0001));
    expect(find.text('正在匹配中'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('匹配中订单详情在窄屏手机与桌面宽屏均无布局溢出', (tester) async {
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    tester.view.devicePixelRatio = 1.0;

    final state = ClubState();
    addTearDown(state.dispose);
    final order = buildGrabMatchingOrder();

    for (final size in const [
      Size(320, 740),
      Size(390, 844),
      Size(1280, 900),
    ]) {
      tester.view.physicalSize = size;
      await tester.pumpWidget(
        ClubScope(
          notifier: state,
          child: MaterialApp(
            theme: OriginTheme.dark(),
            home: OrderDetailScreen(order: order),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.byType(OrderMatchingHeroCard), findsOneWidget);
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('未知订单状态不再错误兜底显示订单已完成', (tester) async {
    final state = ClubState();
    addTearDown(state.dispose);
    const unknownOrder = ClubOrder(
      id: 'ord-unknown',
      number: 'ORD-UNKNOWN-1',
      serviceName: '英雄联盟',
      skuName: '标准局',
      status: '待分流',
      description: '查看订单处理进度。',
      appointment: '立即开始',
      amount: 10,
      action: '查看详情',
      tone: OrderTone.muted,
      updatedAt: '',
      timeline: [],
    );

    await tester.pumpWidget(
      ClubScope(
        notifier: state,
        child: MaterialApp(
          theme: OriginTheme.dark(),
          home: const OrderDetailScreen(order: unknownOrder),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('订单已完成'), findsNothing);
    expect(find.byType(OrderMatchingHeroCard), findsNothing);
    expect(find.text('待分流'), findsWidgets);
  });
}
