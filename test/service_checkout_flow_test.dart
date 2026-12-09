import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:origin_club/core/api/api_error.dart';
import 'package:origin_club/core/app_state.dart';
import 'package:origin_club/core/theme.dart';
import 'package:origin_club/features/discovery/catalog_mappers.dart';
import 'package:origin_club/features/discovery/playmate_catalog_repository.dart';
import 'package:origin_club/features/orders/order_mappers.dart';
import 'package:origin_club/screens/demand_form_screen.dart';
import 'package:origin_club/screens/order_detail_screen.dart';
import 'package:origin_club/screens/payment_screen.dart';
import 'package:origin_club/screens/service_detail_screen.dart';
import 'package:origin_club/widgets/origin_ui.dart';

import 'support/checkout_fixture.dart';
import 'support/companion_fixture.dart';

Future<void> pumpCheckout(
  WidgetTester tester,
  ClubState state,
  Widget screen,
) async {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(state.dispose);
  await tester.pumpWidget(
    ClubScope(
      notifier: state,
      child: MaterialApp(theme: OriginTheme.dark(), home: screen),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('从陪玩入口下单会重新校验并保留可接单的预选陪玩', (tester) async {
    final dto = {
      'id': 'coach-1',
      'userId': 'coach-user',
      'displayName': '测试陪玩',
      'skuId': 'sku-60',
      'skuPrice': 96,
      'availableNow': true,
    };
    final transport = CheckoutTransport(
      (request) => request.path == '/client/playmate/get'
          ? companionDto()
          : request.path == '/client/playmate/services/page'
          ? companionOffersDto(detail: true)
          : checkoutServiceDto(),
    );
    await pumpCheckout(
      tester,
      checkoutState(transport),
      ServiceDetailScreen(
        service: mapCatalogService(checkoutServiceDto()),
        initialCompanion: mapCandidate(dto),
      ),
    );
    expect(find.text('96 钻石'), findsWidgets);
    await tester.scrollUntilVisible(
      find.text('指定陪玩 · 测试陪玩'),
      250,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.text('指定陪玩 · 测试陪玩'), findsOneWidget);
    expect(
      transport.calls.where((call) => call.path.endsWith('candidate-page')),
      isEmpty,
    );
    expect(
      tester.widget<PrimaryButton>(find.byType(PrimaryButton)).onPressed,
      isNotNull,
    );
  });
  testWidgets('服务详情在窄屏和桌面尺寸都无布局溢出', (tester) async {
    final service = mapCatalogService(checkoutServiceDto());
    await pumpCheckout(
      tester,
      checkoutState(CheckoutTransport((_) => checkoutServiceDto())),
      ServiceDetailScreen(service: service),
    );
    for (final size in [const Size(320, 740), const Size(1280, 900)]) {
      tester.view.physicalSize = size;
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
      expect(find.text('填写需求'), findsOneWidget);
    }
  });
  testWidgets('真实服务没有动态模板时不伪造联系信息或通用必填字段', (tester) async {
    final service = mapCatalogService(checkoutServiceDto());
    final state = checkoutState(CheckoutTransport((_) => checkoutOrderDto()));
    await pumpCheckout(
      tester,
      state,
      DemandFormScreen(
        service: service,
        sku: service.skus.first,
        schedule: '立即开始',
        estimatedPrice: 80,
      ),
    );
    expect(find.text('联系信息'), findsNothing);
    expect(find.text('玩家昵称'), findsNothing);
    expect(find.text('游戏区服'), findsNothing);
    expect(find.text('本次训练目标（选填）'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('选择需求后提交真实选项值，成功进入该订单详情', (tester) async {
    final service = mapCatalogService(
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
          {'key': 'voice', 'label': '语音', 'type': 'BOOLEAN'},
          {
            'key': 'focus',
            'label': '关注方向',
            'type': 'MULTI_SELECT',
            'options': [
              {'value': 'TEAM', 'label': '团队配合'},
            ],
          },
        ],
      ),
    );
    final transport = CheckoutTransport((_) => checkoutOrderDto());
    await pumpCheckout(
      tester,
      checkoutState(transport),
      DemandFormScreen(
        service: service,
        sku: service.skus.first,
        schedule: '立即开始',
        estimatedPrice: 80,
      ),
    );
    await tester.tap(find.byKey(const Key('order-field-zone')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('微信区').last);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('order-field-voice')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('否').last);
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('order-field-focus-团队配合')));
    await tester.scrollUntilVisible(
      find.byKey(const Key('demand-agree')),
      220,
      scrollable: find.byType(Scrollable).first,
    );
    await Scrollable.ensureVisible(
      tester.element(find.byKey(const Key('demand-agree'))),
      alignment: .5,
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('demand-agree')));
    await tester.tap(find.byKey(const Key('demand-submit')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    final create = transport.calls.singleWhere(
      (e) => e.path == '/client/order/create',
    );
    expect(create.body['requirementValues'], {
      'zone': 'WX',
      'voice': 'false',
      'focus': '["TEAM"]',
    });
    expect(find.byType(OrderDetailScreen), findsOneWidget);
    expect(find.text('ORDER202609070001'), findsOneWidget);
    expect(find.text('正在匹配中'), findsOneWidget);
    expect(find.text('订单已完成'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('服务详情加载失败禁用下单，重试后空规格仍不允许提交', (tester) async {
    var failing = true;
    final transport = CheckoutTransport((_) {
      if (failing) throw const ApiError('详情暂不可用', kind: ApiErrorKind.network);
      return {...checkoutServiceDto(), 'skus': []};
    });
    await pumpCheckout(
      tester,
      checkoutState(transport),
      ServiceDetailScreen(service: mapCatalogService(checkoutServiceDto())),
    );
    expect(find.text('详情暂不可用'), findsOneWidget);
    expect(
      tester.widget<PrimaryButton>(find.byType(PrimaryButton)).onPressed,
      isNull,
    );
    failing = false;
    await tester.tap(find.text('重新加载'));
    await tester.pumpAndSettle();
    expect(find.text('当前服务暂无可购买规格'), findsOneWidget);
    expect(
      tester.widget<PrimaryButton>(find.byType(PrimaryButton)).onPressed,
      isNull,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('创建超时后重试同一份需求复用 requestNo', (tester) async {
    var attempts = 0;
    final transport = CheckoutTransport((call) {
      if (call.path == '/client/order/create' && attempts++ == 0) {
        throw const ApiError('提交超时', kind: ApiErrorKind.timeout);
      }
      return checkoutOrderDto();
    });
    final service = mapCatalogService(checkoutServiceDto());
    await pumpCheckout(
      tester,
      checkoutState(transport),
      DemandFormScreen(
        service: service,
        sku: service.skus.first,
        schedule: '立即开始',
        estimatedPrice: 80,
      ),
    );
    await tester.scrollUntilVisible(
      find.byKey(const Key('demand-agree')),
      220,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.byKey(const Key('demand-agree')));
    await tester.tap(find.byKey(const Key('demand-submit')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('demand-submit')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    final creates = transport.calls
        .where((e) => e.path == '/client/order/create')
        .toList();
    expect(creates, hasLength(2));
    expect(creates.first.body['requestNo'], creates.last.body['requestNo']);
    expect(find.byType(OrderDetailScreen), findsOneWidget);
  });

  testWidgets('支付超时且回读失败时锁定支付，刷新核实后显示已支付', (tester) async {
    var submitted = false;
    var recovered = false;
    final transport = CheckoutTransport((call) {
      if (call.path.endsWith('confirm-and-pay')) {
        submitted = true;
        throw const ApiError('支付超时', kind: ApiErrorKind.timeout);
      }
      if (call.path == '/client/order/get' && submitted && !recovered) {
        throw const ApiError('状态同步失败', kind: ApiErrorKind.network);
      }
      return checkoutOrderDto(
        status: recovered ? 60 : 50,
        version: recovered ? 3 : 2,
      );
    });
    await pumpCheckout(
      tester,
      checkoutState(transport),
      PaymentScreen(
        order: mapClientOrderDetail(checkoutOrderDto(status: 50, version: 2)),
      ),
    );
    await tester.scrollUntilVisible(find.byType(CheckboxListTile), 200);
    await tester.tap(find.byType(CheckboxListTile));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(PrimaryButton));
    await tester.pumpAndSettle();
    expect(find.text('支付结果尚未确认，请刷新订单核实，暂不可重复支付'), findsOneWidget);
    expect(
      tester.widget<PrimaryButton>(find.byType(PrimaryButton)).onPressed,
      isNull,
    );
    expect(
      transport.calls.where((e) => e.path.endsWith('confirm-and-pay')),
      hasLength(1),
    );
    recovered = true;
    await tester.scrollUntilVisible(find.text('刷新订单核实状态'), -250);
    await tester.tap(find.text('刷新订单核实状态'));
    await tester.pumpAndSettle();
    expect(find.text('支付已完成'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
