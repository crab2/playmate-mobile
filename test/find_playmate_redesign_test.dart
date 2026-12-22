import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:origin_club/core/app_state.dart';
import 'package:origin_club/core/theme.dart';
import 'package:origin_club/main.dart';
import 'package:origin_club/screens/companion_detail_screen.dart';
import 'package:origin_club/screens/companions_screen.dart';
import 'package:origin_club/screens/find_playmate_screen.dart';
import 'package:origin_club/screens/service_detail_screen.dart';
import 'package:origin_club/screens/services_screen.dart';
import 'package:origin_club/screens/support_chat_screen.dart';
import 'package:origin_club/screens/support_screen.dart';
import 'package:origin_club/widgets/find_channel_refresh.dart';
import 'package:origin_club/widgets/find_channel_refresh_painter.dart';
import 'package:origin_club/widgets/twitch_discovery_ui.dart';
import 'support/checkout_fixture.dart';
import 'support/companion_fixture.dart';

class _FixedRandom implements math.Random {
  _FixedRandom(this.fixedInt);
  final int fixedInt;

  @override
  bool nextBool() => false;

  @override
  double nextDouble() => 0.5;

  @override
  int nextInt(int max) => fixedInt % max;
}

void main() {
  Future<void> pumpFindTab(
    WidgetTester tester, {
    Size size = const Size(390, 844),
  }) async {
    tester.view.physicalSize = size;
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(OriginClubApp(key: UniqueKey()));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('tab-find')));
    await tester.pumpAndSettle();
  }

  testWidgets('找陪玩顶部强化展示客服、服务、陪玩，支持点击与滑动切换', (tester) async {
    await pumpFindTab(tester);

    expect(find.byType(TwitchChannelSwitcher<FindMethod>), findsOneWidget);
    final supportTab = find.byKey(const Key('find-support'));
    final servicesTab = find.byKey(const Key('find-services'));
    final companionsTab = find.byKey(const Key('find-companions'));

    expect(supportTab, findsOneWidget);
    expect(servicesTab, findsOneWidget);
    expect(companionsTab, findsOneWidget);

    // 单行角标样式：去按钮化、不再渲染双行副标文案，服务与陪玩保留数字角标
    expect(find.text('在线接待'), findsNothing);
    expect(find.text('3 项精选'), findsNothing);
    expect(find.text('6 人可约'), findsNothing);
    expect(
      find.descendant(of: servicesTab, matching: find.text('3')),
      findsOneWidget,
    );
    expect(
      find.descendant(of: companionsTab, matching: find.text('6')),
      findsOneWidget,
    );

    // 左对齐紧凑排布且高度精简、触控热区均不小于 48x48
    final switcherRect = tester.getRect(
      find.byType(TwitchChannelSwitcher<FindMethod>),
    );
    final supportRect = tester.getRect(supportTab);
    final servicesRect = tester.getRect(servicesTab);
    final companionsRect = tester.getRect(companionsTab);
    expect(switcherRect.height, lessThanOrEqualTo(54));
    expect(supportRect.left, lessThan(servicesRect.left));
    expect(servicesRect.left, lessThan(companionsRect.left));
    expect(companionsRect.right, lessThan(switcherRect.right - 60));

    for (final tab in [supportTab, servicesTab, companionsTab]) {
      final box = tester.getSize(tab);
      expect(box.width, greaterThanOrEqualTo(48));
      expect(box.height, greaterThanOrEqualTo(48));
    }

    // 初始为服务页，展示热门首选卡片
    expect(find.text('选择适合你的服务'), findsOneWidget);

    // 点击切换到客服页
    await tester.tap(supportTab);
    await tester.pumpAndSettle();
    expect(find.text('客服接待'), findsOneWidget);
    expect(find.text('演示客服'), findsOneWidget);

    // 向左滑动回到服务页，再从顶部区域向左滑动进入陪玩页（避开默认 3D 滑卡舞台中心横滑手势）
    await tester.drag(find.byType(PageView), const Offset(-320, 0));
    await tester.pumpAndSettle();
    expect(find.text('选择适合你的服务'), findsOneWidget);
    expect(find.byKey(const Key('services-spotlight-deck')), findsOneWidget);

    final pageTopLeft = tester.getTopLeft(find.byType(PageView));
    await tester.dragFrom(
      Offset(pageTopLeft.dx + 340, pageTopLeft.dy + 26),
      const Offset(-320, 0),
    );
    await tester.pumpAndSettle();
    expect(find.text('陪玩大厅'), findsOneWidget);
    expect(find.text('队友大厅'), findsNothing);
    expect(find.text('实时可约'), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets('再次点击当前已选中的顶部 Tab，平滑滚回当前频道列表顶部', (tester) async {
    await pumpFindTab(tester, size: const Size(390, 620));

    // 1. 服务频道列表态下滑后再次点击「服务」滚回顶部
    await tester.tap(find.byKey(const Key('services-view-toggle')));
    await tester.pumpAndSettle();
    final servicesController = tester
        .widget<CustomScrollView>(
          find.byKey(const PageStorageKey('services-scroll')),
        )
        .controller!;
    servicesController.jumpTo(180);
    await tester.pump();
    expect(servicesController.offset, greaterThan(100));

    await tester.tap(find.byKey(const Key('find-services')));
    await tester.pumpAndSettle();
    expect(servicesController.offset, closeTo(0, 0.5));

    // 2. 陪玩频道下滑后再次点击「陪玩」滚回顶部
    await tester.tap(find.byKey(const Key('find-companions')));
    await tester.pumpAndSettle();
    final companionsController = tester
        .widget<CustomScrollView>(
          find.byKey(const PageStorageKey('companions-scroll')),
        )
        .controller!;
    companionsController.jumpTo(220);
    await tester.pump();
    expect(companionsController.offset, greaterThan(100));

    await tester.tap(find.byKey(const Key('find-companions')));
    await tester.pumpAndSettle();
    expect(companionsController.offset, closeTo(0, 0.5));

    // 3. 客服频道下滑后再次点击「客服」滚回顶部
    await tester.tap(find.byKey(const Key('find-support')));
    await tester.pumpAndSettle();
    final supportController = tester
        .widget<CustomScrollView>(
          find.byKey(const PageStorageKey('support-scroll')),
        )
        .controller!;
    supportController.jumpTo(160);
    await tester.pump();
    expect(supportController.offset, greaterThan(100));

    await tester.tap(find.byKey(const Key('find-support')));
    await tester.pumpAndSettle();
    expect(supportController.offset, closeTo(0, 0.5));
    expect(tester.takeException(), isNull);
  });

  testWidgets('服务与陪玩的 Twitch 风格快捷筛选与排序弹层可正常联动', (tester) async {
    await pumpFindTab(tester);

    // 打开服务排序弹层并选择销量优先
    await tester.tap(find.byTooltip('排序方式'));
    await tester.pumpAndSettle();
    expect(find.text('销量优先'), findsOneWidget);
    await tester.tap(find.text('销量优先'));
    await tester.pumpAndSettle();
    expect(find.text('1'), findsOneWidget);

    // 切换到陪玩页并点击快捷筛选标签
    await tester.tap(find.byKey(const Key('find-companions')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('在线可约'));
    await tester.pumpAndSettle();
    expect(find.text('6 位'), findsOneWidget);
    expect(find.text('重置筛选'), findsOneWidget);

    await tester.tap(find.text('重置筛选'));
    await tester.pumpAndSettle();
    expect(find.text('9 位'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('找陪玩三大频道在 320px 窄屏与 1280px 桌面端均无溢出', (tester) async {
    for (final size in const [Size(320, 740), Size(1280, 900)]) {
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      final state = ClubState();
      addTearDown(state.dispose);
      var current = FindMethod.support;

      await tester.pumpWidget(
        ClubScope(
          key: ValueKey(size),
          notifier: state,
          child: MaterialApp(
            theme: OriginTheme.dark(),
            home: StatefulBuilder(
              builder: (context, setState) => Scaffold(
                body: FindPlaymateScreen(
                  method: current,
                  onSelect: (next) => setState(() => current = next),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      await tester.tap(find.byKey(const Key('find-services')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('services-spotlight-deck')), findsOneWidget);
      expect(tester.takeException(), isNull);

      await tester.tap(find.byKey(const Key('services-view-toggle')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('services-spotlight-deck')), findsNothing);
      expect(tester.takeException(), isNull);

      await tester.tap(find.byKey(const Key('find-companions')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('companions-view-toggle')), findsNothing);
      expect(find.byKey(const Key('companions-spotlight-deck')), findsNothing);
      expect(tester.takeException(), isNull);
    }
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
  });

  testWidgets('客服子模块已去除顶部 Banner，点击一键连线专属客服支持选择客服或随机客服', (
    tester,
  ) async {
    await pumpFindTab(tester);

    await tester.tap(find.byKey(const Key('find-support')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('support-banner-module')), findsNothing);
    expect(find.byKey(const Key('support-guided-matcher')), findsOneWidget);
    expect(find.text('一键连线专属客服'), findsOneWidget);

    // 直接点击「一键连线专属客服」弹出选择客服 / 随机客服弹窗
    await tester.tap(find.byKey(const Key('support-guided-cta')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('support-agent-picker-sheet')), findsOneWidget);
    expect(find.byKey(const Key('support-picker-random')), findsOneWidget);
    expect(find.byKey(const Key('support-picker-agent-demo')), findsOneWidget);

    // 选择指定客服进入会话并携带开场白
    await tester.tap(find.byKey(const Key('support-picker-agent-demo')));
    await tester.pumpAndSettle();
    expect(find.byType(SupportChatScreen), findsOneWidget);
    final initialField = tester.widget<TextField>(find.byType(TextField));
    expect(initialField.controller?.text, contains('上分搞物资'));
    expect(initialField.controller?.text, contains('合适方案或陪玩'));
    expect(initialField.controller?.text, isNot(contains('队友')));

    // 返回并点选场景与偏好，再测试「随机客服」分配在线客服
    await tester.tap(find.byTooltip('返回'));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('support-scene-2')));
    await tester.tap(find.byKey(const Key('support-pref-2')));
    await tester.pumpAndSettle();
    expect(find.text('已选 1 项'), findsOneWidget);
    expect(find.text('带着需求立即派单'), findsOneWidget);

    await tester.tap(find.byKey(const Key('support-guided-cta')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('support-agent-picker-sheet')), findsOneWidget);
    await tester.tap(find.byKey(const Key('support-picker-random')));
    await tester.pumpAndSettle();

    expect(find.byType(SupportChatScreen), findsOneWidget);
    final customField = tester.widget<TextField>(find.byType(TextField));
    expect(customField.controller?.text, contains('唠嗑娱乐'));
    expect(customField.controller?.text, contains('无畏契约'));
    expect(customField.controller?.text, contains('合适方案或陪玩'));
    expect(tester.takeException(), isNull);
  });

  testWidgets('在线客服一键连线支持手动选择指定客服或随机分配在线客服', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final startedAgents = <String>[];
    final transport = CheckoutTransport((call) {
      switch (call.path) {
        case '/client/cs-profile/page':
          return {
            'total': 3,
            'list': [
              {
                'id': 'cs-1',
                'displayName': '小星客服',
                'intro': '全天候秒回',
                'status': 'ONLINE',
                'availableActions': ['CALL'],
              },
              {
                'id': 'cs-2',
                'displayName': '阿墨客服',
                'intro': '车队定制专席',
                'status': 'ONLINE',
                'availableActions': ['CALL'],
              },
              {
                'id': 'cs-3',
                'displayName': '离线客服',
                'intro': '暂休',
                'status': 'OFFLINE',
                'availableActions': [],
              },
            ],
          };
        case '/client/customer/reception/current':
          return null;
        case '/client/reception/support/consultation/start':
          startedAgents.add('${call.body['agentId']}');
          return {'roomId': 'room-${call.body['agentId']}'};
        case '/client/room/get':
          return {
            'id': call.query['id'],
            'chatRoomId': 'chat-${call.query['id']}',
            'status': 'OPEN',
            'availableActions': ['SEND_MESSAGE'],
          };
        case '/client/customer/reception-state':
          return {'receptionRequestVersion': 1};
        case '/client/customer-service/messages/messages/page':
          return {'list': []};
        default:
          throw StateError('Unexpected call: ${call.path}');
      }
    });

    final state = checkoutState(transport);
    addTearDown(state.dispose);

    await tester.pumpWidget(
      ClubScope(
        notifier: state,
        child: MaterialApp(
          theme: OriginTheme.dark(),
          home: Scaffold(body: SupportScreen(random: _FixedRandom(1))),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // 1. 点击一键连线 -> 选择第 2 位客服（阿墨客服）
    await tester.tap(find.byKey(const Key('support-guided-cta')));
    await tester.pumpAndSettle();
    expect(find.text('2 位可连线'), findsOneWidget);
    await tester.tap(find.byKey(const Key('support-picker-agent-cs-2')));
    await tester.pumpAndSettle();
    expect(startedAgents, ['cs-2']);
    expect(find.byType(SupportChatScreen), findsOneWidget);

    await tester.tap(find.byTooltip('返回'));
    await tester.pumpAndSettle();

    // 2. 点击一键连线 -> 点击随机客服（固定随机索引 1 命中在线队列中的 cs-2，不会命中离线 cs-3）
    await tester.tap(find.byKey(const Key('support-guided-cta')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('support-picker-random')));
    await tester.pumpAndSettle();
    expect(startedAgents, ['cs-2', 'cs-2']);
    expect(find.byType(SupportChatScreen), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('下拉刷新展现四阶段战术准星蓄能、咔嗒锁定、扫描与完成对勾脉冲并在完成后收起', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    var refreshCount = 0;
    final completer = Completer<void>();

    await tester.pumpWidget(
      MaterialApp(
        theme: OriginTheme.light(),
        home: Scaffold(
          body: FindChannelPullToRefresh(
            channel: FindRefreshChannel.services,
            onRefresh: () {
              refreshCount++;
              return completer.future;
            },
            child: ListView.builder(
              physics: const AlwaysScrollableScrollPhysics(
                parent: ClampingScrollPhysics(),
              ),
              itemCount: 8,
              itemBuilder: (context, index) => ListTile(title: Text('项目 $index')),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final listCenter = tester.getCenter(find.byType(ListView));
    final gesture = await tester.startGesture(listCenter);

    TacticalLockRefreshPainter readPainter() =>
        tester
                .widget<CustomPaint>(
                  find.byKey(const Key('find-refresh-canvas')),
                )
                .painter!
            as TacticalLockRefreshPainter;

    Finder stageTexts() => find.descendant(
      of: find.byKey(const Key('find-refresh-stage')),
      matching: find.byType(Text),
    );

    // 阶段 1：开始下拉 -> 准星蓄能展开（全程纯图形，无文字干扰）
    await gesture.moveBy(const Offset(0, 84));
    await tester.pump();
    expect(find.byKey(const Key('find-refresh-stage')), findsOneWidget);
    expect(stageTexts(), findsNothing);
    final stage1 = readPainter();
    expect(stage1.channel, FindRefreshChannel.services);
    expect(stage1.phase, FindRefreshPhase.pulling);
    expect(stage1.openProgress, greaterThan(0.25));
    expect(stage1.openProgress, lessThan(1.0));
    expect(stage1.isArmed, isFalse);
    expect(stage1.isRefreshing, isFalse);

    // 阶段 2：越过 80 px 阈值 -> 咔嗒锁色 + 冲击脉冲
    await gesture.moveBy(const Offset(0, 150));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 60));
    expect(stageTexts(), findsNothing);
    final armed = readPainter();
    expect(armed.openProgress, greaterThanOrEqualTo(1.0));
    expect(armed.isArmed, isTrue);
    expect(armed.armPulse, greaterThan(0.0));
    expect(armed.collapseProgress, 0.0);

    // 阶段 3：松手触发刷新 -> 紧凑 84 px 舞台 + 高速切线扫描
    await gesture.up();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 60));
    await tester.pump(const Duration(milliseconds: 80));
    expect(refreshCount, 1);
    expect(stageTexts(), findsNothing);
    final refreshing = readPainter();
    expect(refreshing.phase, FindRefreshPhase.refreshing);
    expect(refreshing.isRefreshing, isTrue);
    expect(refreshing.spinPhase, greaterThan(0.0));

    // 阶段 4：刷新成功 -> 220 ms 对勾确认脉冲 -> 零速丝滑收拢
    completer.complete();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 280));
    await tester.pump(const Duration(milliseconds: 90));
    expect(stageTexts(), findsNothing);
    final completing = readPainter();
    expect(completing.phase, FindRefreshPhase.completing);
    expect(completing.completeProgress, greaterThan(0.0));
    expect(completing.completeProgress, lessThanOrEqualTo(1.0));

    await tester.pump(const Duration(milliseconds: 160));
    await tester.pump(const Duration(milliseconds: 90));
    final collapsing = readPainter();
    expect(collapsing.phase, FindRefreshPhase.collapsing);
    expect(collapsing.collapseProgress, greaterThan(0.0));
    expect(collapsing.collapseProgress, lessThan(1.0));

    await tester.pumpAndSettle();
    expect(find.byKey(const Key('find-refresh-stage')), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('下拉刷新遵循系统减弱动效（disableAnimations）并稳定完成回调与归零', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    var refreshCount = 0;
    final completer = Completer<void>();

    await tester.pumpWidget(
      MediaQuery(
        data: const MediaQueryData(disableAnimations: true),
        child: MaterialApp(
          theme: OriginTheme.light(),
          home: Scaffold(
            body: FindChannelPullToRefresh(
              channel: FindRefreshChannel.companions,
              onRefresh: () {
                refreshCount++;
                return completer.future;
              },
              child: ListView.builder(
                physics: const AlwaysScrollableScrollPhysics(
                  parent: ClampingScrollPhysics(),
                ),
                itemCount: 8,
                itemBuilder: (context, index) => ListTile(title: Text('项 $index')),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final listCenter = tester.getCenter(find.byType(ListView));
    final gesture = await tester.startGesture(listCenter);
    await gesture.moveBy(const Offset(0, 260));
    await tester.pump();
    await gesture.up();
    await tester.pump();
    expect(refreshCount, 1);

    completer.complete();
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('find-refresh-stage')), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('下拉刷新橡皮筋阻尼回退、过拉归位至 84 px 及失败跳过假完成态均连续稳定', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    Completer<void> completer = Completer<void>();

    await tester.pumpWidget(
      MaterialApp(
        theme: OriginTheme.light(),
        home: Scaffold(
          body: FindChannelPullToRefresh(
            channel: FindRefreshChannel.support,
            onRefresh: () => completer.future,
            child: ListView.builder(
              physics: const AlwaysScrollableScrollPhysics(
                parent: ClampingScrollPhysics(),
              ),
              itemCount: 8,
              itemBuilder: (context, index) => ListTile(title: Text('项目 $index')),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    double stageHeight() =>
        tester.getSize(find.byKey(const Key('find-refresh-stage'))).height;
    TacticalLockRefreshPainter readPainter() =>
        tester
                .widget<CustomPaint>(
                  find.byKey(const Key('find-refresh-canvas')),
                )
                .painter!
            as TacticalLockRefreshPainter;

    // 1. 未达阈值的轻度下拉与松手回退：平滑收敛至隐藏
    final listCenter = tester.getCenter(find.byType(ListView));
    var gesture = await tester.startGesture(listCenter);
    await gesture.moveBy(const Offset(0, 84));
    await tester.pump();
    final smallPullHeight = stageHeight();
    expect(smallPullHeight, greaterThan(18.0));
    expect(smallPullHeight, lessThan(80.0));

    await gesture.up();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    final retractHeight = stageHeight();
    expect(retractHeight, lessThan(smallPullHeight));
    expect(retractHeight, greaterThan(0.0));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('find-refresh-stage')), findsNothing);

    // 2. 过拉触发刷新：松手瞬间保持连续高度并平滑归位到紧凑 84 px 舞台
    gesture = await tester.startGesture(listCenter);
    await gesture.moveBy(const Offset(0, 380));
    await tester.pump();
    final overPullHeight = stageHeight();
    final overPullProgress = readPainter().openProgress;
    expect(overPullHeight, greaterThan(92.0));
    expect(overPullHeight, lessThanOrEqualTo(112.0));
    expect(overPullProgress, greaterThan(1.15));

    await gesture.up();
    await tester.pump();
    expect(stageHeight(), closeTo(overPullHeight, 1.0));

    await tester.pump(const Duration(milliseconds: 100));
    final midSettleHeight = stageHeight();
    expect(midSettleHeight, lessThan(overPullHeight));
    expect(midSettleHeight, greaterThan(84.0));

    await tester.pump(const Duration(milliseconds: 180));
    expect(stageHeight(), closeTo(84.0, 0.5));

    // 3. 刷新失败时跳过「完成对勾」确认态，直接进入平滑收拢，不虚构成功
    completer.completeError(StateError('network failed'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 120));
    await tester.pump(const Duration(milliseconds: 60));
    final failedCollapse = readPainter();
    expect(failedCollapse.phase, FindRefreshPhase.collapsing);
    expect(failedCollapse.completeProgress, 0.0);

    await tester.pumpAndSettle();
    expect(find.byKey(const Key('find-refresh-stage')), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('下拉刷新在客服、服务、陪玩三频道分别绑定专属频道徽记与对齐顶部频道色板', (tester) async {
    await pumpFindTab(tester);

    // 1. 服务频道：深橄榄绿轨道 + 活力青柠实底（配深炭字）
    final servicesRefresh = tester.widget<FindChannelPullToRefresh>(
      find.descendant(
        of: find.byType(ServicesScreen),
        matching: find.byType(FindChannelPullToRefresh),
      ),
    );
    expect(servicesRefresh.channel, FindRefreshChannel.services);
    expect(servicesRefresh.palette.accent, OriginColors.accent);
    expect(servicesRefresh.palette.badgeFill, OriginColors.signal);
    expect(servicesRefresh.palette.badgeInk, OriginColors.ink);

    // 2. 客服频道：薄荷青（与顶部 TwitchDiscoveryColors.supportMint 严格对齐）
    await tester.tap(find.byKey(const Key('find-support')));
    await tester.pumpAndSettle();
    final supportRefresh = tester.widget<FindChannelPullToRefresh>(
      find.descendant(
        of: find.byType(SupportScreen),
        matching: find.byType(FindChannelPullToRefresh),
      ),
    );
    expect(supportRefresh.channel, FindRefreshChannel.support);
    expect(supportRefresh.palette.accent, TwitchDiscoveryColors.supportMint);
    expect(supportRefresh.palette.badgeFill, OriginColors.info);
    expect(supportRefresh.palette.badgeInk, Colors.white);

    // 3. 陪玩频道：星云紫
    await tester.tap(find.byKey(const Key('find-companions')));
    await tester.pumpAndSettle();
    final companionsRefresh = tester.widget<FindChannelPullToRefresh>(
      find.descendant(
        of: find.byType(CompanionsScreen),
        matching: find.byType(FindChannelPullToRefresh),
      ),
    );
    expect(companionsRefresh.channel, FindRefreshChannel.companions);
    expect(companionsRefresh.palette.accent, OriginColors.violet);
    expect(companionsRefresh.palette.badgeFill, OriginColors.violet);
    expect(companionsRefresh.palette.badgeInk, Colors.white);
  });

  testWidgets('陪玩、客服与服务（滑卡/清单）的下拉刷新舞台均位于标题上方', (tester) async {
    await pumpFindTab(tester);

    Future<void> verifyStageAboveHeader({
      required Key scrollKey,
      required Finder headerFinder,
    }) async {
      final scrollCenter = tester.getCenter(find.byKey(scrollKey));
      final gesture = await tester.startGesture(scrollCenter);
      await gesture.moveBy(const Offset(0, 24));
      await tester.pump();
      await gesture.moveBy(const Offset(0, 180));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 16));

      final stageFinder = find.byKey(const Key('find-refresh-stage'));
      expect(stageFinder, findsOneWidget);
      final stageRect = tester.getRect(stageFinder);
      final headerRect = tester.getRect(headerFinder);
      expect(stageRect.height, greaterThan(20.0));
      expect(stageRect.bottom, lessThanOrEqualTo(headerRect.top + 0.5));

      await gesture.up();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 120));
      expect(stageFinder, findsOneWidget);
      expect(
        tester.getRect(stageFinder).bottom,
        lessThanOrEqualTo(tester.getRect(headerFinder).top + 0.5),
      );
      await tester.pumpAndSettle();
      expect(stageFinder, findsNothing);
    }

    // 1. 服务默认滑卡模式：刷新舞台位于「选择适合你的服务」上方
    await verifyStageAboveHeader(
      scrollKey: const PageStorageKey('services-scroll'),
      headerFinder: find.text('选择适合你的服务'),
    );

    // 2. 服务清单模式：刷新舞台同样位于「选择适合你的服务」上方
    await tester.tap(find.byKey(const Key('services-view-toggle')));
    await tester.pumpAndSettle();
    await verifyStageAboveHeader(
      scrollKey: const PageStorageKey('services-scroll'),
      headerFinder: find.text('选择适合你的服务'),
    );

    // 3. 客服频道：刷新舞台位于「客服接待」上方
    await tester.tap(find.byKey(const Key('find-support')));
    await tester.pumpAndSettle();
    await verifyStageAboveHeader(
      scrollKey: const PageStorageKey('support-scroll'),
      headerFinder: find.text('客服接待'),
    );

    // 4. 陪玩频道：刷新舞台位于「陪玩大厅」上方，与客服、服务一致
    await tester.tap(find.byKey(const Key('find-companions')));
    await tester.pumpAndSettle();
    final companionsHeader = find.descendant(
      of: find.byType(CompanionsScreen),
      matching: find.text('陪玩大厅'),
    );
    await verifyStageAboveHeader(
      scrollKey: const PageStorageKey('companions-scroll'),
      headerFinder: companionsHeader,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('找陪玩与首页文案已全面将队友替换为陪玩', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(OriginClubApp(key: UniqueKey()));
    await tester.pumpAndSettle();

    expect(find.text('1 对 1 推荐陪玩 · 档期协调 · 需求定制'), findsOneWidget);
    expect(find.textContaining('队友'), findsNothing);

    await tester.tap(find.byKey(const Key('tab-find')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('find-companions')));
    await tester.pumpAndSettle();

    expect(find.text('陪玩大厅'), findsOneWidget);
    expect(find.textContaining('队友'), findsNothing);

    // 筛选无结果时提示文案同样不含「队友」
    await tester.enterText(find.byKey(const Key('companions-search')), '不存在的陪玩关键词');
    await tester.pump(const Duration(milliseconds: 300));
    await tester.pumpAndSettle();
    expect(find.text('可以放宽状态或游戏限制查看全部在线陪玩'), findsOneWidget);
    expect(find.textContaining('队友'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('服务默认展示 3D 滑卡且支持切换清单，陪玩仅展示清单并移除滑卡模式', (tester) async {
    await pumpFindTab(tester);

    // 1. 服务页默认展示 3D 滑卡舞台，可直接左右滑动切卡并进入详情
    expect(find.byKey(const Key('services-spotlight-deck')), findsOneWidget);
    expect(find.text('1 / 3'), findsOneWidget);

    await tester.fling(
      find.byKey(const Key('services-spotlight-deck')),
      const Offset(-180, 0),
      700,
    );
    await tester.pumpAndSettle();
    expect(find.text('2 / 3'), findsOneWidget);

    await tester.tap(find.text('立即下单'));
    await tester.pumpAndSettle();
    expect(find.byType(ServiceDetailScreen), findsOneWidget);

    await tester.tap(find.byTooltip('返回'));
    await tester.pumpAndSettle();

    // 可切换至清单模式
    await tester.tap(find.byKey(const Key('services-view-toggle')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('services-spotlight-deck')), findsNothing);
    expect(find.byKey(const ValueKey('svc-lol-coaching')), findsOneWidget);

    // 2. 陪玩页默认展示清单且已移除滑卡模式
    await tester.tap(find.byKey(const Key('find-companions')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('companions-view-toggle')), findsNothing);
    expect(find.byKey(const Key('companions-spotlight-deck')), findsNothing);
    expect(find.byKey(const Key('companion-provider-ajie')), findsOneWidget);

    await tester.tap(find.byKey(const Key('companion-provider-ajie')));
    await tester.pumpAndSettle();
    expect(find.byType(CompanionDetailScreen), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('滑动切换找陪玩子页时保持页面状态且不触发重复 reload', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    var servicePageCalls = 0;
    var playmatePageCalls = 0;
    var csPageCalls = 0;

    final transport = CheckoutTransport((call) {
      switch (call.path) {
        case '/client/catalog/service/filter-options':
          return {
            'gameOptions': [
              {'gameCode': 'GAME', 'gameName': '测试游戏'},
            ],
            'categoryOptions': [
              {'categoryCode': 'RANK', 'categoryName': '上分'},
            ],
          };
        case '/client/catalog/service/page':
          servicePageCalls++;
          return {
            'total': 2,
            'list': [
              {...checkoutServiceDto(), 'id': 'svc-1', 'displayName': '双排上分车'},
              {...checkoutServiceDto(), 'id': 'svc-2', 'displayName': '五排开车车'},
            ],
          };
        case '/client/playmate/filter-options':
          return {
            'gameOptions': [
              {'id': 'GAME', 'name': '测试游戏'},
            ],
          };
        case '/client/playmate/page':
          playmatePageCalls++;
          return {
            'total': 2,
            'list': [
              companionDto(id: 'coach-1', name: '青鸢'),
              companionDto(id: 'coach-2', name: '星野'),
            ],
          };
        case '/client/cs-profile/page':
          csPageCalls++;
          return {
            'total': 1,
            'list': [
              {
                'id': 'cs-1',
                'displayName': '小星客服',
                'intro': '全天候秒回接待',
                'status': 'ONLINE',
                'availableActions': ['CALL'],
              },
            ],
          };
        case '/client/customer/reception/current':
          return null;
        default:
          throw StateError('Unexpected call: ${call.path}');
      }
    });

    final state = checkoutState(transport);
    addTearDown(state.dispose);
    var current = FindMethod.services;

    await tester.pumpWidget(
      ClubScope(
        notifier: state,
        child: MaterialApp(
          theme: OriginTheme.dark(),
          home: StatefulBuilder(
            builder: (context, setState) => Scaffold(
              body: FindPlaymateScreen(
                method: current,
                onSelect: (next) => setState(() => current = next),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(servicePageCalls, 1);
    expect(playmatePageCalls, 1);
    expect(csPageCalls, 1);

    // 服务页默认即处于滑卡模式，直接滑到第 2 张卡片
    expect(find.byKey(const Key('services-spotlight-deck')), findsOneWidget);
    await tester.fling(
      find.byKey(const Key('services-spotlight-deck')),
      const Offset(-180, 0),
      700,
    );
    await tester.pumpAndSettle();
    expect(find.text('2 / 2'), findsOneWidget);

    Future<void> dragChannel(Offset delta) async {
      final topLeft = tester.getTopLeft(find.byType(PageView));
      final start = Offset(
        delta.dx < 0 ? topLeft.dx + 340 : topLeft.dx + 50,
        topLeft.dy + 26,
      );
      await tester.dragFrom(start, delta);
      await tester.pumpAndSettle();
    }

    // 1. 向左滑动切到「陪玩」，展示清单模式且不应重新请求也不出现 loading
    await dragChannel(const Offset(-320, 0));
    expect(find.byKey(const Key('companions-view-toggle')), findsNothing);
    expect(find.byKey(const Key('companions-spotlight-deck')), findsNothing);
    expect(find.text('青鸢'), findsOneWidget);
    expect(playmatePageCalls, 1);
    expect(servicePageCalls, 1);

    // 2. 向右滑回「服务」再滑到「客服」，然后再滑回「服务」与「陪玩」
    await dragChannel(const Offset(320, 0));
    expect(find.byKey(const Key('services-spotlight-deck')), findsOneWidget);
    expect(find.text('2 / 2'), findsOneWidget);

    // 半途拖拽松手回弹，同样不触发重建/重拉
    await dragChannel(const Offset(-80, 0));
    expect(find.byKey(const Key('services-spotlight-deck')), findsOneWidget);
    expect(find.text('2 / 2'), findsOneWidget);

    // 滑向「客服」，选中偏好标签
    await dragChannel(const Offset(320, 0));
    expect(find.text('小星客服'), findsOneWidget);
    await tester.tap(find.byKey(const Key('support-pref-0')));
    await tester.pumpAndSettle();
    expect(find.text('已选 1 项'), findsOneWidget);

    // 再滑回「服务」和「陪玩」，并滑回「客服」核对全链路零额外请求与零状态丢失
    await dragChannel(const Offset(-320, 0));
    expect(find.byKey(const Key('services-spotlight-deck')), findsOneWidget);
    expect(find.text('2 / 2'), findsOneWidget);

    await dragChannel(const Offset(-320, 0));
    expect(find.text('青鸢'), findsOneWidget);

    await dragChannel(const Offset(320, 0));
    await dragChannel(const Offset(320, 0));
    expect(find.text('已选 1 项'), findsOneWidget);

    expect(servicePageCalls, 1);
    expect(playmatePageCalls, 1);
    expect(csPageCalls, 1);
    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('服务默认滑卡模式所有元素完整呈现在一整屏内且无滚动溢出', (tester) async {
    for (final size in const [Size(390, 844), Size(360, 640)]) {
      await pumpFindTab(tester, size: size);

      // 服务页默认滑卡模式一屏适配
      final servicesBounds = tester.getRect(find.byType(ServicesScreen));
      final servicesDeckBounds = tester.getRect(
        find.byKey(const Key('services-spotlight-deck')),
      );
      final orderButtonBounds = tester.getRect(find.text('立即下单'));
      expect(servicesDeckBounds.top, greaterThanOrEqualTo(servicesBounds.top));
      expect(
        servicesDeckBounds.bottom,
        lessThanOrEqualTo(servicesBounds.bottom + 0.5),
      );
      expect(
        orderButtonBounds.bottom,
        lessThanOrEqualTo(servicesBounds.bottom + 0.5),
      );
      final servicesScroll = tester.widget<CustomScrollView>(
        find.byKey(const PageStorageKey('services-scroll')),
      );
      expect(servicesScroll.controller?.position.maxScrollExtent, 0);
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('服务与陪玩清单模式卡片版面紧凑且核心信息完整展示', (tester) async {
    await pumpFindTab(tester);

    // 服务页默认滑卡，切至清单模式校验清单卡片版面
    await tester.tap(find.byKey(const Key('services-view-toggle')));
    await tester.pumpAndSettle();

    final serviceCard = tester.getSize(
      find.byKey(const ValueKey('svc-lol-coaching')),
    );
    expect(serviceCard.height, lessThan(200));
    final serviceCoverRect = tester.getRect(
      find.byKey(const Key('service-cover-svc-lol-coaching')),
    );
    final serviceConsultRect = tester.getRect(
      find.byKey(const Key('service-consult-svc-lol-coaching')),
    );
    final serviceOrderRect = tester.getRect(
      find.byKey(const Key('service-order-svc-lol-coaching')),
    );
    expect(serviceCoverRect.width, greaterThanOrEqualTo(95));
    expect(serviceCoverRect.height, greaterThanOrEqualTo(116));
    expect(serviceConsultRect.left, greaterThan(serviceCoverRect.right));
    expect(serviceOrderRect.left, greaterThan(serviceConsultRect.right));
    expect(serviceConsultRect.top, closeTo(serviceOrderRect.top, 0.5));
    expect(serviceOrderRect.bottom, lessThanOrEqualTo(serviceCoverRect.bottom + 2));
    expect(find.text('Apex 英雄战术陪练'), findsOneWidget);
    expect(find.text('Apex 英雄 · 战术陪练'), findsOneWidget);

    await tester.tap(find.byKey(const Key('find-companions')));
    await tester.pumpAndSettle();

    final companionCard = tester.getSize(
      find.byKey(const Key('companion-provider-ajie')),
    );
    expect(companionCard.height, lessThan(190));
    final avatarRect = tester.getRect(
      find.byKey(const Key('companion-avatar-provider-ajie')),
    );
    final chatRect = tester.getRect(
      find.byKey(const Key('companion-chat-provider-ajie')),
    );
    final bookRect = tester.getRect(
      find.byKey(const Key('companion-book-provider-ajie')),
    );
    expect(avatarRect.width, greaterThanOrEqualTo(95));
    expect(avatarRect.height, greaterThanOrEqualTo(116));
    expect(chatRect.left, greaterThan(avatarRect.right));
    expect(bookRect.left, greaterThan(chatRect.right));
    expect(chatRect.top, closeTo(bookRect.top, 0.5));
    expect(bookRect.bottom, lessThanOrEqualTo(avatarRect.bottom + 2));
    expect(find.text('阿杰'), findsOneWidget);
    expect(find.text('实时可约'), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets('服务点击筛选项在异步加载及空结果期间筛选项模块尺寸保持稳定不变', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    Completer<Map<String, dynamic>>? pendingFilterLoad;
    var pageRequestCount = 0;

    final transport = CheckoutTransport((call) {
      switch (call.path) {
        case '/client/catalog/service/filter-options':
          return {
            'gameOptions': [
              {'gameCode': 'GAME1', 'gameName': '英雄联盟'},
              {'gameCode': 'GAME2', 'gameName': '王者荣耀'},
            ],
            'categoryOptions': [
              {'categoryCode': 'RANK', 'categoryName': '上分'},
              {'categoryCode': 'COACH', 'categoryName': '教学'},
            ],
          };
        case '/client/catalog/service/page':
          pageRequestCount++;
          if (pageRequestCount == 1) {
            return {
              'total': 2,
              'list': [
                {...checkoutServiceDto(), 'id': 'svc-1', 'displayName': '双排上分车'},
                {...checkoutServiceDto(), 'id': 'svc-2', 'displayName': '五排开车车'},
              ],
            };
          }
          pendingFilterLoad = Completer<Map<String, dynamic>>();
          return pendingFilterLoad!.future;
        default:
          throw StateError('Unexpected call: ${call.path}');
      }
    });

    final state = checkoutState(transport);
    addTearDown(state.dispose);

    await tester.pumpWidget(
      ClubScope(
        notifier: state,
        child: MaterialApp(
          theme: OriginTheme.dark(),
          home: const Scaffold(body: ServicesScreen()),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final filterPanel = find.byKey(const Key('services-filter-panel'));
    final searchField = find.byKey(const Key('services-search'));
    final gamePill = find.byKey(const ValueKey('游戏-GAME1'));
    final categoryPill = find.byKey(const ValueKey('服务类型-code:RANK'));

    final initialPanelRect = tester.getRect(filterPanel);
    final initialSearchRect = tester.getRect(searchField);
    final initialGamePillHeight = tester.getSize(gamePill).height;
    final initialCategoryPillHeight = tester.getSize(categoryPill).height;

    // 1. 点击游戏筛选项触发异步请求，加载中不应出现筛选项模块变大闪烁
    await tester.tap(gamePill);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 80));
    await tester.pump(const Duration(milliseconds: 180));

    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(tester.getRect(filterPanel), initialPanelRect);
    expect(tester.getRect(searchField), initialSearchRect);
    expect(tester.getSize(gamePill).height, initialGamePillHeight);
    expect(tester.getSize(categoryPill).height, initialCategoryPillHeight);

    // 2. 请求完成后恢复结果展示，筛选项模块尺寸仍完全一致
    pendingFilterLoad!.complete({
      'total': 1,
      'list': [
        {...checkoutServiceDto(), 'id': 'svc-3', 'displayName': '英雄联盟定制车'},
      ],
    });
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('services-spotlight-deck')), findsOneWidget);
    expect(find.text('英雄联盟定制车'), findsOneWidget);
    expect(tester.getRect(filterPanel), initialPanelRect);
    expect(tester.getRect(searchField), initialSearchRect);
    expect(tester.getSize(gamePill).height, initialGamePillHeight);
    expect(tester.getSize(categoryPill).height, initialCategoryPillHeight);

    // 3. 点击服务类型筛选项返回空列表时，加载中与空状态均保持筛选项模块尺寸不变
    await tester.tap(categoryPill);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 120));
    expect(tester.getRect(filterPanel), initialPanelRect);

    pendingFilterLoad!.complete({'total': 0, 'list': []});
    await tester.pumpAndSettle();

    expect(find.text('暂无匹配服务'), findsOneWidget);
    expect(tester.getRect(filterPanel), initialPanelRect);
    expect(tester.getRect(searchField), initialSearchRect);
    expect(tester.getSize(gamePill).height, initialGamePillHeight);
    expect(tester.getSize(categoryPill).height, initialCategoryPillHeight);
    expect(tester.takeException(), isNull);
  });

  testWidgets('服务与陪玩清单模式滚动列表时顶部标题和筛选项固定不动', (tester) async {
    tester.view.physicalSize = const Size(390, 700);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final transport = CheckoutTransport((call) {
      switch (call.path) {
        case '/client/catalog/service/filter-options':
          return {
            'gameOptions': [
              {'gameCode': 'GAME1', 'gameName': '英雄联盟'},
            ],
            'categoryOptions': [
              {'categoryCode': 'RANK', 'categoryName': '上分'},
            ],
          };
        case '/client/catalog/service/page':
          return {
            'total': 8,
            'list': [
              for (var i = 1; i <= 8; i++)
                {...checkoutServiceDto(), 'id': 'svc-$i', 'displayName': '实战服务 $i'},
            ],
          };
        case '/client/playmate/filter-options':
          return {
            'gameOptions': [
              {'id': 'GAME1', 'name': '英雄联盟'},
            ],
          };
        case '/client/playmate/page':
          return {
            'total': 8,
            'list': [
              for (var i = 1; i <= 8; i++)
                companionDto(id: 'coach-$i', name: '优选陪玩 $i'),
            ],
          };
        case '/client/cs-profile/page':
          return {'total': 0, 'list': <Map<String, dynamic>>[]};
        case '/client/customer/reception/current':
          return null;
        default:
          throw StateError('Unexpected call: ${call.path}');
      }
    });

    final state = checkoutState(transport);
    addTearDown(state.dispose);
    var current = FindMethod.services;

    await tester.pumpWidget(
      ClubScope(
        notifier: state,
        child: MaterialApp(
          theme: OriginTheme.dark(),
          home: StatefulBuilder(
            builder: (context, setState) => Scaffold(
              body: FindPlaymateScreen(
                method: current,
                onSelect: (next) => setState(() => current = next),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // 1. 服务页切换为清单模式，校验标题与筛选项在列表滚动前后位置完全不变
    await tester.tap(find.byKey(const Key('services-view-toggle')));
    await tester.pumpAndSettle();

    final serviceTitle = find.text('选择适合你的服务');
    final serviceFilter = find.byKey(const Key('services-filter-panel'));
    final firstServiceCard = find.byKey(const ValueKey('svc-1'));

    final initialServiceTitleRect = tester.getRect(serviceTitle);
    final initialServiceFilterRect = tester.getRect(serviceFilter);
    final initialFirstServiceRect = tester.getRect(firstServiceCard);

    await tester.drag(
      find.byKey(const PageStorageKey('services-scroll')),
      const Offset(0, -240),
    );
    await tester.pumpAndSettle();

    expect(tester.getRect(serviceTitle), initialServiceTitleRect);
    expect(tester.getRect(serviceFilter), initialServiceFilterRect);
    final serviceScroll = tester.widget<CustomScrollView>(
      find.byKey(const PageStorageKey('services-scroll')),
    );
    expect(serviceScroll.controller?.offset, greaterThan(0));
    if (firstServiceCard.evaluate().isNotEmpty) {
      expect(
        tester.getRect(firstServiceCard).top,
        lessThan(initialFirstServiceRect.top),
      );
    }

    // 2. 切换至陪玩清单模式，校验标题与筛选项在列表滚动前后位置完全不变
    await tester.tap(find.byKey(const Key('find-companions')));
    await tester.pumpAndSettle();

    final companionTitle = find.descendant(
      of: find.byType(CompanionsScreen),
      matching: find.text('陪玩大厅'),
    );
    final companionFilter = find.byKey(const Key('companions-filter-panel'));
    final firstCompanionCard = find.byKey(const Key('companion-coach-1'));

    final initialCompanionTitleRect = tester.getRect(companionTitle);
    final initialCompanionFilterRect = tester.getRect(companionFilter);
    final initialFirstCompanionRect = tester.getRect(firstCompanionCard);

    await tester.drag(
      find.byKey(const PageStorageKey('companions-scroll')),
      const Offset(0, -240),
    );
    await tester.pumpAndSettle();

    expect(tester.getRect(companionTitle), initialCompanionTitleRect);
    expect(tester.getRect(companionFilter), initialCompanionFilterRect);
    final companionScroll = tester.widget<CustomScrollView>(
      find.byKey(const PageStorageKey('companions-scroll')),
    );
    expect(companionScroll.controller?.offset, greaterThan(0));
    if (firstCompanionCard.evaluate().isNotEmpty) {
      expect(
        tester.getRect(firstCompanionCard).top,
        lessThan(initialFirstCompanionRect.top),
      );
    }
    expect(tester.takeException(), isNull);
  });
}
