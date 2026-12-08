import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:origin_club/core/app_state.dart';
import 'package:origin_club/core/mock_data.dart';
import 'package:origin_club/core/theme.dart';
import 'package:origin_club/features/discovery/catalog_mappers.dart';
import 'package:origin_club/screens/companion_detail_screen.dart';
import 'package:origin_club/screens/service_detail_screen.dart';

import 'support/checkout_fixture.dart';
import 'support/companion_fixture.dart';

void main() {
  testWidgets('人物背景图只在顶部展示，中途下滑保持折叠，回到顶部才重新展开', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final companion = MockData.companions.firstWhere(
      (item) => item.id == 'provider-north',
    );

    await tester.pumpWidget(
      MaterialApp(
        theme: OriginTheme.dark(),
        home: CompanionDetailScreen(companion: companion),
      ),
    );
    await tester.pumpAndSettle();

    final header = find.byKey(const Key('profile-collapsible-header'));
    final compactBar = find.byKey(const Key('profile-collapsed-bar'));
    expect(tester.getSize(header).height, greaterThan(380));
    expect(tester.widget<Opacity>(compactBar).opacity, 0);

    await tester.drag(
      find.byKey(const Key('companion-profile-scroll')),
      const Offset(0, -520),
    );
    await tester.pumpAndSettle();

    expect(tester.getSize(header).height, lessThanOrEqualTo(72));
    expect(tester.widget<Opacity>(compactBar).opacity, 1);

    // 仍在页面中部轻微下滑（向下拖动）时，不应弹开人物大背景图
    await tester.drag(
      find.byKey(const Key('companion-profile-scroll')),
      const Offset(0, 120),
    );
    await tester.pumpAndSettle();

    expect(tester.getSize(header).height, lessThanOrEqualTo(72));
    expect(tester.widget<Opacity>(compactBar).opacity, 1);

    // 滚动回到顶部后，人物大背景图重新展开
    await tester.drag(
      find.byKey(const Key('companion-profile-scroll')),
      const Offset(0, 520),
    );
    await tester.pumpAndSettle();

    expect(tester.getSize(header).height, greaterThan(380));
    expect(tester.widget<Opacity>(compactBar).opacity, 0);
    expect(tester.takeException(), isNull);
  });

  testWidgets('TA的服务列表项仅保留立即下单，不与底部聊一聊按钮冲突', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final transport = CheckoutTransport(
      (call) => call.path == '/client/playmate/get'
          ? companionDto()
          : companionOffersDto(),
    );
    final state = checkoutState(transport);
    addTearDown(state.dispose);

    await tester.pumpWidget(
      ClubScope(
        notifier: state,
        child: MaterialApp(
          theme: OriginTheme.dark(),
          home: CompanionDetailScreen(companion: mapPlaymate(companionDto())),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final serviceCard = find.byKey(
      const Key('companion-service-1938475629384756293'),
    );
    await tester.scrollUntilVisible(
      serviceCard,
      220,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();

    expect(serviceCard, findsOneWidget);
    expect(
      find.descendant(of: serviceCard, matching: find.text('立即下单')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: serviceCard, matching: find.text('咨询')),
      findsNothing,
    );
    expect(find.byKey(const Key('profile-chat')), findsOneWidget);
    expect(find.text('聊一聊'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('服务详情与下单界面在窄屏与宽屏下排版正常且支持切换交互', (tester) async {
    final transport = CheckoutTransport((call) {
      if (call.path.endsWith('/catalog/service/get')) {
        return {
          ...checkoutServiceDto(
            fields: [
              {
                'key': 'zone',
                'label': '区服',
                'type': 'SELECT',
                'options': [
                  {'value': 'WX', 'label': '微信区'},
                ],
              },
            ],
          ),
          'orderContractVersion': 2,
          'requirementSchemaVersion': 341,
          'productDefinition': {
            'id': '1938475629384756293',
            'name': '双人组队',
            'publicationRevision': 7,
            'status': '已上架',
            'gameId': 'GAME',
            'gameName': '测试游戏',
            'gameplay': '排位协作',
            'introductionMarkdown': '全程协作',
            'unitSnapshot': {'name': '小时'},
            'quantity': {'min': 1, 'step': 1, 'max': 5},
            'dimensions': [],
            'specificationOrder': [r'$players', r'$people'],
            'skus': [
              {
                'id': 'sku-60',
                'people': 1,
                'players': 1,
                'enabled': true,
                'price': 80,
              },
            ],
          },
        };
      }
      if (call.path.endsWith('/policy')) {
        return {'customOrderSelfCreateEnabled': 1, 'customOrderGrabEnabled': 1};
      }
      return {};
    });

    final state = checkoutState(transport);
    addTearDown(state.dispose);
    tester.view.physicalSize = const Size(320, 740);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      ClubScope(
        notifier: state,
        child: MaterialApp(
          theme: OriginTheme.dark(),
          home: ServiceDetailScreen(
            service: mapCatalogService(checkoutServiceDto()),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('服务详情与下单'), findsOneWidget);
    expect(find.text('履约安排'), findsOneWidget);
    expect(find.text('数量与加价'), findsOneWidget);
    expect(find.text('80 钻石'), findsOneWidget);
    expect(tester.takeException(), isNull);

    await tester.ensureVisible(find.text('指定陪玩师'));
    await tester.tap(find.text('指定陪玩师'));
    await tester.pumpAndSettle();
    expect(find.text('已指定 0 / 1 位 · 剩余名额由系统匹配'), findsOneWidget);
    expect(
      find.descendant(
        of: find.byKey(const Key('published-submit')),
        matching: find.text('选择陪玩师'),
      ),
      findsOneWidget,
    );

    tester.view.physicalSize = const Size(1280, 900);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('陪玩主页展示完整指标且窄屏无溢出，从TA的服务进入下单页保留指定陪玩', (tester) async {
    final fullProfile = {
      ...companionDto(),
      'punctualityRate': 99,
      'repurchaseRate': 88,
    };
    final transport = CheckoutTransport((call) {
      if (call.path == '/client/playmate/get') return fullProfile;
      if (call.path == '/client/playmate/services/page') {
        final dto = companionOffersDto(
          detail: call.query.containsKey('productId'),
        );
        (dto['list'] as List).first['publicationRevision'] = 7;
        return dto;
      }
      if (call.path.endsWith('/catalog/service/get')) {
        return {
          ...checkoutServiceDto(),
          'orderContractVersion': 2,
          'requirementSchemaVersion': 341,
          'productDefinition': {
            'id': '1938475629384756293',
            'name': '双人组队',
            'publicationRevision': 7,
            'status': '已上架',
            'gameId': 'GAME',
            'gameName': '测试游戏',
            'gameplay': '排位协作',
            'introductionMarkdown': '全程协作',
            'unitSnapshot': {'name': '小时'},
            'quantity': {'min': 1, 'step': 1, 'max': 5},
            'dimensions': [],
            'specificationOrder': [r'$players', r'$people'],
            'skus': [
              {
                'id': 'sku-60',
                'people': 1,
                'players': 1,
                'enabled': true,
                'price': 80,
              },
            ],
          },
        };
      }
      if (call.path.endsWith('/policy')) {
        return {'customOrderSelfCreateEnabled': 0, 'customOrderGrabEnabled': 0};
      }
      return {};
    });

    final state = checkoutState(transport);
    addTearDown(state.dispose);
    tester.view.physicalSize = const Size(320, 740);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      ClubScope(
        notifier: state,
        child: MaterialApp(
          theme: OriginTheme.dark(),
          home: CompanionDetailScreen(
            companion: mapPlaymate(fullProfile, detailsLoaded: true),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('99%'), findsOneWidget);
    expect(find.text('88%'), findsOneWidget);
    expect(tester.takeException(), isNull);

    final orderBtn = find.text('立即下单');
    await tester.scrollUntilVisible(
      orderBtn,
      220,
      scrollable: find.byType(Scrollable).first,
    );
    await Scrollable.ensureVisible(tester.element(orderBtn), alignment: .5);
    await tester.pumpAndSettle();
    await tester.tap(orderBtn);
    await tester.pumpAndSettle();

    expect(find.text('服务详情与下单'), findsOneWidget);
    expect(find.text('指定陪玩 · 测试陪玩'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
