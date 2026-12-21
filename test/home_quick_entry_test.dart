import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:origin_club/core/app_state.dart';
import 'package:origin_club/core/models.dart';
import 'package:origin_club/main.dart';
import 'package:origin_club/screens/companions_screen.dart';
import 'package:origin_club/screens/services_screen.dart';
import 'package:origin_club/screens/support_screen.dart';

class _CustomServicesClubState extends ClubState {
  _CustomServicesClubState(this.customServices);

  final List<ClubService> customServices;

  @override
  List<ClubService> get services => customServices;
}

void main() {
  ClubService buildService({
    required String id,
    required String name,
    required String category,
  }) {
    return ClubService(
      id: id,
      name: name,
      shortDescription: '$name 简介',
      description: '$name 详情',
      coverAsset: 'assets/services/service-apex.jpg',
      game: '三角洲',
      category: category,
      startingPrice: 99,
      tags: const ['高效履约'],
      skus: const [
        ServiceSku(
          name: '标准 1 小时',
          description: '标准服务时长',
          durationMinutes: 60,
          price: 99,
        ),
      ],
      schedule: const ['今天 20:00'],
      requirementLabels: const ['游戏大区'],
    );
  }

  Future<void> pumpHome(
    WidgetTester tester, {
    required ClubState state,
    Size size = const Size(390, 844),
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(OriginClubApp(state: state));
    await tester.pumpAndSettle();
  }

  test('matchServiceCategoryByKeyword 支持精确、前缀、包含与无匹配回退', () {
    const categories = {
      'store:101': '技术护航',
      'store:102': '物资跑刀',
      'store:103': '娱乐陪玩',
    };

    expect(matchServiceCategoryByKeyword(categories, 'store:101'), 'store:101');
    expect(matchServiceCategoryByKeyword(categories, '技术'), 'store:101');
    expect(matchServiceCategoryByKeyword(categories, '物资'), 'store:102');
    expect(matchServiceCategoryByKeyword(categories, '护航'), 'store:101');
    expect(matchServiceCategoryByKeyword(categories, '定制'), '');
    expect(matchServiceCategoryByKeyword(const {}, '技术'), '');
  });

  testWidgets('首页快捷入口位于双榜与推荐服务之间，四项入口完整渲染无溢出', (tester) async {
    final state = ClubState();
    await pumpHome(tester, state: state);

    final rowFinder = find.byKey(const Key('home-quick-entry-row'));
    final tagBarFinder = find.byKey(const Key('home-service-type-tag-bar'));
    final dualRowFinder = find.byKey(const Key('home-ranking-dual-row'));
    final servicesTitleFinder = find.text('推荐服务');

    expect(rowFinder, findsOneWidget);
    expect(tagBarFinder, findsOneWidget);
    expect(find.byKey(const Key('home-quick-entry-beauty')), findsOneWidget);
    expect(find.byKey(const Key('home-quick-entry-tech')), findsOneWidget);
    expect(find.byKey(const Key('home-quick-entry-supply')), findsOneWidget);
    expect(find.byKey(const Key('home-quick-entry-custom')), findsOneWidget);
    expect(find.text('颜值'), findsOneWidget);
    expect(find.text('技术'), findsOneWidget);
    expect(find.text('物资'), findsOneWidget);
    expect(find.text('定制'), findsOneWidget);
    expect(find.text('服务类型'), findsOneWidget);
    expect(find.byKey(const ValueKey('home-service-tag-')), findsOneWidget);

    final dualRect = tester.getRect(dualRowFinder);
    final rowRect = tester.getRect(rowFinder);
    final tagBarRect = tester.getRect(tagBarFinder);
    final titleRect = tester.getRect(servicesTitleFinder);

    expect(rowRect.top, greaterThanOrEqualTo(dualRect.bottom));
    expect(tagBarRect.top, greaterThanOrEqualTo(rowRect.bottom));
    expect(titleRect.top, greaterThanOrEqualTo(tagBarRect.bottom));
    expect(tester.takeException(), isNull);
  });

  testWidgets('点击颜值跳转找陪玩-陪玩，点击定制跳转找陪玩-客服', (tester) async {
    final state = ClubState();
    await pumpHome(tester, state: state);

    await tester.tap(find.byKey(const Key('home-quick-entry-beauty')));
    await tester.pumpAndSettle();
    expect(find.byType(CompanionsScreen), findsOneWidget);

    await tester.tap(find.byKey(const Key('tab-home')));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('home-quick-entry-custom')));
    await tester.pumpAndSettle();
    expect(find.byType(SupportScreen), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('点击技术或物资跳转找陪玩-服务并自动匹配对应服务类型', (tester) async {
    final state = _CustomServicesClubState([
      buildService(id: 'svc-tech', name: '三角洲技术护航车队', category: '技术护航'),
      buildService(id: 'svc-supply', name: '绝密撤离物资专车', category: '物资代肝'),
    ]);
    await pumpHome(tester, state: state);

    // 1. 点击「技术」→ 自动选中「技术护航」，仅展示技术护航服务
    await tester.tap(find.byKey(const Key('home-quick-entry-tech')));
    await tester.pumpAndSettle();

    expect(find.byType(ServicesScreen), findsOneWidget);
    expect(find.text('共匹配到 1 个在售服务'), findsOneWidget);
    expect(find.text('三角洲技术护航车队'), findsOneWidget);
    expect(find.text('绝密撤离物资专车'), findsNothing);

    // 2. 返回首页再点击「物资」→ 自动选中「物资代肝」，仅展示物资服务
    await tester.tap(find.byKey(const Key('tab-home')));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('home-quick-entry-supply')));
    await tester.pumpAndSettle();

    expect(find.byType(ServicesScreen), findsOneWidget);
    expect(find.text('共匹配到 1 个在售服务'), findsOneWidget);
    expect(find.text('绝密撤离物资专车'), findsOneWidget);
    expect(find.text('三角洲技术护航车队'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('点击服务类型文字 Tag 跳转找陪玩-服务并选中对应服务类型', (tester) async {
    final state = _CustomServicesClubState([
      buildService(id: 'svc-tech', name: '三角洲技术护航车队', category: '技术护航'),
      buildService(id: 'svc-supply', name: '绝密撤离物资专车', category: '物资代肝'),
    ]);
    await pumpHome(tester, state: state);

    // 点击「技术护航」文字 Tag → 自动选中「技术护航」
    await tester.tap(find.byKey(const ValueKey('home-service-tag-技术护航')));
    await tester.pumpAndSettle();

    expect(find.byType(ServicesScreen), findsOneWidget);
    expect(find.text('共匹配到 1 个在售服务'), findsOneWidget);
    expect(find.text('三角洲技术护航车队'), findsOneWidget);
    expect(find.text('绝密撤离物资专车'), findsNothing);

    // 返回首页再点击「全部」文字 Tag → 展示全部服务
    await tester.tap(find.byKey(const Key('tab-home')));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const ValueKey('home-service-tag-')));
    await tester.pumpAndSettle();

    expect(find.byType(ServicesScreen), findsOneWidget);
    expect(find.text('共匹配到 2 个在售服务'), findsOneWidget);
    expect(find.text('三角洲技术护航车队'), findsOneWidget);
    expect(find.text('绝密撤离物资专车'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('首页各模块在常规与高屏手机下均匀协调铺满，无底部大块留白，小屏自动降级滚动无溢出', (tester) async {
    for (final size in const [Size(390, 844), Size(412, 915)]) {
      final state = ClubState();
      await pumpHome(tester, state: state, size: size);

      final bannerRect = tester.getRect(
        find.byKey(const Key('home-promo-banner-module')),
      );
      final dualRect = tester.getRect(
        find.byKey(const Key('home-ranking-dual-row')),
      );
      final quickRect = tester.getRect(
        find.byKey(const Key('home-quick-entry-row')),
      );
      final tagRect = tester.getRect(
        find.byKey(const Key('home-service-type-tag-bar')),
      );
      final recommendRect = tester.getRect(
        find.byKey(const Key('home-recommend-section')),
      );
      final carouselRect = tester.getRect(
        find.byKey(const Key('home-service-carousel')),
      );
      final supportRect = tester.getRect(
        find.byKey(const Key('home-support-entry-card')),
      );

      final gap1 = dualRect.top - bannerRect.bottom;
      final gap2 = quickRect.top - dualRect.bottom;
      final gap3 = tagRect.top - quickRect.bottom;
      final gap4 = recommendRect.top - tagRect.bottom;
      final bottomGap = supportRect.top - carouselRect.bottom;

      expect(gap1, greaterThanOrEqualTo(9.0));
      expect((gap1 - gap2).abs(), lessThanOrEqualTo(1.5));
      expect((gap2 - gap3).abs(), lessThanOrEqualTo(1.5));
      expect((gap3 - gap4).abs(), lessThanOrEqualTo(1.5));
      expect(bottomGap, inInclusiveRange(8.0, 26.0));
      expect(tester.takeException(), isNull);
    }

    // 小屏（375x667）自动降级为可滚动布局且无溢出
    final smallState = ClubState();
    await pumpHome(tester, state: smallState, size: const Size(375, 667));
    expect(find.byKey(const PageStorageKey('home-scroll')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
