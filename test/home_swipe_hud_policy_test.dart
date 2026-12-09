import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:origin_club/core/app_state.dart';
import 'package:origin_club/features/discovery/home_swipe_hud_policy.dart';
import 'package:origin_club/main.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  group('HomeSwipeHudPolicy 展示频控规则', () {
    test('单次会话仅允许展示 1 次，且切换首页非激活态/次屏时屏蔽展示', () {
      var now = DateTime(2026, 12, 8, 10, 0);
      final policy = HomeSwipeHudPolicy(now: () => now);

      expect(
        policy.shouldAutoShow(
          isHomeActive: false,
          pageIndex: 0,
          disableAnimations: false,
        ),
        isFalse,
      );
      expect(
        policy.shouldAutoShow(
          isHomeActive: true,
          pageIndex: 1,
          disableAnimations: false,
        ),
        isFalse,
      );
      expect(
        policy.shouldAutoShow(
          isHomeActive: true,
          pageIndex: 0,
          disableAnimations: true,
        ),
        isFalse,
      );

      expect(
        policy.shouldAutoShow(
          isHomeActive: true,
          pageIndex: 0,
          disableAnimations: false,
        ),
        isTrue,
      );

      policy.markShown();
      expect(policy.record.showCount, 1);
      expect(policy.shownThisSession, isTrue);

      // 同一会话内即使经过一段时间也不能再次展示
      now = now.add(const Duration(hours: 30));
      expect(
        policy.shouldAutoShow(
          isHomeActive: true,
          pageIndex: 0,
          disableAnimations: false,
        ),
        isFalse,
      );
    });

    test('24 小时冷却期与历史累计上限 3 次跨会话生效', () async {
      var now = DateTime(2026, 12, 8, 10, 0);
      final storage = InMemoryHomeSwipeHudStorage();

      // 第 1 次启动：展示第 1 次
      final session1 = HomeSwipeHudPolicy(storage: storage, now: () => now);
      await session1.load();
      expect(
        session1.shouldAutoShow(
          isHomeActive: true,
          pageIndex: 0,
          disableAnimations: false,
        ),
        isTrue,
      );
      session1.markShown();
      await session1.flush();

      // 3 小时后重新启动：仍在 24 小时冷却期内，不展示
      now = now.add(const Duration(hours: 3));
      final session2 = HomeSwipeHudPolicy(storage: storage, now: () => now);
      await session2.load();
      expect(
        session2.shouldAutoShow(
          isHomeActive: true,
          pageIndex: 0,
          disableAnimations: false,
        ),
        isFalse,
      );

      // 满 24 小时后重新启动：展示第 2 次
      now = now.add(const Duration(hours: 22));
      final session3 = HomeSwipeHudPolicy(storage: storage, now: () => now);
      await session3.load();
      expect(
        session3.shouldAutoShow(
          isHomeActive: true,
          pageIndex: 0,
          disableAnimations: false,
        ),
        isTrue,
      );
      session3.markShown();
      await session3.flush();

      // 再满 25 小时：展示第 3 次（最后一次）
      now = now.add(const Duration(hours: 25));
      final session4 = HomeSwipeHudPolicy(storage: storage, now: () => now);
      await session4.load();
      expect(
        session4.shouldAutoShow(
          isHomeActive: true,
          pageIndex: 0,
          disableAnimations: false,
        ),
        isTrue,
      );
      session4.markShown();
      await session4.flush();

      // 达到累计上限 3 次后，即便过去 72 小时也不再展示
      now = now.add(const Duration(hours: 72));
      final session5 = HomeSwipeHudPolicy(storage: storage, now: () => now);
      await session5.load();
      expect(session5.record.showCount, 3);
      expect(
        session5.shouldAutoShow(
          isHomeActive: true,
          pageIndex: 0,
          disableAnimations: false,
        ),
        isFalse,
      );
    });

    test('通过上滑或点击胶囊进入心愿匹配后立即毕业；通过顶部标签进入两次后亦永久毕业', () async {
      var now = DateTime(2026, 12, 8, 10, 0);

      // 场景 A：仅点顶部标签进入 1 次，本会话立即抑制，跨天需第 2 次才彻底毕业
      final tabStorage = InMemoryHomeSwipeHudStorage();
      final p1 = HomeSwipeHudPolicy(storage: tabStorage, now: () => now);
      await p1.load();
      p1.markWishMatchEntered(viaSwipeOrHud: false);
      await p1.flush();
      expect(p1.record.mastered, isFalse);
      expect(p1.record.wishMatchVisitCount, 1);
      expect(
        p1.shouldAutoShow(
          isHomeActive: true,
          pageIndex: 0,
          disableAnimations: false,
        ),
        isFalse,
      );

      // 跨 2 天再进第 2 次后彻底毕业
      now = now.add(const Duration(days: 2));
      final p2 = HomeSwipeHudPolicy(storage: tabStorage, now: () => now);
      await p2.load();
      expect(
        p2.shouldAutoShow(
          isHomeActive: true,
          pageIndex: 0,
          disableAnimations: false,
        ),
        isTrue,
      );
      p2.markWishMatchEntered(viaSwipeOrHud: false);
      await p2.flush();
      expect(p2.record.mastered, isTrue);

      now = now.add(const Duration(days: 5));
      final p3 = HomeSwipeHudPolicy(storage: tabStorage, now: () => now);
      await p3.load();
      expect(
        p3.shouldAutoShow(
          isHomeActive: true,
          pageIndex: 0,
          disableAnimations: false,
        ),
        isFalse,
      );

      // 场景 B：通过上滑/点击胶囊进入一次即刻永久毕业
      final swipeStorage = InMemoryHomeSwipeHudStorage();
      final s1 = HomeSwipeHudPolicy(storage: swipeStorage, now: () => now);
      await s1.load();
      s1.markWishMatchEntered(viaSwipeOrHud: true);
      await s1.flush();
      expect(s1.record.mastered, isTrue);

      now = now.add(const Duration(days: 10));
      final s2 = HomeSwipeHudPolicy(storage: swipeStorage, now: () => now);
      await s2.load();
      expect(
        s2.shouldAutoShow(
          isHomeActive: true,
          pageIndex: 0,
          disableAnimations: false,
        ),
        isFalse,
      );
    });

    test('SharedPrefsHomeSwipeHudStorage 持久化读写完整保留记录', () async {
      SharedPreferences.setMockInitialValues({});
      var now = DateTime(2026, 12, 8, 12, 30);
      const storage = SharedPrefsHomeSwipeHudStorage();

      final writer = HomeSwipeHudPolicy(storage: storage, now: () => now);
      await writer.load();
      writer.markShown();
      await writer.flush();

      // 同日内重启不触发
      now = now.add(const Duration(hours: 6));
      final readerSameDay = HomeSwipeHudPolicy(
        storage: storage,
        now: () => now,
      );
      await readerSameDay.load();
      expect(readerSameDay.record.showCount, 1);
      expect(
        readerSameDay.shouldAutoShow(
          isHomeActive: true,
          pageIndex: 0,
          disableAnimations: false,
        ),
        isFalse,
      );

      // 次日（>= 24h）可继续触发，并在上滑后永久毕业持久化
      now = now.add(const Duration(hours: 20));
      final readerNextDay = HomeSwipeHudPolicy(
        storage: storage,
        now: () => now,
      );
      await readerNextDay.load();
      expect(
        readerNextDay.shouldAutoShow(
          isHomeActive: true,
          pageIndex: 0,
          disableAnimations: false,
        ),
        isTrue,
      );
      readerNextDay.markWishMatchEntered(viaSwipeOrHud: true);
      await readerNextDay.flush();

      now = now.add(const Duration(days: 3));
      final readerAfterMastery = HomeSwipeHudPolicy(
        storage: storage,
        now: () => now,
      );
      await readerAfterMastery.load();
      expect(readerAfterMastery.record.mastered, isTrue);
      expect(
        readerAfterMastery.shouldAutoShow(
          isHomeActive: true,
          pageIndex: 0,
          disableAnimations: false,
        ),
        isFalse,
      );
    });
  });

  testWidgets('同一会话切换底部 Tab 返回首页不会重复触发「上滑心愿匹配」HUD，冷却期重开亦不打扰', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    var now = DateTime(2026, 12, 8, 9, 0);
    final storage = InMemoryHomeSwipeHudStorage();

    final firstState = ClubState(
      homeSwipeHud: HomeSwipeHudPolicy(storage: storage, now: () => now),
    );
    await tester.pumpWidget(OriginClubApp(state: firstState));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 420));
    expect(find.byKey(const Key('home-swipe-hud-up')), findsOneWidget);
    await tester.pumpAndSettle();

    // 切去「找陪玩」再切回「首页」，同会话不重复触发
    await tester.tap(find.byKey(const Key('tab-find')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('tab-home')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 420));
    expect(find.byKey(const Key('home-swipe-hud-up')), findsNothing);
    await tester.pumpAndSettle();

    // 2 小时后模拟冷启动重建首页（仍在 24 小时冷却期内），不会展示引导
    now = now.add(const Duration(hours: 2));
    final cooldownPolicy = HomeSwipeHudPolicy(
      storage: storage,
      now: () => now,
    );
    await cooldownPolicy.load();
    final secondState = ClubState(homeSwipeHud: cooldownPolicy);

    await tester.pumpWidget(OriginClubApp(key: const Key('relaunch'), state: secondState));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 420));
    expect(find.byKey(const Key('home-swipe-hud-up')), findsNothing);
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });
}
