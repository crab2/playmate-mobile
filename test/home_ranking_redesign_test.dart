import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:origin_club/core/app_state.dart';
import 'package:origin_club/core/models.dart';
import 'package:origin_club/main.dart';

void main() {
  Future<void> settleHome(
    WidgetTester tester, {
    Duration total = const Duration(milliseconds: 1100),
  }) async {
    await tester.pump();
    const step = Duration(milliseconds: 100);
    var elapsed = Duration.zero;
    while (elapsed < total) {
      await tester.pump(step);
      elapsed += step;
    }
  }

  Future<void> pumpApp(
    WidgetTester tester, {
    ClubState? state,
    Size size = const Size(390, 844),
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(OriginClubApp(state: state));
    await tester.pumpAndSettle();
  }

  testWidgets('首页首屏载入仅中间区域平滑上移停留 1 秒并在底部显示「上滑心愿匹配」，顶部栏固定，次屏移除「下滑返回」HUD', (
    tester,
  ) async {
    final state = ClubState()
      ..banners = const [
        HomeBanner(
          id: 'zone-1',
          imageUrl: '',
          tag: '专区',
          title: '旧陪玩专区跳转',
          content: '不应再展示',
          jumpType: 'SERVICE_LIST',
          targetTags: ['陪玩'],
        ),
        HomeBanner(
          id: 'zone-2',
          imageUrl: '',
          tag: '专区',
          title: '旧护航专区跳转',
          content: '不应再展示',
          jumpType: 'SERVICE_DETAIL',
          targetId: 'svc-1',
        ),
      ];

    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(OriginClubApp(state: state));
    final initialBrandTop = tester.getTopLeft(find.text('起源电竞')).dy;
    final initialTabTop = tester
        .getTopLeft(find.byKey(const Key('home-screen-tab-0')))
        .dy;
    final initialBannerTop = tester
        .getTopLeft(find.byKey(const Key('home-promo-banner-module')))
        .dy;
    final initialSupportTop = tester
        .getTopLeft(find.byKey(const Key('home-support-entry-card')))
        .dy;

    await tester.pump();
    await tester.pump(const Duration(milliseconds: 360));

    // 1) 载入首屏后顶部栏不动，仅中间区域平滑上移并在底部留白区显示新设计的「上滑心愿匹配」HUD
    expect(find.byKey(const Key('home-swipe-hud-up')), findsOneWidget);
    expect(find.byKey(const Key('home-swipe-hud-pill')), findsOneWidget);
    expect(find.text('上滑心愿匹配'), findsOneWidget);
    expect(find.text('上滑切换'), findsNothing);
    expect(find.byKey(const Key('home-swipe-to-gacha')), findsNothing);
    expect(find.text('盲盒抽卡'), findsNothing);

    final liftedBrandDelta =
        initialBrandTop - tester.getTopLeft(find.text('起源电竞')).dy;
    final liftedTabDelta =
        initialTabTop -
        tester.getTopLeft(find.byKey(const Key('home-screen-tab-0'))).dy;
    final liftedBannerDelta =
        initialBannerTop -
        tester
            .getTopLeft(find.byKey(const Key('home-promo-banner-module')))
            .dy;
    final liftedSupportDelta =
        initialSupportTop -
        tester
            .getTopLeft(find.byKey(const Key('home-support-entry-card')))
            .dy;

    expect(liftedBrandDelta.abs(), lessThan(0.01));
    expect(liftedTabDelta.abs(), lessThan(0.01));
    expect(liftedBannerDelta, closeTo(36.0, 0.2));
    expect(liftedSupportDelta, closeTo(36.0, 0.2));

    // 重新设计的「上滑心愿匹配」胶囊位于上移后的底部客服卡片下方，不互相遮挡
    final liftedSupportRect = tester.getRect(
      find.byKey(const Key('home-support-entry-card')),
    );
    final hudPillRect = tester.getRect(
      find.byKey(const Key('home-swipe-hud-pill')),
    );
    expect(hudPillRect.top, greaterThanOrEqualTo(liftedSupportRect.bottom));

    // 2) 中间区域稳定停留在上移位置约 1 秒（不弹跳两次）
    for (final stepMs in const [480, 460]) {
      await tester.pump(Duration(milliseconds: stepMs));
      expect(
        (tester.getTopLeft(find.text('起源电竞')).dy - initialBrandTop).abs(),
        lessThan(0.01),
      );
      expect(
        initialBannerTop -
            tester
                .getTopLeft(find.byKey(const Key('home-promo-banner-module')))
                .dy,
        closeTo(36.0, 0.05),
      );
      expect(find.text('上滑心愿匹配'), findsOneWidget);
    }

    await tester.pumpAndSettle();
    expect(find.byKey(const Key('home-swipe-hud-up')), findsNothing);
    expect(
      (tester.getTopLeft(find.text('起源电竞')).dy - initialBrandTop).abs(),
      lessThan(0.01),
    );
    expect(
      (tester
                  .getTopLeft(
                    find.byKey(const Key('home-support-entry-card')),
                  )
                  .dy -
              initialSupportTop)
          .abs(),
      lessThan(0.01),
    );

    // 1. 首屏（A 屏）按方案 B 排布：Banner → 异形双榜 → 推荐服务层叠轮播 → 底部找陪玩客服入口
    final bannerFinder = find.byKey(const Key('home-promo-banner-module'));
    final aceFinder = find.byKey(const Key('home-ace-ranking-module'));
    final tycoonFinder = find.byKey(const Key('home-tycoon-ranking-module'));
    final servicesTitleFinder = find.text('推荐服务');
    final serviceCarouselFinder = find.byKey(
      const Key('home-service-carousel'),
    );
    final supportEntryFinder = find.byKey(const Key('home-support-entry-card'));

    expect(bannerFinder, findsOneWidget);
    expect(aceFinder, findsOneWidget);
    expect(tycoonFinder, findsOneWidget);
    expect(servicesTitleFinder, findsOneWidget);
    expect(serviceCarouselFinder, findsOneWidget);
    expect(supportEntryFinder, findsOneWidget);

    expect(find.text('今晚开黑'), findsNothing);
    expect(find.byKey(const Key('home-join-team')), findsNothing);
    expect(find.text('旧陪玩专区跳转'), findsNothing);
    expect(find.text('旧护航专区跳转'), findsNothing);

    expect(find.text('打手排行'), findsWidgets);
    expect(find.text('土豪榜'), findsWidgets);
    expect(find.text('夜阑听雨'), findsOneWidget);
    expect(find.text('星河霸主'), findsOneWidget);
    expect(find.text('墨染青衫'), findsOneWidget);
    expect(find.text('找陪玩 · 专属客服'), findsOneWidget);
    expect(find.text('在线接待'), findsOneWidget);

    // 次屏心愿匹配模块在首屏未激活（Offstage 隐藏）
    expect(find.byKey(const Key('home-companion-gacha-module')), findsNothing);

    final primaryRect = tester.getRect(
      find.byKey(const Key('home-primary-screen')),
    );
    final bannerRect = tester.getRect(bannerFinder);
    final aceRect = tester.getRect(aceFinder);
    final tycoonRect = tester.getRect(tycoonFinder);
    final carouselRect = tester.getRect(serviceCarouselFinder);
    final supportRect = tester.getRect(supportEntryFinder);

    // 校验顶部 Banner 使用真实图片底图渲染，不再为纯白单调卡片
    expect(find.byKey(const Key('home-promo-banner-art-0')), findsOneWidget);

    expect(aceRect.top, greaterThanOrEqualTo(bannerRect.bottom));
    expect(aceRect.left, lessThan(tycoonRect.left));
    expect(aceRect.center.dx, lessThan(tycoonRect.center.dx));
    expect(aceRect.right, lessThan(tycoonRect.left));
    expect(tycoonRect.left - aceRect.right, closeTo(10.0, 2.5));
    expect((aceRect.width - tycoonRect.width).abs(), lessThan(1.5));
    // 双榜模块升级为扁平活力色卡（高度 102-122px 且对称对齐）
    expect(aceRect.height, inInclusiveRange(102.0, 122.0));
    expect((aceRect.top - tycoonRect.top).abs(), lessThan(2));
    expect((aceRect.height - tycoonRect.height).abs(), lessThan(2));

    // 顶部三个模块（Banner、打手排行、土豪榜）采用扁平化设计：无投影、无描边
    for (final moduleFinder in [bannerFinder, aceFinder, tycoonFinder]) {
      final containers = tester.widgetList<Container>(
        find.descendant(
          of: moduleFinder,
          matching: find.byType(Container),
          matchRoot: true,
        ),
      );
      for (final container in containers) {
        final decoration = container.decoration;
        if (decoration is BoxDecoration) {
          expect(decoration.boxShadow, isNull);
          expect(decoration.border, isNull);
        }
      }
      final decoratedBoxes = tester.widgetList<DecoratedBox>(
        find.descendant(
          of: moduleFinder,
          matching: find.byType(DecoratedBox),
          matchRoot: true,
        ),
      );
      for (final box in decoratedBoxes) {
        final decoration = box.decoration;
        if (decoration is BoxDecoration) {
          expect(decoration.boxShadow, isNull);
          expect(decoration.border, isNull);
        }
      }
    }

    // 推荐服务位于双榜下方，底部找陪玩客服栏吸附在首页首屏最底端且全宽贴合
    final servicesTitleRect = tester.getRect(servicesTitleFinder);
    expect(carouselRect.top, greaterThan(aceRect.bottom));
    expect(carouselRect.top - servicesTitleRect.bottom, lessThanOrEqualTo(16));
    expect(carouselRect.height, lessThanOrEqualTo(200));
    expect(supportRect.top, greaterThanOrEqualTo(carouselRect.bottom));
    expect((primaryRect.bottom - supportRect.bottom).abs(), lessThanOrEqualTo(1.0));
    expect((primaryRect.width - supportRect.width).abs(), lessThanOrEqualTo(1.0));

    // 2. 上滑手势触发纵向有序划出过渡，进入次屏「心愿匹配」
    final beforeBannerTop = tester.getTopLeft(bannerFinder).dy;
    final beforeCarouselTop = tester.getTopLeft(serviceCarouselFinder).dy;
    final beforeSupportTop = tester.getTopLeft(supportEntryFinder).dy;
    await tester.fling(
      find.byKey(const Key('home-ace-ranking-module')),
      const Offset(0, -180),
      800,
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 170));
    expect(
      find.byKey(const Key('home-explosion-transition-layer')),
      findsNothing,
    );
    // 验证上滑时自上而下依次向上划出（互不挤压重叠）：顶部 Banner 向上位移大于推荐服务，推荐服务大于底部客服入口
    final midBannerUpDelta =
        beforeBannerTop - tester.getTopLeft(bannerFinder).dy;
    final midCarouselUpDelta =
        beforeCarouselTop - tester.getTopLeft(serviceCarouselFinder).dy;
    final midSupportUpDelta =
        beforeSupportTop - tester.getTopLeft(supportEntryFinder).dy;
    expect(midBannerUpDelta, greaterThan(midCarouselUpDelta));
    expect(midCarouselUpDelta, greaterThan(midSupportUpDelta));

    // 等待切屏完成（540ms）后，次屏不再展示「下滑返回」手势 HUD
    await tester.pump(const Duration(milliseconds: 440));
    await tester.pump(const Duration(milliseconds: 360));
    expect(find.byKey(const Key('home-swipe-hud-down')), findsNothing);
    expect(find.text('下滑返回'), findsNothing);
    expect(find.byKey(const Key('home-swipe-hud-up')), findsNothing);
    expect(find.byKey(const Key('home-swipe-to-overview')), findsNothing);

    await settleHome(tester, total: const Duration(milliseconds: 600));
    expect(find.byKey(const Key('home-swipe-hud-down')), findsNothing);
    expect(find.text('下滑返回'), findsNothing);

    final gachaFinder = find.byKey(const Key('home-companion-gacha-module'));
    expect(find.text('心愿匹配'), findsWidgets);
    expect(find.text('盲盒抽卡'), findsNothing);
    expect(find.text('在线队友'), findsNothing);
    expect(gachaFinder, findsOneWidget);

    // 3. 在次屏下滑手势，自下而上依次向下划出返回「精选大厅」首屏
    final beforeBottomBtnTop = tester
        .getTopLeft(find.byKey(const Key('gacha-redraw-button')))
        .dy;
    final beforeTopChipTop = tester
        .getTopLeft(find.byKey(const Key('gacha-prompt-chip-0')))
        .dy;
    await tester.fling(
      find.byKey(const Key('gacha-card-carousel-gesture')),
      const Offset(0, 180),
      800,
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 170));
    expect(
      find.byKey(const Key('home-explosion-transition-layer')),
      findsNothing,
    );
    // 验证下滑时自下而上率先向下划出：底部主按钮向下位移大于顶部心愿条位移
    final midBottomBtnDownDelta =
        tester.getTopLeft(find.byKey(const Key('gacha-redraw-button'))).dy -
        beforeBottomBtnTop;
    final midTopChipDownDelta =
        tester.getTopLeft(find.byKey(const Key('gacha-prompt-chip-0'))).dy -
        beforeTopChipTop;
    expect(midBottomBtnDownDelta, greaterThan(midTopChipDownDelta));

    // 返回首屏后遵循展示频控规则：同一会话已展示并完成上滑后，不再频繁重复弹出 HUD 或上移页面
    await tester.pump(const Duration(milliseconds: 440));
    await tester.pump(const Duration(milliseconds: 360));
    expect(find.byKey(const Key('home-swipe-hud-up')), findsNothing);
    expect(find.text('上滑心愿匹配'), findsNothing);
    expect(
      (tester.getTopLeft(find.text('起源电竞')).dy - initialBrandTop).abs(),
      lessThan(0.01),
    );
    expect(
      (tester
                  .getTopLeft(
                    find.byKey(const Key('home-promo-banner-module')),
                  )
                  .dy -
              initialBannerTop)
          .abs(),
      lessThan(0.01),
    );

    await tester.pumpAndSettle();

    expect(find.byKey(const Key('home-promo-banner-module')), findsOneWidget);
    expect(find.byKey(const Key('home-swipe-hud-up')), findsNothing);
    expect(state.homeSwipeHud.record.mastered, isTrue);
    expect(state.homeSwipeHud.record.showCount, 1);
    expect(tester.takeException(), isNull);
  });

  testWidgets('点击底部浮现的「上滑心愿匹配」胶囊可直接切换至心愿匹配，且掌握后再次冷启动不再频繁展示', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final state = ClubState();
    await tester.pumpWidget(OriginClubApp(state: state));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 420));

    final hudPill = find.byKey(const Key('home-swipe-hud-pill'));
    expect(hudPill, findsOneWidget);
    await tester.tap(hudPill);
    await settleHome(tester, total: const Duration(milliseconds: 700));

    expect(find.byKey(const Key('home-companion-gacha-module')), findsOneWidget);
    expect(find.byKey(const Key('home-swipe-hud-down')), findsNothing);
    expect(find.text('下滑返回'), findsNothing);
    expect(state.homeSwipeHud.record.mastered, isTrue);

    // 切回首屏不再触发引导
    await tester.tap(find.byKey(const Key('home-screen-tab-0')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 800));
    expect(find.byKey(const Key('home-swipe-hud-up')), findsNothing);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('心愿匹配初始化即载入默认心愿与 3 位陪玩，切换心愿支持微震动翻牌、轮换与重新匹配', (
    tester,
  ) async {
    final haptics = <String>[];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (call) async {
          if (call.method == 'HapticFeedback.vibrate') {
            haptics.add('${call.arguments}');
          }
          return null;
        });
    addTearDown(() {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.platform, null);
    });

    await pumpApp(tester);

    // 点击顶部「心愿匹配」标签进入次屏
    await tester.tap(find.byKey(const Key('home-screen-tab-1')));
    await settleHome(tester, total: const Duration(milliseconds: 700));
    haptics.clear();

    // 初始化即已载入默认心愿「美女陪玩」并直接展示 3 位陪玩用户卡片（无冗余状态条）
    expect(find.textContaining('当前心愿：'), findsNothing);
    expect(find.text('美女陪玩'), findsOneWidget);
    expect(find.text('萌新导师'), findsOneWidget);
    expect(find.byKey(const Key('gacha-revealed-card-0')), findsOneWidget);
    expect(find.byKey(const Key('gacha-revealed-card-1')), findsOneWidget);
    expect(find.byKey(const Key('gacha-revealed-card-2')), findsOneWidget);
    expect(find.byKey(const Key('gacha-stage-dot-1')), findsOneWidget);
    expect(find.text('重新匹配'), findsOneWidget);

    // 切换心愿「萌新导师」触发翻牌动画、微震动，并将「萌新导师」置首高亮、轮换其余心愿词
    await tester.tap(find.text('萌新导师'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    await tester.pump(const Duration(milliseconds: 350));
    await settleHome(tester, total: const Duration(milliseconds: 500));

    // 触发了多次递进式微震动交互
    expect(haptics.length, greaterThanOrEqualTo(3));

    // 已选心愿「萌新导师」保持在首位选中，旧心愿「美女陪玩」已轮换出候选列表
    expect(find.text('萌新导师'), findsOneWidget);
    expect(find.text('美女陪玩'), findsNothing);

    // 3 张陪玩卡片保持展示，支持点击底部指示点切换焦点卡
    expect(find.byKey(const Key('gacha-revealed-card-0')), findsOneWidget);
    expect(find.byKey(const Key('gacha-revealed-card-1')), findsOneWidget);
    expect(find.byKey(const Key('gacha-revealed-card-2')), findsOneWidget);
    await tester.tap(find.byKey(const Key('gacha-stage-dot-0')));
    await settleHome(tester, total: const Duration(milliseconds: 500));
    await tester.tap(find.byKey(const Key('gacha-stage-dot-1')));
    await settleHome(tester, total: const Duration(milliseconds: 500));

    // 点击「重新匹配」再次翻牌不报错
    await tester.ensureVisible(find.byKey(const Key('gacha-redraw-button')));
    await tester.tap(find.byKey(const Key('gacha-redraw-button')));
    await settleHome(tester, total: const Duration(milliseconds: 1100));
    expect(find.byKey(const Key('gacha-revealed-card-0')), findsOneWidget);

    // 点击陪玩卡可进入陪玩详情页
    await tester.tap(find.byKey(const Key('gacha-revealed-card-1')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('presale-voice-button')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('点击首页打手排行模块进入独立打手排行页，默认王牌榜且支持切榜与进入陪玩详情', (
    tester,
  ) async {
    await pumpApp(tester);

    final aceModule = find.byKey(const Key('home-ace-ranking-module'));
    await tester.ensureVisible(aceModule);
    // 验证左侧扁平榜单卡右下区域点击精准命中打手排行
    final aceRect = tester.getRect(aceModule);
    await tester.tapAt(Offset(aceRect.right - 8, aceRect.bottom - 10));
    await tester.pumpAndSettle();

    expect(find.text('打手排行'), findsOneWidget);
    expect(find.text('起源 · 王牌榜'), findsOneWidget);
    expect(find.byKey(const Key('ace-board-tab-ace')), findsOneWidget);
    expect(find.byKey(const Key('ace-board-tab-orders')), findsOneWidget);
    expect(find.byKey(const Key('ace-board-tab-rating')), findsOneWidget);
    expect(find.byKey(const Key('ace-podium-rank-1')), findsOneWidget);
    expect(find.byKey(const Key('ace-podium-rank-2')), findsOneWidget);
    expect(find.byKey(const Key('ace-podium-rank-3')), findsOneWidget);

    // 切换至好评榜与月榜
    await tester.tap(find.byKey(const Key('ace-board-tab-rating')));
    await tester.pumpAndSettle();
    expect(find.text('起源 · 好评榜'), findsOneWidget);

    await tester.tap(find.byKey(const Key('ace-period-monthly')));
    await tester.pumpAndSettle();

    // 点击领奖台第 1 名进入陪玩详情页
    await tester.tap(find.byKey(const Key('ace-podium-rank-1')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('presale-voice-button')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('点击首页土豪榜模块进入土豪排行榜详情页，支持切换榜单周期与充值冲榜', (
    tester,
  ) async {
    await pumpApp(tester);

    final tycoonModule = find.byKey(const Key('home-tycoon-ranking-module'));
    await tester.ensureVisible(tycoonModule);
    // 验证右侧扁平榜单卡左上区域点击精准命中土豪榜
    final tycoonRect = tester.getRect(tycoonModule);
    await tester.tapAt(Offset(tycoonRect.left + 8, tycoonRect.top + 10));
    await tester.pumpAndSettle();

    expect(find.text('土豪排行榜'), findsOneWidget);
    expect(find.text('荣耀殿堂 · 土豪榜'), findsOneWidget);
    expect(find.text('黑金荣耀榜 · 总榜'), findsOneWidget);
    expect(find.byKey(const Key('tycoon-podium-rank-1')), findsOneWidget);
    expect(find.byKey(const Key('tycoon-podium-rank-2')), findsOneWidget);
    expect(find.byKey(const Key('tycoon-podium-rank-3')), findsOneWidget);

    // 切换至日榜与周榜
    await tester.tap(find.byKey(const Key('tycoon-period-daily')));
    await tester.pumpAndSettle();
    expect(find.text('黑金荣耀榜 · 日榜'), findsOneWidget);

    await tester.tap(find.byKey(const Key('tycoon-period-weekly')));
    await tester.pumpAndSettle();
    expect(find.text('黑金荣耀榜 · 周榜'), findsOneWidget);

    // 点击底部充值冲榜跳转至钱包详情页
    await tester.tap(find.byKey(const Key('tycoon-boost-button')));
    await tester.pumpAndSettle();
    expect(find.text('钻石详情'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('首页、抽卡交互、打手排行页与土豪榜页在 320px 窄屏与 1280px 宽屏下均无布局溢出', (
    tester,
  ) async {
    for (final size in const [Size(320, 740), Size(1280, 900)]) {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;

      await tester.pumpWidget(OriginClubApp(key: ValueKey(size)));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      // 切换至次屏「心愿匹配」，验证初始已显示 3 张陪玩卡并切换心愿无溢出
      await tester.tap(find.byKey(const Key('home-screen-tab-1')));
      await settleHome(tester, total: const Duration(milliseconds: 700));
      expect(find.byKey(const Key('gacha-revealed-card-0')), findsOneWidget);
      expect(find.byKey(const Key('gacha-revealed-card-1')), findsOneWidget);
      expect(find.byKey(const Key('gacha-revealed-card-2')), findsOneWidget);
      expect(tester.takeException(), isNull);

      final promptChip = find.byKey(const Key('gacha-prompt-chip-1'));
      await tester.ensureVisible(promptChip);
      await tester.tap(promptChip);
      await settleHome(tester, total: const Duration(milliseconds: 1100));
      expect(find.byKey(const Key('gacha-revealed-card-0')), findsOneWidget);
      expect(find.byKey(const Key('gacha-revealed-card-1')), findsOneWidget);
      expect(find.byKey(const Key('gacha-revealed-card-2')), findsOneWidget);
      expect(tester.takeException(), isNull);

      // 返回首屏后再进入打手排行页与土豪榜页
      await tester.tap(find.byKey(const Key('home-screen-tab-0')));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      // 进入打手排行页
      await tester.ensureVisible(
        find.byKey(const Key('home-ace-ranking-module')),
      );
      await tester.tap(find.byKey(const Key('home-ace-ranking-module')));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      await tester.tap(find.byTooltip('返回'));
      await tester.pumpAndSettle();

      // 进入土豪榜页
      await tester.ensureVisible(
        find.byKey(const Key('home-tycoon-ranking-module')),
      );
      await tester.tap(find.byKey(const Key('home-tycoon-ranking-module')));
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);
    }
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
  });

  testWidgets('首页推荐服务层叠轮播支持 4.2 秒自动切换、圆点切换、滑动切换与点击进入详情', (
    tester,
  ) async {
    await pumpApp(tester);

    // 初始第 0 项（Apex 英雄）居中高亮，并渲染 3 个分页圆点
    expect(
      find.byKey(const Key('home-service-card-active-svc-lol-coaching')),
      findsOneWidget,
    );
    expect(find.byKey(const Key('home-service-dot-0')), findsOneWidget);
    expect(find.byKey(const Key('home-service-dot-1')), findsOneWidget);
    expect(find.byKey(const Key('home-service-dot-2')), findsOneWidget);

    // 等待 4.2 秒自动轮播切换至第 1 项（三角洲）
    await tester.pump(const Duration(milliseconds: 4200));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const Key('home-service-card-active-svc-valorant-review')),
      findsOneWidget,
    );

    // 点击第 2 个圆点切换至王者荣耀
    await tester.tap(find.byKey(const Key('home-service-dot-2')));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const Key('home-service-card-active-svc-hok-co-play')),
      findsOneWidget,
    );

    // 在轮播区向左滑，循环切回第 0 项（且不会误切至次屏心愿匹配）
    await tester.fling(
      find.byKey(const Key('home-service-carousel-stage')),
      const Offset(-160, 0),
      700,
    );
    await tester.pumpAndSettle();
    expect(
      find.byKey(const Key('home-service-card-active-svc-lol-coaching')),
      findsOneWidget,
    );
    expect(find.byKey(const Key('home-companion-gacha-module')), findsNothing);

    // 点击当前居中主卡，进入服务详情页
    await tester.tap(
      find.byKey(const Key('home-service-card-active-svc-lol-coaching')),
    );
    await tester.pumpAndSettle();
    expect(find.text('服务详情'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('点击首页底部找陪玩客服入口直接跳转至找陪玩客服接待频道', (
    tester,
  ) async {
    await pumpApp(tester);

    final supportTap = find.byKey(const Key('home-support-entry-tap'));
    expect(supportTap, findsOneWidget);
    await tester.tap(supportTap);
    await tester.pumpAndSettle();

    // 已切换至找陪玩 -> 客服接待大厅
    expect(find.text('客服接待'), findsOneWidget);
    expect(find.text('在线接待席位'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('心愿匹配卡片支持左右循环滑动且切换无卡片光影特效，重新匹配下方提供弱化返回大厅按钮', (
    tester,
  ) async {
    await pumpApp(tester);

    // 切换至心愿匹配页
    await tester.tap(find.byKey(const Key('home-screen-tab-1')));
    await settleHome(tester, total: const Duration(milliseconds: 700));

    final carouselFinder = find.byKey(const Key('gacha-card-carousel-gesture'));
    expect(carouselFinder, findsOneWidget);

    void expectNoCardLightOrShadowEffects() {
      for (var i = 0; i < 3; i++) {
        final cardFinder = find.byKey(Key('gacha-revealed-card-$i'));
        if (cardFinder.evaluate().isEmpty) continue;
        // 卡片内部不应再有扫光 CustomPaint 层
        expect(
          find.descendant(of: cardFinder, matching: find.byType(CustomPaint)),
          findsNothing,
        );
        // 卡片外层 Container 不应叠加外发光或动态阴影 boxShadow
        final containers = tester.widgetList<Container>(
          find.descendant(of: cardFinder, matching: find.byType(Container)),
        );
        for (final container in containers) {
          final decoration = container.decoration;
          if (decoration is BoxDecoration) {
            expect(decoration.boxShadow, isNull);
          }
        }
      }
    }

    int centeredSlotIndex() {
      final stageCenterX = tester.getCenter(carouselFinder).dx;
      var bestIndex = 0;
      var bestDist = double.infinity;
      for (var i = 0; i < 3; i++) {
        final dist =
            (tester.getCenter(find.byKey(Key('gacha-revealed-card-$i'))).dx -
                    stageCenterX)
                .abs();
        if (dist < bestDist) {
          bestDist = dist;
          bestIndex = i;
        }
      }
      return bestIndex;
    }

    // 初始第 1 张卡居中且无卡片光影特效
    expect(centeredSlotIndex(), 1);
    expectNoCardLightOrShadowEffects();

    // 连续左滑 3 次完成完整循环：1 -> 2 -> 0 -> 1，切卡动画中同样无光影/扫光特效且不误返回首屏
    for (final expectedSlot in const [2, 0, 1]) {
      final beforeCenterX = tester
          .getCenter(find.byKey(Key('gacha-revealed-card-$expectedSlot')))
          .dx;
      await tester.fling(carouselFinder, const Offset(-160, 0), 750);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 90));
      final midCenterX = tester
          .getCenter(find.byKey(Key('gacha-revealed-card-$expectedSlot')))
          .dx;
      // 验证滑动过渡动画过程中卡片坐标已发生平滑变化，且无卡片光影特效
      expect((midCenterX - beforeCenterX).abs(), greaterThan(2));
      expectNoCardLightOrShadowEffects();
      await settleHome(tester, total: const Duration(milliseconds: 600));

      expect(centeredSlotIndex(), expectedSlot);
      expectNoCardLightOrShadowEffects();
      expect(find.byKey(const Key('home-companion-gacha-module')), findsOneWidget);
    }

    // 切换心愿触发翻牌刷新，动画中与落位后同样无卡片光影/扫光特效
    await tester.tap(find.byKey(const Key('gacha-prompt-chip-1')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 420));
    expectNoCardLightOrShadowEffects();
    await settleHome(tester, total: const Duration(milliseconds: 800));
    expectNoCardLightOrShadowEffects();

    // 连续右滑 3 次完成逆向循环：1 -> 0 -> 2 -> 1，且右滑卡片不会误返回大厅
    for (final expectedSlot in const [0, 2, 1]) {
      await tester.fling(carouselFinder, const Offset(160, 0), 750);
      await settleHome(tester, total: const Duration(milliseconds: 600));
      expect(centeredSlotIndex(), expectedSlot);
      expectNoCardLightOrShadowEffects();
      expect(find.byKey(const Key('home-companion-gacha-module')), findsOneWidget);
    }

    // 「重新匹配」按钮正下方展示弱化「返回大厅」按钮，点击后返回精选大厅首屏
    final redrawFinder = find.byKey(const Key('gacha-redraw-button'));
    final returnHallFinder = find.byKey(const Key('gacha-return-hall-button'));
    expect(redrawFinder, findsOneWidget);
    expect(returnHallFinder, findsOneWidget);
    expect(find.text('返回大厅'), findsOneWidget);

    final redrawRect = tester.getRect(redrawFinder);
    final returnHallRect = tester.getRect(returnHallFinder);
    expect(returnHallRect.top, greaterThanOrEqualTo(redrawRect.bottom));
    expect(
      (returnHallRect.center.dx - redrawRect.center.dx).abs(),
      lessThan(4),
    );

    await tester.tap(returnHallFinder);
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('home-promo-banner-module')), findsOneWidget);
    expect(find.byKey(const Key('home-companion-gacha-module')), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
