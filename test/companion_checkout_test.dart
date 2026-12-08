import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:origin_club/core/api/api_client.dart';
import 'package:origin_club/core/api/api_error.dart';
import 'package:origin_club/core/app_state.dart';
import 'package:origin_club/core/models.dart';
import 'package:origin_club/core/theme.dart';
import 'package:origin_club/features/discovery/catalog_mappers.dart';
import 'package:origin_club/features/discovery/playmate_catalog_repository.dart';
import 'package:origin_club/features/orders/booking_slot.dart';
import 'package:origin_club/features/orders/companion_booking.dart';
import 'package:origin_club/features/orders/order_repository.dart';
import 'package:origin_club/features/orders/order_mappers.dart';
import 'package:origin_club/screens/companions_screen.dart';
import 'package:origin_club/screens/companion_detail_screen.dart';
import 'package:origin_club/screens/demand_form_screen.dart';
import 'package:origin_club/screens/order_detail_screen.dart';
import 'package:origin_club/screens/payment_screen.dart';
import 'package:origin_club/screens/service_detail_screen.dart';
import 'package:origin_club/widgets/origin_ui.dart';

import 'support/checkout_fixture.dart';
import 'support/companion_fixture.dart';

Future<void> pumpFlow(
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
      child: MaterialApp(
        theme: OriginTheme.dark(),
        home: Scaffold(body: screen),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> reveal(WidgetTester tester, Finder target) async {
  await tester.scrollUntilVisible(
    target,
    220,
    scrollable: find.byType(Scrollable).first,
  );
  await Scrollable.ensureVisible(tester.element(target), alignment: .5);
  await tester.pumpAndSettle();
}

void main() {
  test('公开资料保持产品与档案 ID、整数规格报价、双周档期和真实离线状态', () {
    final profile = mapPlaymate({
      ...companionDto(online: false, busy: true),
      'serviceIds': [1938475629384756293],
      'skuPrices': {'sku-60': '96.00', 'disabled': null, 'negative': -1},
    }, detailsLoaded: true);
    expect(profile.id, 'coach-1');
    expect(profile.serviceIds, ['1938475629384756293']);
    expect(profile.skuPrices, {'sku-60': 96});
    expect(profile.availability, CompanionAvailability.offline);
    expect(profile.nextWeekSchedule['周一'], contains('上午'));
    expect(mapPlaymate(companionDto(serviceIds: [])).serviceIds, isEmpty);
    expect(
      () => mapPlaymate({
        ...companionDto(),
        'skuPrices': {'sku-60': 96.5},
      }),
      throwsA(isA<ApiError>()),
    );
  });

  test('预约只覆盖本周及下周公开档期，跨周和过期时间不回落到立即开始', () {
    final profile = mapPlaymate({
      ...companionDto(online: false),
      'schedule': {
        '周日': ['夜晚'],
      },
      'nextWeekSchedule': {
        '周一': ['上午'],
        '周日': ['下午'],
      },
    });
    final now = DateTime(2026, 9, 13, 21);
    expect(companionBookingSlots(profile, now: now), [
      '2026-09-13 21:15',
      '2026-09-14 10:00',
      '2026-09-20 15:00',
    ]);
    expect(
      isCompanionAvailableAt(
        profile,
        parseBookingSlot('2026-09-21 10:00'),
        now: now,
      ),
      isFalse,
    );
    expect(
      isCompanionAvailableAt(
        profile,
        parseBookingSlot('2026-09-14 10:00'),
        now: now,
      ),
      isTrue,
    );
    expect(
      companionBookingSlots(mapPlaymate(companionDto(busy: true)), now: now),
      isNot(contains('立即开始')),
    );
  });

  test('陪玩大厅查询把关键词、状态、排序和分页交给服务端', () async {
    final transport = CheckoutTransport(
      (call) => call.path == '/client/playmate/get'
          ? companionDto()
          : {
              'list': [companionDto()],
              'total': 81,
            },
    );
    final repo = PlaymateCatalogRepository(ApiClient(transport), 'CJZQ');
    final result = await repo.page(
      keyword: '测试',
      availability: 'OFFLINE',
      gameCode: 'GAME',
      sort: 'RATING_DESC',
      pageNo: 3,
      pageSize: 15,
    );
    expect(result.total, 81);
    expect(
      transport.calls.single.query,
      containsPair('availability', 'OFFLINE'),
    );
    expect(transport.calls.single.query, containsPair('pageNo', 3));
    expect(transport.calls.single.query, containsPair('pageSize', 15));
    expect(transport.calls.single.query, containsPair('sort', 'RATING_DESC'));
    expect(transport.calls.single.query, containsPair('keyword', '测试'));
    expect(transport.calls.single.query, containsPair('gameCode', 'GAME'));
    expect(transport.calls.single.auth, isFalse);
    await repo.get('coach-1');
    expect(transport.calls.last.auth, isTrue);
  });

  testWidgets('未登录仅展示陪玩快照，登录后重新加载真实服务和档期', (tester) async {
    final transport = CheckoutTransport(
      (call) => call.path == '/client/playmate/get'
          ? companionDto()
          : call.path == '/client/playmate/services/page'
          ? companionOffersDto(detail: call.query.containsKey('productId'))
          : checkoutServiceDto(),
    );
    final state = checkoutState(transport);
    final account = state.currentUser;
    state.currentUser = null;
    await pumpFlow(
      tester,
      state,
      CompanionDetailScreen(companion: mapPlaymate(companionDto())),
    );
    expect(transport.calls, isEmpty);
    expect(find.text('登录后选择服务'), findsOneWidget);
    state.currentUser = account;
    await tester.tap(find.text('登录后选择服务'));
    await tester.pumpAndSettle();
    expect(
      transport.calls.where((call) => call.path == '/client/playmate/get'),
      hasLength(1),
    );
    expect(
      tester
          .widget<PrimaryButton>(find.byKey(const Key('companion-book')))
          .onPressed,
      isNotNull,
    );
    expect(tester.takeException(), isNull);
  });

  test('指定单取消使用指定接口，拒单回池后不再沿用指定支付', () async {
    final transport = CheckoutTransport((_) => checkoutOrderDto(status: 110));
    final repo = OrderRepository(ApiClient(transport));
    await repo.cancel(
      mapClientOrderDetail(checkoutOrderDto(status: 40, designated: true)),
    );
    expect(transport.calls.single.path, '/client/order/designated/cancel');
    expect(transport.calls.single.body, containsPair('expectedVersion', 1));
    final returnedToPool = mapClientOrderDetail(checkoutOrderDto());
    expect(returnedToPool.isDesignated, isFalse);
    expect(returnedToPool.canPay, isFalse);
    await expectLater(
      repo.confirmAndPay(returnedToPool),
      throwsA(isA<ApiError>()),
    );
    expect(transport.calls, hasLength(1));
  });

  testWidgets('从陪玩大厅选择服务、切换规格及档期、提交邀约、接单支付闭环', (tester) async {
    var status = 40;
    final transport = CheckoutTransport((call) {
      if (call.path == '/client/playmate/page') {
        return {
          'list': [companionDto()],
          'total': 1,
        };
      }
      if (call.path == '/client/playmate/filter-options') {
        return {
          'gameOptions': [
            {'id': 'GAME', 'name': '测试游戏'},
          ],
        };
      }
      if (call.path == '/client/playmate/services/page') {
        return companionOffersDto(detail: call.query.containsKey('productId'));
      }
      if (call.path == '/client/playmate/get') return companionDto();
      if (call.path == '/client/catalog/service/get') {
        return checkoutServiceDto();
      }
      if (call.path == '/client/order/quote') {
        return {'intentQuoteToken': 'intent-real'};
      }
      if (call.path.endsWith('/confirm-and-pay')) status = 60;
      return checkoutOrderDto(
        status: status,
        version: status == 40
            ? 1
            : status == 50
            ? 2
            : 3,
        designated: true,
      );
    });
    final state = checkoutState(transport);
    await pumpFlow(tester, state, const CompanionsScreen());
    await tester.tap(find.byKey(const Key('companion-coach-1')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('presale-voice-button')), findsNothing);
    await reveal(
      tester,
      find.byKey(const Key('companion-service-1938475629384756293')),
    );
    await tester.tap(
      find.byKey(const Key('companion-service-1938475629384756293')),
    );
    await tester.pumpAndSettle();
    expect(find.byType(ServiceDetailScreen), findsOneWidget);
    await reveal(tester, find.text('双小时'));
    await tester.tap(find.text('双小时'));
    await tester.pumpAndSettle();
    expect(find.text('173 钻石'), findsWidgets);
    await reveal(tester, find.byType(DropdownButtonFormField<String>));
    final dropdown = tester.widget<DropdownButtonFormField<String>>(
      find.byType(DropdownButtonFormField<String>),
    );
    final scheduled = companionBookingSlots(
      mapPlaymate(companionDto()),
    ).firstWhere((slot) => slot != '立即开始');
    dropdown.onChanged!(scheduled);
    await tester.pumpAndSettle();
    expect(find.text('指定陪玩 · 测试陪玩'), findsOneWidget);
    await tester.tap(find.text('填写需求'));
    await tester.pumpAndSettle();
    final demand = tester.widget<DemandFormScreen>(
      find.byType(DemandFormScreen),
    );
    expect(demand.companion?.id, 'coach-1');
    expect(demand.sku.id, 'sku-120');
    expect(demand.schedule, scheduled);
    expect(demand.estimatedPrice, 173);
    await reveal(tester, find.byKey(const Key('demand-agree')));
    await tester.tap(find.byKey(const Key('demand-agree')));
    await tester.tap(find.byKey(const Key('demand-submit')));
    await tester.pumpAndSettle();
    expect(find.byType(OrderDetailScreen), findsOneWidget);
    final create = transport.calls.singleWhere(
      (call) => call.path == '/client/order/create',
    );
    expect(create.body, containsPair('skuId', 'sku-120'));
    expect(create.body, containsPair('designatedPlaymateId', 'coach-1'));
    expect(create.body, containsPair('homepagePlaymateId', 'coach-1'));
    expect(create.body, containsPair('intentQuoteToken', 'intent-real'));
    expect(create.body, containsPair('scheduledStartTime', '$scheduled:00'));
    expect(
      transport.calls.where((call) => call.path.endsWith('/confirm-and-pay')),
      isEmpty,
    );
    expect(state.balance, 500);
    expect(state.orderById('order-1')!.canPay, isFalse);
    status = 50;
    await state.refreshOrder('order-1');
    await tester.pumpAndSettle();
    await tester.tap(find.text('确认报价并支付'));
    await tester.pumpAndSettle();
    expect(find.byType(PaymentScreen), findsOneWidget);
    await reveal(tester, find.byType(CheckboxListTile));
    await tester.tap(find.byType(CheckboxListTile));
    await tester.pumpAndSettle();
    await tester.tap(find.text('支付 96 钻石'));
    await tester.pumpAndSettle();
    expect(find.text('支付成功'), findsOneWidget);
    final payment = transport.calls.singleWhere(
      (call) => call.path.endsWith('/confirm-and-pay'),
    );
    expect(payment.path, '/client/order/designated/confirm-and-pay');
    expect(payment.body, containsPair('expectedVersion', 2));
    expect(payment.body, containsPair('quoteToken', 'quote-1'));
    expect(payment.body, containsPair('designatedPlaymateId', 'coach-1'));
    expect(state.orderById('order-1')!.orderRoomId, 'fulfillment-room');
    await tester.tap(find.text('完成'));
    await tester.pumpAndSettle();
    expect(find.byType(OrderDetailScreen), findsOneWidget);
    expect(find.text('进入订单房'), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('离线陪玩保留指定对象并默认公开预约，零档期时不可提交', (tester) async {
    var empty = false;
    final transport = CheckoutTransport(
      (call) => call.path == '/client/playmate/get'
          ? {
              ...companionDto(online: false),
              if (empty) ...{'schedule': {}, 'nextWeekSchedule': {}},
            }
          : call.path == '/client/playmate/services/page'
          ? companionOffersDto(detail: call.query.containsKey('productId'))
          : checkoutServiceDto(),
    );
    await pumpFlow(
      tester,
      checkoutState(transport),
      ServiceDetailScreen(
        service: mapCatalogService(checkoutServiceDto()),
        initialCompanion: mapPlaymate(companionDto(online: false)),
        initialSchedule: '立即开始',
      ),
    );
    await reveal(tester, find.byType(DropdownButtonFormField<String>));
    final dropdown = tester.widget<DropdownButton<String>>(
      find.byType(DropdownButton<String>),
    );
    expect(dropdown.items!.map((item) => item.value), isNot(contains('立即开始')));
    expect(
      tester.widget<PrimaryButton>(find.byType(PrimaryButton)).onPressed,
      isNotNull,
    );
    empty = true;
    await tester.pumpWidget(const SizedBox());
    final emptyState = checkoutState(transport);
    addTearDown(emptyState.dispose);
    await tester.pumpWidget(
      ClubScope(
        notifier: emptyState,
        child: MaterialApp(
          theme: OriginTheme.dark(),
          home: ServiceDetailScreen(
            service: mapCatalogService(checkoutServiceDto()),
            initialCompanion: mapPlaymate(companionDto(online: false)),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(
      tester.widget<PrimaryButton>(find.byType(PrimaryButton)).onPressed,
      isNull,
    );
    await reveal(tester, find.text('未来两周暂无可接单时段'));
    expect(tester.takeException(), isNull);
  });

  testWidgets('资料请求失败不会用列表快照下单，重试后也不按游戏猜测关联服务', (tester) async {
    var failing = true;
    final transport = CheckoutTransport((call) {
      if (failing) throw const ApiError('资料暂不可用', kind: ApiErrorKind.network);
      if (call.path == '/client/playmate/services/page') {
        return companionOffersDto(total: 0);
      }
      return companionDto(serviceIds: []);
    });
    await pumpFlow(
      tester,
      checkoutState(transport),
      CompanionDetailScreen(companion: mapPlaymate(companionDto())),
    );
    expect(
      tester
          .widget<PrimaryButton>(find.byKey(const Key('companion-book')))
          .onPressed,
      isNull,
    );
    failing = false;
    await reveal(tester, find.text('重新加载陪玩资料'));
    await tester.tap(find.text('重新加载陪玩资料'));
    await tester.pumpAndSettle();
    expect(
      transport.calls.where(
        (call) => call.path == '/client/catalog/service/get',
      ),
      isEmpty,
    );
    expect(
      tester
          .widget<PrimaryButton>(find.byKey(const Key('companion-book')))
          .onPressed,
      isNull,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('主页从陪玩上架目录读服务卡，不逐个加载平台商品详情', (tester) async {
    final transport = CheckoutTransport((call) {
      if (call.path == '/client/playmate/get') {
        return companionDto(serviceIds: ['missing', '1938475629384756293']);
      }
      if (call.path == '/client/playmate/services/page') {
        return companionOffersDto();
      }
      throw StateError('不应逐卡读取商品');
    });
    final state = checkoutState(transport);
    await pumpFlow(
      tester,
      state,
      CompanionDetailScreen(companion: mapPlaymate(companionDto())),
    );
    await reveal(
      tester,
      find.byKey(const Key('companion-service-1938475629384756293')),
    );
    expect(
      find.byKey(const Key('companion-service-1938475629384756293')),
      findsOneWidget,
    );
    expect(
      transport.calls.where((call) => call.path == '/client/playmate/get'),
      hasLength(1),
    );
    expect(tester.takeException(), isNull);
  });

  test('本人、无报价及未公开档期在创建请求前拦截', () async {
    final transport = CheckoutTransport((_) => throw StateError('不应发送写请求'));
    final state = checkoutState(transport);
    addTearDown(state.dispose);
    final service = mapCatalogService(checkoutServiceDto());
    await expectLater(
      state.createOrder(
        CreateOrderCommand(
          service: service,
          sku: service.skus.first,
          scheduleLabel: '立即开始',
          companion: mapPlaymate(
            companionDto(userId: 'player-1'),
            detailsLoaded: true,
          ),
        ),
      ),
      throwsA(isA<ApiError>()),
    );
    final repository = OrderRepository(ApiClient(transport));
    for (final dto in [
      {...companionDto(), 'skuPrices': {}},
      {...companionDto(), 'serviceIds': []},
      companionDto(online: false),
    ]) {
      await expectLater(
        repository.create(
          CreateOrderCommand(
            service: service,
            sku: service.skus.first,
            scheduleLabel: '立即开始',
            companion: mapPlaymate(dto, detailsLoaded: true),
          ),
        ),
        throwsA(isA<ApiError>()),
      );
    }
    expect(transport.calls, isEmpty);
  });

  testWidgets('新查询不被旧响应覆盖，分页失败保留首屏并可重试', (tester) async {
    final old = Completer<Object?>();
    var failure = true;
    final transport = CheckoutTransport((call) {
      if (call.path == '/client/playmate/filter-options') {
        return {'gameOptions': []};
      }
      if (call.query['keyword'] == '旧查询') return old.future;
      if (call.query['pageNo'] == 2 && failure) {
        throw const ApiError('下一页失败', kind: ApiErrorKind.network);
      }
      return {
        'list': [
          companionDto(
            id: call.query['pageNo'] == 2 ? 'second' : 'first',
            name: call.query['keyword'] == '新查询' ? '新结果' : '测试陪玩',
          ),
        ],
        'total': 2,
      };
    });
    await pumpFlow(tester, checkoutState(transport), const CompanionsScreen());
    final search = find.byKey(const Key('companions-search'));
    await tester.enterText(search, '旧查询');
    await tester.pump(const Duration(milliseconds: 300));
    await tester.enterText(search, '新查询');
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpAndSettle();
    old.complete({
      'list': [companionDto(name: '过期结果')],
      'total': 1,
    });
    await tester.pumpAndSettle();
    expect(find.text('新结果'), findsOneWidget);
    expect(find.text('过期结果'), findsNothing);
    await tester.tap(find.text('加载更多陪玩'));
    await tester.pumpAndSettle();
    expect(find.text('新结果'), findsOneWidget);
    failure = false;
    await tester.tap(find.text('重试加载'));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('companion-second')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('陪玩大厅和主页在窄屏与桌面都无溢出', (tester) async {
    final transport = CheckoutTransport(
      (call) => call.path == '/client/playmate/page'
          ? {
              'list': [companionDto(name: '陪玩昵称较长测试')],
              'total': 1,
            }
          : call.path == '/client/playmate/get'
          ? companionDto(name: '陪玩昵称较长测试')
          : call.path == '/client/playmate/services/page'
          ? companionOffersDto(detail: call.query.containsKey('productId'))
          : checkoutServiceDto(),
    );
    await pumpFlow(
      tester,
      checkoutState(transport),
      const CompanionsScreen(),
      size: const Size(320, 740),
    );
    expect(tester.takeException(), isNull);
    await tester.tap(find.byKey(const Key('companion-coach-1')));
    await tester.pumpAndSettle();
    await reveal(
      tester,
      find.byKey(const Key('companion-service-1938475629384756293')),
    );
    expect(tester.takeException(), isNull);
    tester.view.physicalSize = const Size(1280, 900);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
