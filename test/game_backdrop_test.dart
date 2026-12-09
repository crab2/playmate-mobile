import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:origin_club/main.dart';
import 'package:origin_club/screens/find_playmate_screen.dart';
import 'package:origin_club/screens/home_screen.dart';
import 'package:origin_club/screens/orders_screen.dart';
import 'package:origin_club/screens/profile_screen.dart';
import 'package:origin_club/widgets/backdrop/backdrop_gyro_service.dart';
import 'package:origin_club/widgets/backdrop/game_backdrop_motion.dart';
import 'package:origin_club/widgets/backdrop/game_backdrop_painter.dart';
import 'package:origin_club/widgets/game_backdrop.dart';

void main() {
  GameBackdropPainter painterFor(WidgetTester tester, Type screenType) {
    final paintFinder = find.descendant(
      of: find.byType(screenType),
      matching: find.byWidgetPredicate(
        (w) => w is CustomPaint && w.painter is GameBackdropPainter,
      ),
    );
    expect(paintFinder, findsOneWidget);
    return tester.widget<CustomPaint>(paintFinder).painter!
        as GameBackdropPainter;
  }

  test('GameBackdropMotion 视差偏移在长距离滚动下保持受控', () {
    final motion = GameBackdropMotion();
    addTearDown(motion.dispose);

    expect(motion.parallaxShift(), Offset.zero);

    motion.addScrollDelta(vertical: 5000, horizontal: 1200);
    final shift = motion.parallaxShift(maxY: 24, maxX: 16);
    expect(shift.dy.abs(), lessThanOrEqualTo(30));
    expect(shift.dx.abs(), lessThanOrEqualTo(18));

    motion.setPointerNormalized(const Offset(0.6, -0.6));
    motion.setImpulse(strength: 0.9, phase: 0.4);
    expect(
      motion.localGlowBoost(const Offset(312, 168), const Size(390, 844)),
      greaterThan(0),
    );

    motion.setImpulse(strength: 0, phase: 1);
    expect(
      motion.localGlowBoost(const Offset(312, 168), const Size(390, 844)),
      0,
    );
  });

  testWidgets('首页、找陪玩、订单、我的四个模块分别渲染对应矢量游戏背景且响应操作', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const OriginClubApp());
    await tester.pumpAndSettle();

    // 1. 首页矢量背景 & 双屏切换弱响应
    final homePainter = painterFor(tester, HomeScreen);
    expect(homePainter.scene, BackdropScene.home);
    expect(homePainter.motion.phaseProgress, closeTo(0.0, 0.01));

    // 点击/切换至首页次屏触发背景 phaseProgress 与脉冲响应
    await tester.tap(find.byKey(const Key('home-screen-tab-1')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 160));
    expect(homePainter.motion.impulse, greaterThan(0));
    expect(homePainter.motion.phaseProgress, greaterThan(0));
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pump();
    expect(homePainter.motion.impulse, 0);
    expect(homePainter.motion.phaseProgress, closeTo(1.0, 0.01));

    // 2. 找陪玩统一背景（子频道不重复叠加背景）& 频道切换响应
    await tester.tap(find.byKey(const Key('tab-find')));
    await tester.pumpAndSettle();

    expect(
      find.descendant(
        of: find.byType(FindPlaymateScreen),
        matching: find.byType(GameVectorBackdrop),
      ),
      findsOneWidget,
    );
    final findPainter = painterFor(tester, FindPlaymateScreen);
    expect(findPainter.scene, BackdropScene.find);
    expect(findPainter.motion.channelProgress, closeTo(1.0, 0.01));

    await tester.tap(find.byKey(const Key('find-companions')));
    await tester.pumpAndSettle();
    expect(findPainter.motion.channelProgress, closeTo(2.0, 0.01));

    await tester.tap(find.byKey(const Key('find-support')));
    await tester.pumpAndSettle();
    expect(findPainter.motion.channelProgress, closeTo(0.0, 0.01));

    // 3. 订单背景 & 状态筛选弱响应
    await tester.tap(find.byKey(const Key('tab-orders')));
    await tester.pumpAndSettle();

    final ordersPainter = painterFor(tester, OrdersScreen);
    expect(ordersPainter.scene, BackdropScene.orders);
    expect(ordersPainter.motion.phaseProgress, closeTo(0.0, 0.01));

    await tester.tap(find.byKey(const Key('order-filter-completed')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 180));
    expect(ordersPainter.motion.phaseProgress, greaterThan(0));
    await tester.pumpAndSettle();
    expect(ordersPainter.motion.phaseProgress, closeTo(3.0, 0.01));

    // 4. 我的背景 & 滚动弱响应
    await tester.tap(find.byKey(const Key('tab-profile')));
    await tester.pumpAndSettle();

    final profilePainter = painterFor(tester, ProfileScreen);
    expect(profilePainter.scene, BackdropScene.profile);

    await tester.drag(
      find.byKey(const PageStorageKey('profile-scroll')),
      const Offset(0, -140),
    );
    await tester.pumpAndSettle();
    expect(profilePainter.motion.verticalScroll, greaterThan(0));
    expect(tester.takeException(), isNull);
  });

  testWidgets('开启减弱动态效果时背景保持静态且交互正常', (tester) async {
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

    final homePainter = painterFor(tester, HomeScreen);
    await tester.tapAt(tester.getCenter(find.text('推荐服务')));
    await tester.pump(const Duration(milliseconds: 120));
    expect(homePainter.motion.impulse, 0);

    await tester.tap(find.byKey(const Key('tab-orders')));
    await tester.pumpAndSettle();
    final ordersPainter = painterFor(tester, OrdersScreen);
    await tester.tap(find.byKey(const Key('order-filter-active')));
    await tester.pump();
    expect(ordersPainter.motion.phaseProgress, closeTo(2.0, 0.01));

    BackdropGyroService.instance.debugEmitSample(
      const BackdropGyroSample(
        tiltX: 0.75,
        tiltY: -0.45,
        rateX: 0.6,
        rateY: -0.4,
      ),
    );
    await tester.pump(const Duration(milliseconds: 120));
    expect(ordersPainter.motion.gyroTilt, Offset.zero);
    expect(ordersPainter.motion.waveEnergy, 0);
    expect(tester.takeException(), isNull);
  });

  testWidgets('陀螺仪倾斜驱动当前激活页面波浪运动，并在静止后平滑衰减', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const OriginClubApp());
    await tester.pumpAndSettle();

    final homePainter = painterFor(tester, HomeScreen);
    expect(homePainter.motion.gyroTilt, Offset.zero);
    expect(homePainter.motion.waveEnergy, 0);

    // 模拟手机陀螺仪倾斜与角速度输入
    BackdropGyroService.instance.debugEmitSample(
      const BackdropGyroSample(
        tiltX: 0.65,
        tiltY: -0.40,
        rateX: 0.55,
        rateY: -0.35,
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 140));

    expect(homePainter.motion.gyroTilt.dx, greaterThan(0.15));
    expect(homePainter.motion.gyroTilt.dy, lessThan(-0.08));
    expect(homePainter.motion.wavePhase, greaterThan(0));
    expect(homePainter.motion.waveEnergy, greaterThan(0));

    // 陀螺仪静止后，惯性波浪平滑衰减并完全停止（不阻塞 pumpAndSettle）
    await tester.pumpAndSettle();
    expect(homePainter.motion.waveEnergy, closeTo(0.0, 0.02));
    expect(tester.takeException(), isNull);
  });
}
