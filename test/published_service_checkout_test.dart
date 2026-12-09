import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:origin_club/core/api/api_client.dart';
import 'package:origin_club/core/api/api_error.dart';
import 'package:origin_club/core/app_state.dart';
import 'package:origin_club/core/purchase_quantity.dart';
import 'package:origin_club/core/theme.dart';
import 'package:origin_club/features/discovery/catalog_mappers.dart';
import 'package:origin_club/features/discovery/playmate_catalog_repository.dart';
import 'package:origin_club/features/orders/order_mappers.dart';
import 'package:origin_club/features/orders/order_repository.dart';
import 'package:origin_club/screens/services_screen.dart';
import 'package:origin_club/screens/service_detail_screen.dart';
import 'package:origin_club/screens/order_detail_screen.dart';
import 'support/checkout_fixture.dart';

const productId = 'club-product-alpha';
const listItem = {
  'id': productId,
  'displayName': '街区协作',
  'minimumPrice': '20.00',
  'gameName': '三角洲行动',
  'soldCount': 0,
};
Map<String, dynamic> publishedDto() => {
  ...listItem,
  'orderContractVersion': 2,
  'requirementSchemaVersion': 341,
  'orderFields': [
    {
      'key': 'dispatchRequirements',
      'label': '派单要求',
      'type': 'TEXT',
      'required': false,
      'maxLength': 1000,
    },
  ],
  'productDefinition': {
    'id': productId,
    'name': '街区协作',
    'publicationRevision': 7,
    'status': '已上架',
    'gameId': 'game',
    'gameName': '三角洲行动',
    'gameplay': '街区推进',
    'introductionMarkdown': '全程协作',
    'unitSnapshot': {'name': '小时'},
    'quantity': {'min': 1, 'step': 0.5, 'max': 3},
    'dimensions': [
      {
        'id': 'gender',
        'name': '性别',
        'values': [
          {'id': 'm', 'name': '男'},
          {'id': 'f', 'name': '女'},
        ],
      },
    ],
    'specificationOrder': [r'$players', r'$people', 'spec:gender'],
    'skus': [
      for (final (id, people, gender, price) in [
        ('one', 1, 'm', 20),
        ('two', 2, 'f', 50),
        ('hidden', 1, 'f', 100),
      ])
        {
          'id': id,
          'people': people,
          'players': 1,
          'attributes': {'gender': gender},
          'enabled': id != 'hidden',
          'price': price,
          'introductionMarkdown': id == 'two' ? '双人介绍' : '',
        },
    ],
  },
};
final policy = {'customOrderSelfCreateEnabled': 1, 'customOrderGrabEnabled': 0};
Future<void> launch(WidgetTester tester, ClubState state, Widget screen) async {
  tester.view.physicalSize = const Size(360, 800);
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

Future<void> visibleTap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.pumpAndSettle();
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('目录独立加载服务类型，迟到首屏不覆盖新筛选，重置后进入真实发布规格', (tester) async {
    final first = Completer<Object?>();
    final calls = CheckoutTransport((r) {
      if (r.path.endsWith('/filter-options')) {
        return {
          'gameOptions': [
            {'gameCode': 'g', 'gameName': '三角洲'},
          ],
          'categoryOptions': [
            {'storeCategoryId': '90071992547410001', 'categoryName': '护航'},
          ],
        };
      }
      if (r.path.endsWith('/page')) {
        return !first.isCompleted && !r.query.containsKey('storeCategoryId')
            ? first.future
            : {
                'list': [listItem],
                'total': 1,
              };
      }
      if (r.path.endsWith('/get')) return publishedDto();
      if (r.path.endsWith('/policy')) return policy;
      throw StateError(r.path);
    });
    final state = checkoutState(calls);
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(state.dispose);
    await tester.pumpWidget(
      ClubScope(
        notifier: state,
        child: const MaterialApp(home: Scaffold(body: ServicesScreen())),
      ),
    );
    await tester.pump();
    await tester.pump();
    await tester.tap(find.text('护航'));
    await tester.pumpAndSettle();
    expect(calls.calls.last.query['storeCategoryId'], '90071992547410001');
    first.complete({
      'list': [
        {'id': 'stale', 'displayName': '过期列表'},
      ],
      'total': 1,
    });
    await tester.pumpAndSettle();
    expect(find.text('过期列表'), findsNothing);
    expect(find.text('共匹配到 1 个在售服务'), findsOneWidget);
    await visibleTap(tester, find.text('重置筛选'));
    expect(calls.calls.last.query.containsKey('storeCategoryId'), isFalse);
    await visibleTap(tester, find.text('立即下单'));
    expect(find.text('服务规格（2）'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('发布目录可选多人、半小时、整单加价和派单要求，并从固定底栏创建订单', (tester) async {
    final transport = CheckoutTransport((r) {
      if (r.path.contains('/catalog/service/get')) return publishedDto();
      if (r.path.endsWith('/policy')) return policy;
      if (r.path.endsWith('/create') || r.path.endsWith('/order/get')) {
        return checkoutOrderDto();
      }
      return {};
    });
    await launch(
      tester,
      checkoutState(transport),
      ServiceDetailScreen(service: mapCatalogService(listItem)),
    );
    await visibleTap(tester, find.byKey(const ValueKey(r'spec-$people-2')));
    expect(find.byKey(const ValueKey('spec-spec:gender-m')), findsNothing);
    expect(find.byKey(const ValueKey('spec-spec:gender-f')), findsOneWidget);
    expect(find.text('50 钻石'), findsOneWidget);
    await visibleTap(tester, find.byKey(const Key('quantity-plus')));
    await visibleTap(tester, find.text('加价'));
    await tester.enterText(find.byType(TextField).last, '5');
    await visibleTap(tester, find.text('确认加价'));
    expect(find.text('80 钻石'), findsOneWidget);
    final note = find.byKey(const Key('order-field-dispatchRequirements'));
    await tester.ensureVisible(note);
    await tester.enterText(note, '语音报点');
    await tester.pump();
    await tester.ensureVisible(find.byKey(const Key('published-submit')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('published-submit')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    final body = transport.calls
        .singleWhere((r) => r.path == '/client/order/create')
        .body;
    expect(body['skuId'], 'two');
    expect(body['quantity'].toString(), '1.5');
    expect(body['extraDiamondAmount'], 5);
    expect(body['productDefinitionVersion'], 7);
    expect(body['requirementSchemaVersion'], 341);
    expect(body['requirementValues'], {'dispatchRequirements': '语音报点'});
    expect(find.byType(OrderDetailScreen), findsOneWidget);
    expect(find.byKey(const Key('order-matching-hero-card')), findsOneWidget);
    expect(find.text('订单已完成'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  test('部分指定先报价，创建结果未知则重放完整原请求包含原报价令牌', () async {
    final service = mapCatalogService(publishedDto());
    final sku = service.skus.last;
    var hasTimedOut = false;
    final transport = CheckoutTransport((r) {
      if (r.path.endsWith('/quote')) return {'intentQuoteToken': 'intent-1'};
      if (r.body['requestNo'] == 'req' && !hasTimedOut) {
        hasTimedOut = true;
        throw const ApiError('超时', kind: ApiErrorKind.timeout);
      }
      return checkoutOrderDto(designated: true);
    });
    final repo = OrderRepository(ApiClient(transport));
    final member = mapCandidate({
      'id': 'p',
      'productId': productId,
      'skuId': sku.id,
      'skuPrice': 50,
      'availableNow': true,
    });
    final command = CreateOrderCommand(
      service: service,
      sku: sku,
      scheduleLabel: '立即开始',
      companion: member,
      extraAmount: 6,
      requestNo: 'req',
    );
    await expectLater(repo.create(command), throwsA(isA<ApiError>()));
    expect(repo.hasPendingCreate, isTrue);
    await repo.create(command);
    expect(transport.calls.map((r) => r.path), [
      '/client/order/quote',
      '/client/order/create',
      '/client/order/create',
    ]);
    expect(transport.calls[1].body, transport.calls[2].body);
    expect(transport.calls.first.body['designatedPlaymateIds'], ['p']);
    expect(transport.calls.first.body['extraDiamondAmount'], 6);
    expect(repo.hasPendingCreate, isFalse);
  });

  test('自定义单遵循自行创建与全员指定开关，使用固定整单价格', () async {
    final s = mapCatalogService(publishedDto()),
        repoCalls = CheckoutTransport((_) => checkoutOrderDto());
    final repo = OrderRepository(ApiClient(repoCalls));
    for (final p in [
      (selfCreate: false, autoMatch: true),
      (selfCreate: true, autoMatch: false),
    ]) {
      await expectLater(
        repo.create(
          CreateOrderCommand(
            service: s,
            sku: s.skus.last,
            scheduleLabel: '立即开始',
            purchaseMode: 'CUSTOM',
            customPolicy: p,
            customRequirement: '陪练',
            fixedAmount: 91,
          ),
        ),
        throwsA(isA<ApiError>()),
      );
    }
    expect(repoCalls.calls, isEmpty);
    await repo.create(
      CreateOrderCommand(
        service: s,
        sku: s.skus.last,
        scheduleLabel: '立即开始',
        purchaseMode: 'CUSTOM',
        customPolicy: (selfCreate: true, autoMatch: true),
        customRequirement: '陪练',
        fixedAmount: 91,
      ),
    );
    final r = repoCalls.calls.single;
    expect(r.path, '/client/order/custom/create');
    expect(r.body['fixedDiamondAmount'], 91);
    expect(r.body['quantity'], 1);
    expect(r.body.containsKey('extraDiamondAmount'), isFalse);
  });

  test('多人试音和普通支付采用整组名单与版本，失效名单不能支付', () async {
    final seats = [
      for (final id in ['a', 'b'])
        {
          'id': 'row-$id',
          'seatId': 'seat-$id',
          'playmateId': id,
          'displayName': id,
          'eligible': true,
        },
    ];
    final data = {
      ...checkoutOrderDto(status: 50),
      'memberCount': 2,
      'orderContractVersion': 2,
      'matching': {
        'matchedCount': 2,
        'teamVersion': 4,
        'teamQuoteToken': 'team',
        'candidates': seats,
      },
    };
    final transport = CheckoutTransport(
      (r) => r.path.endsWith('/quote')
          ? {
              'orderId': 'order-1',
              'candidatePlaymateId': 'a',
              'candidatePlaymateIds': ['a', 'b'],
              'orderVersion': 1,
              'selectionVersion': 2,
              'candidates': seats,
              'quoteToken': 'token',
              'payAmount': 96,
              'expiresAt': DateTime.now()
                  .add(const Duration(minutes: 2))
                  .toIso8601String(),
            }
          : checkoutOrderDto(status: 60),
    );
    final repo = OrderRepository(ApiClient(transport));
    final order = mapClientOrderDetail(data);
    await repo.confirmAndPay(order);
    expect(transport.calls.last.body['candidateIds'], ['row-a', 'row-b']);
    expect(transport.calls.last.body['expectedTeamVersion'], 4);
    final audition = mapClientOrderDetail({
      ...checkoutOrderDto(audition: true),
      'memberCount': 2,
      'orderContractVersion': 2,
    });
    await expectLater(
      repo.quoteAudition(audition, 'a', ['a', 'a']),
      throwsA(isA<ApiError>()),
    );
    final quote = await repo.quoteAudition(audition, 'a', ['a', 'b']);
    await repo.payAudition(audition, quote, requestNo: 'pay');
    expect(transport.calls.last.body['candidatePlaymateIds'], ['a', 'b']);
    expect(transport.calls.last.body['selectionVersion'], 2);
    expect(
      PurchaseQuantity.fromJson({
        'min': 0.5,
        'step': 0.5,
        'max': 1,
      }).total(3, BigInt.from(500000), 0),
      isNull,
    );
  });
}
