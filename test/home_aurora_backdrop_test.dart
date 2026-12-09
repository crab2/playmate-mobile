import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:origin_club/main.dart';
import 'package:origin_club/screens/home_screen.dart';
import 'package:origin_club/widgets/backdrop/game_backdrop_motion.dart';
import 'package:origin_club/widgets/backdrop/game_backdrop_painter.dart';
import 'package:origin_club/widgets/gacha/companion_gacha_models.dart';

void main() {
  GameBackdropPainter homePainterOf(WidgetTester tester) {
    final finder = find.descendant(
      of: find.byType(HomeScreen),
      matching: find.byWidgetPredicate(
        (w) => w is CustomPaint && w.painter is GameBackdropPainter,
      ),
    );
    expect(finder, findsOneWidget);
    return tester.widget<CustomPaint>(finder).painter! as GameBackdropPainter;
  }

  Future<void> pumpHomeFrames(
    WidgetTester tester, {
    Duration total = const Duration(milliseconds: 650),
    Duration step = const Duration(milliseconds: 100),
  }) async {
    var elapsed = Duration.zero;
    while (elapsed < total) {
      await tester.pump(step);
      elapsed += step;
    }
  }

  testWidgets('精选大厅保持原方案可收敛，切入心愿匹配后启动流光，离屏或返回大厅自动暂停', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const OriginClubApp());
    // 精选大厅保持原有黑洞点阵方案，不启动持续流光动画，pumpAndSettle 直接收敛。
    await tester.pumpAndSettle();

    final painter = homePainterOf(tester);
    expect(painter.scene, BackdropScene.home);
    expect(painter.motion.effectiveHomeMorph, closeTo(0.0, 0.01));
    final hallPhase = painter.motion.ambientPhase;
    await tester.pump(const Duration(seconds: 2));
    expect(painter.motion.ambientPhase, closeTo(hallPhase, 0.0001));

    // 切入心愿匹配后，流光持续平滑推进相位。
    await tester.tap(find.byKey(const Key('home-screen-tab-1')));
    await tester.pump();
    await pumpHomeFrames(tester, total: const Duration(milliseconds: 650));
    expect(painter.motion.effectiveHomeMorph, closeTo(1.0, 0.01));

    final wishPhase0 = painter.motion.ambientPhase;
    await tester.pump(const Duration(milliseconds: 1600));
    final wishPhase1 = painter.motion.ambientPhase;
    expect(wishPhase1, isNot(closeTo(wishPhase0, 0.02)));

    // 切换到其他 Tab 时心愿流光自动停表省电，支持 pumpAndSettle。
    await tester.tap(find.byKey(const Key('tab-find')));
    await tester.pumpAndSettle();
    final pausedPhase = painter.motion.ambientPhase;
    await tester.pump(const Duration(seconds: 3));
    expect(painter.motion.ambientPhase, closeTo(pausedPhase, 0.0001));

    // 切回首页（仍停留在心愿匹配）后从原相位无缝续播。
    await tester.tap(find.byKey(const Key('tab-home')));
    await tester.pump();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 1600));
    expect(painter.motion.ambientPhase, isNot(closeTo(pausedPhase, 0.02)));

    // 返回精选大厅后，心愿流光平滑退出并停止动画，pumpAndSettle 可收敛。
    await tester.tap(find.byKey(const Key('home-screen-tab-0')));
    await tester.pumpAndSettle();
    expect(painter.motion.effectiveHomeMorph, closeTo(0.0, 0.01));
    expect(tester.takeException(), isNull);
  });

  testWidgets('心愿匹配切词、3D 轮播与重新匹配动态驱动星愿流光色板、公转与柔光光涌', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const OriginClubApp());
    await tester.pumpAndSettle();

    final painter = homePainterOf(tester);

    // 1. 切换至心愿匹配：检查过渡期溶合 morph 与落位 morph = 1.0
    await tester.tap(find.byKey(const Key('home-screen-tab-1')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 240));
    expect(painter.motion.effectiveHomeMorph, greaterThan(0.15));
    expect(painter.motion.effectiveHomeMorph, lessThan(0.95));

    await pumpHomeFrames(tester, total: const Duration(milliseconds: 600));
    expect(painter.motion.effectiveHomeMorph, closeTo(1.0, 0.01));

    final defaultPrompt = CompanionGachaCatalog.prompts.first;
    expect(painter.motion.wishPrimaryColor, defaultPrompt.accentColor);

    // 2. 点击第 2 个心愿词（萌新导师）：光谱色板平滑切换到薄荷青并触发柔光呼吸
    final secondPrompt = CompanionGachaCatalog.prompts[1];
    await tester.tap(find.byKey(const Key('gacha-prompt-chip-1')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 260));
    expect(painter.motion.wishBloom, greaterThan(0.2));

    await pumpHomeFrames(tester, total: const Duration(milliseconds: 900));
    expect(painter.motion.wishPrimaryColor, secondPrompt.accentColor);
    expect(painter.motion.wishSecondaryColor, secondPrompt.secondaryColor);
    expect(painter.motion.wishBloom, closeTo(0.0, 0.02));

    // 3. 左右拖拽 3D 人像轮播，星愿光环随卡片同步公转偏转
    await tester.drag(
      find.byKey(const Key('gacha-card-carousel-gesture')),
      const Offset(-130, 0),
    );
    await tester.pump(const Duration(milliseconds: 120));
    expect(painter.motion.carouselDrift.abs(), greaterThan(0.05));

    // 4. 点击重新匹配再次触发柔和光涌且无异常
    await tester.tap(find.byKey(const Key('gacha-redraw-button')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 220));
    expect(painter.motion.wishBloom, greaterThan(0.2));
    await pumpHomeFrames(tester, total: const Duration(milliseconds: 900));
    expect(tester.takeException(), isNull);
  });

  testWidgets('开启系统减少动态效果时心愿匹配流光保持静态且支持 pumpAndSettle', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      const MediaQuery(
        data: MediaQueryData(disableAnimations: true),
        child: OriginClubApp(),
      ),
    );
    await tester.pumpAndSettle();

    final painter = homePainterOf(tester);
    await tester.tap(find.byKey(const Key('home-screen-tab-1')));
    await tester.pumpAndSettle();
    expect(painter.motion.effectiveHomeMorph, closeTo(1.0, 0.01));

    final restPhase = painter.motion.ambientPhase;
    await tester.pump(const Duration(seconds: 3));
    expect(painter.motion.ambientPhase, closeTo(restPhase, 0.0001));
    expect(tester.takeException(), isNull);
  });
}
