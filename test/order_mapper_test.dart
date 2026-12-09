import 'package:flutter_test/flutter_test.dart';
import 'package:origin_club/core/models.dart';
import 'package:origin_club/features/orders/booking_slot.dart';
import 'package:origin_club/features/orders/order_mappers.dart';

void main() {
  test('雪花订单 ID 保持字符串', () {
    final order = mapClientOrderDetail({
      'id': '1938475629384756293',
      'orderNo': 'OY202608180001',
      'status': 50,
      'statusName': '待付款',
      'payFundAmount': '188.00',
      'productName': '王者荣耀组队',
      'skuName': '60 分钟',
      'createdAt': '2026-08-18 12:00:00',
      'availableActions': ['CONFIRM_MATCH_AND_PAY', 'CANCEL_MATCH'],
      'playmate': {'id': '10086', 'displayName': '牧马人'},
      'candidateQuote': {'quoteToken': 'qt-1', 'payFundAmount': '188'},
    });
    expect(order.id, '1938475629384756293');
    expect(order.status, '待支付');
    expect(order.amount, 188);
    expect(order.canPay, isTrue);
    expect(order.playmateName, '牧马人');
    expect(order.quoteToken, 'qt-1');
  });

  test('匹配中订单映射为进行中状态', () {
    final order = mapClientOrderDetail({
      'id': 2,
      'orderNo': 'OY2',
      'status': 30,
      'statusName': '待派单',
      'guideFundAmount': 99,
      'startMode': 'IMMEDIATE',
      'availableActions': ['CANCEL_MATCH'],
    });
    expect(order.status, '匹配中');
    expect(order.tone, OrderTone.accent);
    expect(order.canCancel, isTrue);
    expect(order.canPay, isFalse);
    expect(order.appointment, '立即开始');
  });

  test('待抢单订单（状态码 20）归一映射为匹配中', () {
    final withName = mapClientOrderDetail({
      'id': '2001',
      'orderNo': 'ORD-CJZQ-20261209-000013',
      'status': 20,
      'statusName': '待抢单',
      'guideFundAmount': 10,
      'startMode': 'IMMEDIATE',
      'availableActions': ['CANCEL_MATCH'],
    });
    expect(withName.status, '匹配中');
    expect(withName.tone, OrderTone.accent);
    expect(withName.description, '正按预约时间和规格条件推送给合适陪玩师。');
    expect(withName.canCancel, isTrue);

    final codeOnly = mapClientOrderDetail({
      'id': '2002',
      'orderNo': 'ORD-CJZQ-20261209-000014',
      'status': 20,
      'guideFundAmount': 10,
      'startMode': 'IMMEDIATE',
      'availableActions': ['CANCEL_MATCH'],
    });
    expect(codeOnly.status, '匹配中');
    expect(codeOnly.tone, OrderTone.accent);
  });

  test('指定档期显示为月-日 时:分', () {
    final order = mapClientOrderDetail({
      'id': 3,
      'orderNo': 'OY3',
      'status': 40,
      'statusName': '待接单',
      'scheduledStartTime': '2026-08-19 19:30:00',
      'startMode': 'SCHEDULED',
    });
    expect(order.status, '待接单');
    expect(order.appointment, '08-19 19:30');
  });

  test('支付后订单房 ID 与进入动作可映射', () {
    final order = mapClientOrderDetail({
      'id': '1938475629384756293',
      'orderNo': 'ORD-22',
      'status': 60,
      'statusName': '待开始',
      'payFundAmount': '1.00',
      'orderRoomId': '884422',
      'availableActions': ['ENTER_ORDER_ROOM', 'CANCEL'],
      'playmate': {'id': '10086', 'displayName': '牧马人'},
    });
    expect(order.status, '待开始');
    expect(order.orderRoomId, '884422');
    expect(order.canEnterOrderRoom, isTrue);
    expect(order.action, '进入订单房');
    expect(order.canCancel, isTrue);
  });

  test('立即开始与今天明天档期解析', () {
    final now = DateTime(2026, 8, 18, 10);
    expect(parseBookingSlot('立即开始', now: now).isImmediate, isTrue);
    expect(
      parseBookingSlot('今天 19:30', now: now).scheduledStartTime,
      '2026-08-18 19:30:00',
    );
    expect(
      parseBookingSlot('明天 14:00 - 16:00', now: now).scheduledStartTime,
      '2026-08-19 14:00:00',
    );
  });
}
