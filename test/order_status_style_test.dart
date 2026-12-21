import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:origin_club/core/app_state.dart';
import 'package:origin_club/core/models.dart';
import 'package:origin_club/core/theme.dart';
import 'package:origin_club/features/orders/order_mappers.dart';
import 'package:origin_club/features/orders/order_status_style.dart';
import 'package:origin_club/screens/order_detail_screen.dart';
import 'package:origin_club/widgets/origin_ui.dart';

void main() {
  test('订单各阶段语义映射与色板统一', () {
    expect(mapOrderTone('审核中'), OrderTone.accent);
    expect(mapOrderTone('匹配中'), OrderTone.accent);
    expect(mapOrderTone('待接单'), OrderTone.warning);
    expect(mapOrderTone('待支付'), OrderTone.warning);
    expect(mapOrderTone('待验收'), OrderTone.warning);
    expect(mapOrderTone('待完单资料'), OrderTone.warning);
    expect(mapOrderTone('售后中'), OrderTone.warning);
    expect(mapOrderTone('已支付'), OrderTone.success);
    expect(mapOrderTone('待开始'), OrderTone.success);
    expect(mapOrderTone('服务中'), OrderTone.success);
    expect(mapOrderTone('已完成'), OrderTone.success);
    expect(mapOrderTone('履约异常'), OrderTone.danger);
    expect(mapOrderTone('已取消'), OrderTone.muted);

    expect(
      resolveOrderStatusPalette('服务中').fg,
      OriginColors.infoDeep,
    );
    expect(
      resolveOrderStatusPalette('待完单资料').bg,
      OriginColors.warningSoft,
    );
    expect(
      resolveOrderStatusPalette('已取消').fg,
      OriginColors.secondary,
    );
    expect(
      resolveOrderStatusPalette('履约异常').fg,
      OriginColors.danger,
    );
    expect(
      resolveOrderStatusPalette('已完成').fg,
      OriginColors.success,
    );
  });

  testWidgets('已取消订单详情时间线终态显示关闭图标且无绿色打勾', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final cancelledOrder = mapClientOrderDetail({
      'id': 'ord-cancelled-1',
      'orderNo': 'ORD-CJZQ-20261221-000015',
      'status': 110,
      'statusName': '已取消',
      'productName': '三角洲行动 · 街区推进协作',
      'skuName': '1位陪玩 · 1位玩家 / 娱乐及以上 / 男',
      'guideFundAmount': 20,
      'fundName': '原石',
      'startMode': 'IMMEDIATE',
      'timeline': [
        {'label': '匹配订单已提交', 'desc': '预计指导价 20，提交时未扣款'},
        {'label': '订单已取消', 'desc': '玩家取消匹配'},
      ],
    });
    final liveState = _LiveStubState(cancelledOrder);
    addTearDown(liveState.dispose);

    await tester.pumpWidget(
      ClubScope(
        notifier: liveState,
        child: MaterialApp(
          theme: OriginTheme.light(),
          home: OrderDetailScreen(order: cancelledOrder),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(OrderStatusBadge), findsOneWidget);
    await tester.scrollUntilVisible(
      find.byKey(const Key('order-progress-list')),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();

    expect(
      find.byKey(const Key('order-progress-step-0-mutedCompleted')),
      findsOneWidget,
    );
    expect(
      find.byKey(const Key('order-progress-step-1-cancelled')),
      findsOneWidget,
    );
    expect(find.byIcon(Icons.close_rounded), findsOneWidget);
  });

  testWidgets('待完单资料订单详情使用柔和琥珀徽章与薄荷青进入订单房按钮', (tester) async {
    final waitingProofOrder = mapClientOrderDetail({
      'id': 'ord-proof-1',
      'orderNo': 'ORD-CJZQ-20261217-000004',
      'status': 80,
      'statusName': '待验收',
      'reviewSummary': {'status': 'SUBMITTED'},
      'productName': '三角洲行动 · 街区推进协作',
      'skuName': '1位陪玩 · 1位玩家 / 娱乐及以上 / 男',
      'payFundAmount': 20,
      'fundName': '原石',
      'startMode': 'IMMEDIATE',
      'orderRoomId': 'room-9',
      'availableActions': ['ENTER_ORDER_ROOM'],
      'playmate': {'id': 'p-1', 'displayName': '牧马人'},
      'timeline': [
        {'label': '匹配订单已提交', 'desc': '已按确认报价支付'},
      ],
    });
    final liveState = _LiveStubState(waitingProofOrder);
    addTearDown(liveState.dispose);

    await tester.pumpWidget(
      ClubScope(
        notifier: liveState,
        child: MaterialApp(
          theme: OriginTheme.light(),
          home: OrderDetailScreen(order: waitingProofOrder),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('待完单资料'), findsOneWidget);
    expect(find.text('等待陪玩提交完单资料'), findsOneWidget);
    expect(find.byKey(const Key('enter-order-room-button')), findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(const Key('enter-order-room-button')),
        matching: find.byType(PrimaryButton),
      ),
      findsNothing,
    );
  });

  testWidgets('履约异常订单详情使用玫瑰红警示图标节点', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final exceptionOrder = mapClientOrderDetail({
      'id': 'ord-exception-1',
      'orderNo': 'ORD-CJZQ-20261221-000099',
      'status': 120,
      'statusName': '履约异常',
      'productName': '三角洲行动 · 街区推进协作',
      'skuName': '1位陪玩 · 1位玩家 / 娱乐及以上 / 男',
      'payFundAmount': 20,
      'fundName': '原石',
      'startMode': 'IMMEDIATE',
      'timeline': [
        {'label': '订单已支付', 'desc': '等待开始'},
        {'label': '履约异常', 'desc': '等待客服介入处理'},
      ],
    });
    final liveState = _LiveStubState(exceptionOrder);
    addTearDown(liveState.dispose);

    await tester.pumpWidget(
      ClubScope(
        notifier: liveState,
        child: MaterialApp(
          theme: OriginTheme.light(),
          home: OrderDetailScreen(order: exceptionOrder),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('履约异常处理中'), findsOneWidget);
    await tester.scrollUntilVisible(
      find.byKey(const Key('order-progress-list')),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();

    expect(find.byIcon(Icons.priority_high_rounded), findsOneWidget);
  });
}

class _LiveStubState extends ClubState {
  _LiveStubState(this._order);

  final ClubOrder _order;

  @override
  bool get isLive => true;

  @override
  ClubOrder? orderById(String id) => id == _order.id ? _order : null;

  @override
  Future<ClubOrder> refreshOrder(String id) async => _order;
}
