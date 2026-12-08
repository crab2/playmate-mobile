import 'package:flutter_test/flutter_test.dart';
import 'package:origin_club/core/api/api_client.dart';
import 'package:origin_club/core/api/api_error.dart';
import 'package:origin_club/core/api/fund_amount.dart';
import 'package:origin_club/features/discovery/catalog_mappers.dart';
import 'package:origin_club/features/discovery/playmate_catalog_repository.dart';
import 'package:origin_club/features/orders/audition_models.dart';
import 'package:origin_club/features/orders/booking_slot.dart';
import 'package:origin_club/features/orders/order_mappers.dart';
import 'package:origin_club/features/orders/order_repository.dart';
import 'package:origin_club/features/orders/order_requirements.dart';

import 'support/checkout_fixture.dart';

void main() {
  test('虚拟币只接受安全范围内整数，不对小数和大数静默舍入', () {
    expect(readFundAmount('96.00'), 96);
    expect(readFundAmount(null), isNull);
    expect(() => readFundAmount('96.50'), throwsA(isA<ApiError>()));
    expect(() => readFundAmount('9007199254740993'), throwsA(isA<ApiError>()));
  });
  final service = mapCatalogService(checkoutServiceDto());

  test('系统匹配直接创建未支付订单，绝对预约日期及幂等号保持不变', () async {
    final transport = CheckoutTransport((_) => checkoutOrderDto());
    final repository = OrderRepository(ApiClient(transport));
    final scheduled = formatBookingDate(
      DateTime.now().add(const Duration(days: 2)),
    );
    final command = CreateOrderCommand(
      service: service,
      sku: service.skus.last,
      scheduleLabel: scheduled,
      requestNo: 'logical-request-1',
    );
    await repository.create(command);
    await repository.create(command);
    expect(
      transport.calls.map((e) => e.path),
      everyElement('/client/order/create'),
    );
    expect(transport.calls.last.body, containsPair('skuId', 'sku-120'));
    expect(
      transport.calls.last.body,
      containsPair('fulfillmentMode', 'AUTO_MATCH'),
    );
    expect(
      transport.calls.last.body,
      containsPair('scheduledStartTime', '$scheduled:00'),
    );
    expect(
      transport.calls.last.body,
      containsPair('requestNo', 'logical-request-1'),
    );
    expect(transport.calls.last.body.containsKey('payFundAmount'), isFalse);
  });

  test('指定陪玩先意向报价再创建，报价携带商品需求版本', () async {
    final transport = CheckoutTransport(
      (call) => call.path.endsWith('/quote')
          ? {'intentQuoteToken': 'intent-1'}
          : checkoutOrderDto(status: 40, designated: true),
    );
    final companion = mapCandidate({
      'id': 'coach-1',
      'userId': 'coach-user',
      'displayName': '测试陪玩',
      'skuId': 'sku-60',
      'skuPrice': 96,
      'availableNow': true,
    });
    await OrderRepository(ApiClient(transport)).create(
      CreateOrderCommand(
        service: service,
        sku: service.skus.first,
        scheduleLabel: '立即开始',
        companion: companion,
        requestNo: 'designated-1',
      ),
    );
    expect(transport.calls.map((e) => e.path), [
      '/client/order/quote',
      '/client/order/create',
    ]);
    expect(
      transport.calls.first.body['requirementSchemaVersion'],
      service.requirementSchemaVersion,
    );
    expect(transport.calls.last.body['intentQuoteToken'], 'intent-1');
    expect(transport.calls.last.body['designatedPlaymateId'], 'coach-1');
  });

  test('候选接口区分 INSTANT 与 SCHEDULED，SKU 报价不使用时长推算', () async {
    final transport = CheckoutTransport(
      (_) => {
        'list': [
          {
            'id': 'coach-1',
            'userId': 'u1',
            'skuId': 'sku-60',
            'skuPrice': 137,
            'basePrice': 80,
            'availableNow': true,
          },
        ],
        'total': 1,
      },
    );
    final repo = PlaymateCatalogRepository(ApiClient(transport), 'CJZQ');
    final result = await repo.candidates(
      productId: service.id,
      skuId: 'sku-60',
      slot: parseBookingSlot('立即开始'),
    );
    expect(transport.calls.single.query['startMode'], 'INSTANT');
    expect(transport.calls.single.query['productId'], '1938475629384756293');
    expect(result.list.single.skuPrices['sku-60'], 137);
    expect(
      mapCandidate({'id': 'x', 'skuId': 'sku-60', 'basePrice': 99}).skuPrices,
      isEmpty,
    );
  });

  test('试音创建不报价也不支付，只接受立即开始与系统匹配', () async {
    final transport = CheckoutTransport(
      (_) => checkoutOrderDto(audition: true),
    );
    final repo = OrderRepository(ApiClient(transport));
    final order = await repo.create(
      CreateOrderCommand(
        service: service,
        sku: service.skus.first,
        scheduleLabel: '立即开始',
        purchaseMode: 'AUDITION',
        requestNo: 'audition-1',
      ),
    );
    expect(transport.calls.single.path, '/client/order/audition/create');
    expect(transport.calls.single.body['startMode'], 'IMMEDIATE');
    expect(
      transport.calls.single.body.containsKey('intentQuoteToken'),
      isFalse,
    );
    expect(order.isOpenAudition, isTrue);
    await expectLater(
      repo.create(
        CreateOrderCommand(
          service: service,
          sku: service.skus.first,
          scheduleLabel: formatBookingDate(
            DateTime.now().add(const Duration(days: 1)),
          ),
          purchaseMode: 'AUDITION',
        ),
      ),
      throwsA(isA<ApiError>()),
    );
    expect(transport.calls, hasLength(1));
  });

  test('下架 SKU 不生成可购买的虚拟规格', () {
    final empty = mapCatalogService({
      ...checkoutServiceDto(),
      'skus': [],
      'minimumPriceSkuId': 'removed',
    });
    expect(empty.skus, isEmpty);
    expect(empty.detailsLoaded, isTrue);
    final summary = mapCatalogService({'id': 'x', 'minimumPrice': 90});
    expect(summary.detailsLoaded, isFalse);
    expect(summary.skus.single.id, isEmpty);
  });

  test('动态字段保留 option value，布尔和多选遵循 PC 协议', () {
    final mapped = mapCatalogService(
      checkoutServiceDto(
        fields: [
          {
            'key': 'zone',
            'label': '区服',
            'type': 'SELECT',
            'options': [
              {'value': 'WX', 'label': '微信区'},
            ],
          },
          {
            'key': 'focus',
            'label': '重点',
            'type': 'MULTI_SELECT',
            'options': [
              {'value': 'TEAM', 'label': '配合'},
            ],
          },
          {'key': 'voice', 'label': '语音', 'type': 'BOOLEAN'},
          {'key': 'number', 'label': '数值', 'type': 'NUMBER'},
          {
            'key': 'name',
            'label': '昵称',
            'type': 'TEXT',
            'validationPattern': '^[A-Z]+\u0024',
          },
        ],
      ),
    );
    expect(mapped.requirementFields.first.valueAt(0), 'WX');
    expect(validateRequirement(mapped.requirementFields[0], '微信区'), isNotNull);
    expect(validateRequirement(mapped.requirementFields[0], 'WX'), isNull);
    expect(
      validateRequirement(mapped.requirementFields[1], '["TEAM"]'),
      isNull,
    );
    expect(validateRequirement(mapped.requirementFields[2], 'false'), isNull);
    expect(validateRequirement(mapped.requirementFields[2], '否'), isNotNull);
    expect(validateRequirement(mapped.requirementFields[3], '-1.5'), isNull);
    expect(
      validateRequirement(mapped.requirementFields[3], '1.2.3'),
      isNotNull,
    );
    expect(validateRequirement(mapped.requirementFields[4], '123'), isNotNull);
  });

  test('无效时间不降级为立即下单，过期时间不能创建订单', () async {
    expect(() => parseBookingSlot('随时'), throwsFormatException);
    expect(() => parseBookingSlot('2026-02-30 20:00'), throwsFormatException);
    expect(() => parseBookingSlot('2026-09-08 25:00'), throwsFormatException);
    final transport = CheckoutTransport((_) => checkoutOrderDto());
    await expectLater(
      OrderRepository(ApiClient(transport)).create(
        CreateOrderCommand(
          service: service,
          sku: service.skus.first,
          scheduleLabel: '2020-01-01 20:00',
        ),
      ),
      throwsA(isA<ApiError>()),
    );
    expect(transport.calls, isEmpty);
  });

  test('确认支付严格使用候选 token、订单版本和独立幂等号', () async {
    final transport = CheckoutTransport(
      (_) => checkoutOrderDto(status: 60, version: 3),
    );
    final repo = OrderRepository(ApiClient(transport));
    await repo.confirmAndPay(
      mapClientOrderDetail(checkoutOrderDto(status: 50, version: 2)),
      requestNo: 'payment-1',
    );
    expect(transport.calls.single.path, '/client/order/match/confirm-and-pay');
    expect(transport.calls.single.body, containsPair('expectedVersion', 2));
    expect(transport.calls.single.body, containsPair('quoteToken', 'quote-1'));
    expect(transport.calls.single.body, containsPair('requestNo', 'payment-1'));
    await expectLater(
      repo.confirmAndPay(mapClientOrderDetail(checkoutOrderDto())),
      throwsA(isA<ApiError>()),
    );
    expect(transport.calls, hasLength(1));
  });

  test('过期或缺金额试音报价禁止支付，已支付订单解析为正式履约房', () async {
    final transport = CheckoutTransport(
      (_) => checkoutOrderDto(status: 60, audition: true),
    );
    final repo = OrderRepository(ApiClient(transport));
    final order = mapClientOrderDetail(checkoutOrderDto(audition: true));
    final quote = AuditionQuote.fromJson({
      'orderId': order.id,
      'candidatePlaymateId': 'coach-1',
      'quoteToken': 'q1',
      'payAmount': 96,
      'expiresAt': '2020-01-01 00:00:00',
    });
    await expectLater(
      repo.payAudition(order, quote, requestNo: 'pay-1'),
      throwsA(isA<ApiError>()),
    );
    expect(transport.calls, isEmpty);
    final paid = mapClientOrderDetail(
      checkoutOrderDto(status: 60, audition: true),
    );
    expect(paid.isOpenAudition, isFalse);
    expect(paid.resolvedRoomId, 'fulfillment-room');
  });
}
