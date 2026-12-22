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
    FakeViewPadding viewPadding = FakeViewPadding.zero,
    double textScale = 1.0,
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    tester.view.padding = viewPadding;
    tester.view.viewPadding = viewPadding;
    tester.platformDispatcher.textScaleFactorTestValue = textScale;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPadding);
    addTearDown(tester.view.resetViewPadding);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);

    await tester.pumpWidget(OriginClubApp(key: UniqueKey(), state: state));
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

  testWidgets('首页首屏在全尺寸真实竖屏手机（含系统安全区与放大字号）下均完整一屏铺满、不产生内部纵向滚动', (tester) async {
    final devices =
        <
          ({
            String label,
            Size size,
            FakeViewPadding padding,
            double textScale,
            bool checkSpaciousGaps,
          })
        >[
          (
            label: 'Android 16:9 (360x640)',
            size: const Size(360, 640),
            padding: const FakeViewPadding(top: 24),
            textScale: 1.0,
            checkSpaciousGaps: false,
          ),
          (
            label: 'iPhone SE (375x667)',
            size: const Size(375, 667),
            padding: const FakeViewPadding(top: 20),
            textScale: 1.0,
            checkSpaciousGaps: false,
          ),
          (
            label: '窄屏手机 (320x740)',
            size: const Size(320, 740),
            padding: const FakeViewPadding(top: 24),
            textScale: 1.0,
            checkSpaciousGaps: false,
          ),
          (
            label: 'Android 19.5:9 (360x780)',
            size: const Size(360, 780),
            padding: const FakeViewPadding(top: 32, bottom: 24),
            textScale: 1.0,
            checkSpaciousGaps: false,
          ),
          (
            label: 'Android 三键导航 (360x800)',
            size: const Size(360, 800),
            padding: const FakeViewPadding(top: 32, bottom: 48),
            textScale: 1.0,
            checkSpaciousGaps: false,
          ),
          (
            label: 'iPhone X / 12 mini (375x812)',
            size: const Size(375, 812),
            padding: const FakeViewPadding(top: 47, bottom: 34),
            textScale: 1.0,
            checkSpaciousGaps: false,
          ),
          (
            label: 'iPhone 13 / 14 (390x844)',
            size: const Size(390, 844),
            padding: const FakeViewPadding(top: 47, bottom: 34),
            textScale: 1.0,
            checkSpaciousGaps: true,
          ),
          (
            label: 'iPhone 15 / 16 (393x852)',
            size: const Size(393, 852),
            padding: const FakeViewPadding(top: 59, bottom: 34),
            textScale: 1.0,
            checkSpaciousGaps: true,
          ),
          (
            label: 'iPhone 14 放大字号 1.2x (390x844)',
            size: const Size(390, 844),
            padding: const FakeViewPadding(top: 47, bottom: 34),
            textScale: 1.2,
            checkSpaciousGaps: false,
          ),
          (
            label: 'iPhone 15 Pro Max (430x932)',
            size: const Size(430, 932),
            padding: const FakeViewPadding(top: 59, bottom: 34),
            textScale: 1.0,
            checkSpaciousGaps: true,
          ),
          (
            label: 'Pixel / 高屏测试视口 (390x844 无安全区)',
            size: const Size(390, 844),
            padding: FakeViewPadding.zero,
            textScale: 1.0,
            checkSpaciousGaps: true,
          ),
          (
            label: 'Android 高屏 (412x915 无安全区)',
            size: const Size(412, 915),
            padding: FakeViewPadding.zero,
            textScale: 1.0,
            checkSpaciousGaps: true,
          ),
        ];

    for (final device in devices) {
      final state = ClubState();
      await pumpHome(
        tester,
        state: state,
        size: device.size,
        viewPadding: device.padding,
        textScale: device.textScale,
      );

      // 不应降级为内部纵向滚动容器
      expect(
        find.byKey(const PageStorageKey('home-scroll')),
        findsNothing,
        reason: '${device.label} 首屏应完整铺满，不应出现内部纵向滚动',
      );
      final verticalScrollablesInPrimary = tester
          .widgetList<Scrollable>(
            find.descendant(
              of: find.byKey(const Key('home-primary-screen')),
              matching: find.byType(Scrollable),
            ),
          )
          .where((s) => s.axis == Axis.vertical)
          .toList();
      expect(
        verticalScrollablesInPrimary,
        isEmpty,
        reason: '${device.label} 首屏内不应存在纵向 Scrollable 拦截上滑手势',
      );

      final primaryRect = tester.getRect(
        find.byKey(const Key('home-primary-screen')),
      );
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

      expect(bannerRect.top, greaterThanOrEqualTo(primaryRect.top));
      expect(
        (primaryRect.bottom - supportRect.bottom).abs(),
        lessThanOrEqualTo(1.0),
        reason: '${device.label} 底部客服栏应紧贴首屏底边',
      );
      expect(gap1, greaterThanOrEqualTo(4.0), reason: device.label);
      expect((gap1 - gap2).abs(), lessThanOrEqualTo(1.5), reason: device.label);
      expect((gap2 - gap3).abs(), lessThanOrEqualTo(1.5), reason: device.label);
      expect((gap3 - gap4).abs(), lessThanOrEqualTo(1.5), reason: device.label);
      expect(
        bottomGap,
        inInclusiveRange(3.5, 26.0),
        reason: '${device.label} 底部间距异常: $bottomGap',
      );
      if (device.checkSpaciousGaps) {
        expect(gap1, greaterThanOrEqualTo(8.5), reason: device.label);
        expect(bottomGap, inInclusiveRange(8.0, 26.0), reason: device.label);
      }
      expect(tester.takeException(), isNull, reason: device.label);
    }

    // 极端超矮分屏/横屏（390x480）才兜底滚动且无布局溢出
    final tinyState = ClubState();
    await pumpHome(tester, state: tinyState, size: const Size(390, 480));
    expect(find.byKey(const PageStorageKey('home-scroll')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('真实手机首屏在任意区域向上滑动都直接切换至心愿匹配，不先滚动首屏', (tester) async {
    const viewports = <({String label, Size size, FakeViewPadding padding})>[
      (
        label: 'iPhone 13 / 14 (390x844)',
        size: Size(390, 844),
        padding: FakeViewPadding(top: 47, bottom: 34),
      ),
      (
        label: 'iPhone SE (375x667)',
        size: Size(375, 667),
        padding: FakeViewPadding(top: 20),
      ),
    ];

    const dragTargets = <Key>[
      Key('home-promo-banner-module'),
      Key('home-quick-entry-tech'),
      Key('home-service-type-tag-bar'),
      Key('home-service-carousel-stage'),
      Key('home-support-entry-card'),
    ];

    for (final vp in viewports) {
      for (final targetKey in dragTargets) {
        final state = ClubState();
        await pumpHome(
          tester,
          state: state,
          size: vp.size,
          viewPadding: vp.padding,
        );

        expect(find.byKey(const PageStorageKey('home-scroll')), findsNothing);
        expect(
          find.byKey(const Key('home-companion-gacha-module')),
          findsNothing,
        );

        await tester.fling(
          find.byKey(targetKey),
          const Offset(0, -140),
          750,
        );
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 650));

        expect(
          find.byKey(const Key('home-companion-gacha-module')),
          findsOneWidget,
          reason: '${vp.label} 在 $targetKey 上滑应直接进入心愿匹配',
        );
        expect(tester.takeException(), isNull);
      }
    }
  });
}
