import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:origin_club/core/app_state.dart';
import 'package:origin_club/core/companion_workspace_models.dart';
import 'package:origin_club/core/mock_data.dart';
import 'package:origin_club/core/models.dart';
import 'package:origin_club/core/theme.dart';
import 'package:origin_club/core/voice_room_models.dart';
import 'package:origin_club/main.dart';
import 'package:origin_club/screens/order_detail_screen.dart';

void main() {
  testWidgets('首页展示品牌、右上角余额和主导航', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const OriginClubApp());
    await tester.pumpAndSettle();

    expect(find.text('起源电竞'), findsOneWidget);
    expect(find.byKey(const Key('home-balance-entry')), findsOneWidget);
    expect(find.text('钻石余额'), findsOneWidget);
    expect(find.text('3480'), findsOneWidget);
    expect(find.text('充值'), findsNothing);
    expect(find.text('客服'), findsNothing);
    expect(find.text('APP'), findsNothing);
    expect(find.text('今晚开黑'), findsNothing);
    expect(find.text('推荐服务'), findsOneWidget);
    expect(find.byKey(const Key('home-screen-tab-1')), findsOneWidget);
    expect(find.text('心愿匹配'), findsOneWidget);
    for (final label in ['首页', '找陪玩', '订单', '我的']) {
      expect(find.text(label), findsOneWidget);
    }
    expect(find.byKey(const Key('tab-profile')), findsOneWidget);
  });

  testWidgets('首页次屏心愿匹配入口可以进入陪玩页', (tester) async {
    tester.view.physicalSize = const Size(375, 812);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const OriginClubApp());
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('home-screen-tab-1')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 650));
    await tester.tap(find.byKey(const Key('home-all-companions-action')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('companions-search')), findsOneWidget);
  });

  testWidgets('可以切换到服务和我的页面', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const OriginClubApp());
    await tester.tap(find.byKey(const Key('tab-find')));
    await tester.pumpAndSettle();
    expect(find.text('选择适合你的服务'), findsOneWidget);

    await tester.tap(find.byKey(const Key('tab-find')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('find-companions')));
    await tester.pumpAndSettle();
    expect(find.text('陪玩大厅'), findsOneWidget);

    await tester.tap(find.byKey(const Key('tab-orders')));
    await tester.pumpAndSettle();
    expect(find.text('我的订单'), findsOneWidget);

    await tester.tap(find.byKey(const Key('tab-profile')));
    await tester.pumpAndSettle();
    expect(find.text('星际旅人'), findsOneWidget);
    expect(find.textContaining('3480'), findsWidgets);
  });

  testWidgets('陪玩我的页面与玩家端保持相同信息结构', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const OriginClubApp());
    await tester.tap(find.byKey(const Key('tab-profile')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('身份'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('switch-to-companion')));
    await tester.pumpAndSettle();

    expect(find.text('陪玩身份、收入账户与工作设置'), findsOneWidget);
    expect(find.text('身份与工作区'), findsOneWidget);
    expect(find.text('收入账户'), findsOneWidget);
    expect(find.text('我的工作'), findsOneWidget);
    expect(find.text('账户与支持'), findsOneWidget);
    expect(find.text('主页预览'), findsNothing);
    expect(find.text('起源电竞'), findsNothing);
    expect(find.byKey(const Key('switch-to-player-header')), findsNothing);

    await tester.tap(find.byKey(const Key('switch-to-player-profile')));
    await tester.pumpAndSettle();
    expect(find.text('编辑资料'), findsOneWidget);
    expect(find.text('会员等级'), findsOneWidget);
  });

  testWidgets('陪玩各主页面使用统一标题且角色切换只在我的页面', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const OriginClubApp());
    await tester.tap(find.byKey(const Key('tab-profile')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('身份'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('switch-to-companion')));
    await tester.pumpAndSettle();

    await tester.tap(find.byKey(const Key('companion-tab-0')));
    await tester.pumpAndSettle();
    expect(find.text('查看实时邀约与公共订单'), findsOneWidget);
    expect(find.byKey(const Key('switch-to-player-profile')), findsNothing);

    await tester.tap(find.byKey(const Key('companion-tab-1')));
    await tester.pumpAndSettle();
    expect(find.text('按订单阶段处理确认、服务和历史记录'), findsOneWidget);

    await tester.tap(find.byKey(const Key('companion-tab-2')));
    await tester.pumpAndSettle();
    expect(find.text('查看结算、提现与服务单价'), findsOneWidget);
  });

  testWidgets('订单状态使用分段标签切换和筛选', (tester) async {
    tester.view.physicalSize = const Size(375, 812);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const OriginClubApp());
    await tester.tap(find.byKey(const Key('tab-orders')));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('order-filter-all')), findsOneWidget);
    expect(find.text('OY202607260018'), findsOneWidget);

    await tester.tap(find.byKey(const Key('order-filter-completed')));
    await tester.pumpAndSettle();

    expect(find.text('OY202607200034'), findsOneWidget);
    expect(find.text('OY202607260018'), findsNothing);
  });

  testWidgets('可以从服务大厅进入服务详情', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const OriginClubApp());
    await tester.tap(find.byKey(const Key('tab-find')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Apex 英雄战术陪练'));
    await tester.pumpAndSettle();

    expect(find.text('服务详情'), findsOneWidget);
    expect(find.text('选择服务规格'), findsOneWidget);
    expect(find.text('填写需求'), findsOneWidget);
  });

  testWidgets('待支付订单可以进入支付确认', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(const OriginClubApp());
    await tester.tap(find.byKey(const Key('tab-orders')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('去支付'));
    await tester.pumpAndSettle();

    expect(find.text('确认支付'), findsOneWidget);
    expect(find.text('余额支付'), findsOneWidget);
    expect(find.text('支付 188 钻石'), findsOneWidget);
  });

  testWidgets('订单详情展示全部 8 步流程和当前步骤', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final state = ClubState();
    final order = MockData.orders.firstWhere(
      (item) => item.id == 'ord-reviewing',
    );

    await tester.pumpWidget(
      ClubScope(
        notifier: state,
        child: MaterialApp(
          theme: OriginTheme.dark(),
          home: OrderDetailScreen(order: order),
        ),
      ),
    );
    await tester.pumpAndSettle();

    for (final title in [
      '订单已提交',
      '客服确认',
      '陪玩确认',
      '玩家支付',
      '支付成功，待开始',
      '服务中',
      '待验收',
      '已完成',
    ]) {
      expect(find.text(title), findsOneWidget);
    }
    expect(
      find.byKey(const Key('order-progress-step-0-completed')),
      findsOneWidget,
    );
    expect(
      find.byKey(const Key('order-progress-step-1-current')),
      findsOneWidget,
    );
    expect(
      find.byKey(const Key('order-progress-step-2-upcoming')),
      findsOneWidget,
    );
    expect(
      find.byKey(const Key('order-progress-current-label')),
      findsOneWidget,
    );
    expect(find.byIcon(Icons.check_rounded), findsOneWidget);
  });

  testWidgets('支付后订单当前进度进入待开始', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final state = ClubState();
    final order = MockData.orders.firstWhere(
      (item) => item.id == 'ord-payment-pending',
    );
    expect(state.pay(order.id, order.amount), isTrue);

    await tester.pumpWidget(
      ClubScope(
        notifier: state,
        child: MaterialApp(
          theme: OriginTheme.dark(),
          home: OrderDetailScreen(order: order),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      find.byKey(const Key('order-progress-step-4-current')),
      findsOneWidget,
    );
    expect(find.byIcon(Icons.check_rounded), findsNWidgets(4));
  });

  testWidgets('已完成订单的 8 个步骤全部打勾', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final state = ClubState();
    final order = MockData.orders.firstWhere(
      (item) => item.id == 'ord-completed',
    );

    await tester.pumpWidget(
      ClubScope(
        notifier: state,
        child: MaterialApp(
          theme: OriginTheme.dark(),
          home: OrderDetailScreen(order: order),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      find.byKey(const Key('order-progress-step-7-completed')),
      findsOneWidget,
    );
    expect(find.byIcon(Icons.check_rounded), findsNWidgets(8));
    expect(
      find.byKey(const Key('order-progress-current-label')),
      findsOneWidget,
    );
  });

  testWidgets('待验收订单确认通过后可以评价', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final state = ClubState();
    final order = MockData.orders.firstWhere(
      (item) => item.id == 'ord-acceptance',
    );

    await tester.pumpWidget(
      ClubScope(
        notifier: state,
        child: MaterialApp(
          theme: OriginTheme.dark(),
          home: OrderDetailScreen(order: order),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('accept-order-button')), findsOneWidget);
    expect(find.byKey(const Key('review-order-button')), findsNothing);

    await tester.tap(find.byKey(const Key('accept-order-button')));
    await tester.pumpAndSettle();
    expect(find.text('确认验收通过？'), findsOneWidget);
    await tester.tap(find.byKey(const Key('confirm-acceptance-button')));
    await tester.pumpAndSettle();

    expect(state.isOrderAccepted(order.id), isTrue);
    expect(find.text('已完成'), findsNWidgets(2));
    expect(find.byIcon(Icons.check_rounded), findsNWidgets(8));
    expect(find.byKey(const Key('review-order-button')), findsOneWidget);

    await tester.tap(find.byKey(const Key('review-order-button')));
    await tester.pumpAndSettle();
    expect(find.text('服务评分'), findsOneWidget);
    await tester.tap(find.byKey(const Key('review-rating-5')));
    await tester.enterText(
      find.byKey(const Key('review-comment-field')),
      '复盘重点清晰，建议很实用。',
    );
    await tester.tap(find.byKey(const Key('submit-review-button')));
    await tester.pumpAndSettle();

    expect(state.orderReviewFor(order.id)?.rating, 5);
    await tester.scrollUntilVisible(
      find.byKey(const Key('order-review-summary')),
      300,
      scrollable: find.byType(Scrollable).first,
    );
    expect(find.byKey(const Key('order-review-summary')), findsOneWidget);
    expect(find.text('复盘重点清晰，建议很实用。'), findsOneWidget);
    expect(find.byKey(const Key('review-order-button')), findsNothing);
  });

  test('订单必须先验收才能评价', () {
    final state = ClubState();
    final order = MockData.orders.firstWhere(
      (item) => item.id == 'ord-acceptance',
    );

    expect(state.submitOrderReview(order, rating: 5, comment: ''), isFalse);
    expect(state.acceptOrder(order), isTrue);
    expect(state.submitOrderReview(order, rating: 5, comment: '体验很好'), isTrue);
    expect(state.orderReviewFor(order.id)?.comment, '体验很好');
  });

  test('钱包充值和支付状态保持一致', () {
    final state = ClubState();
    state.recharge(1000);
    expect(state.balance, 4480);
    expect(state.pay('order-1', 188), isTrue);
    expect(state.balance, 4292);
    expect(state.pay('order-1', 188), isTrue);
    expect(state.balance, 4292);
  });

  testWidgets('玩家可选择预约时段并发起可收起的售前语音', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final state = ClubState();

    await tester.pumpWidget(OriginClubApp(state: state));
    await tester.tap(find.byKey(const Key('tab-find')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('find-companions')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('阿杰').first);
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('booking-instant')), findsOneWidget);
    expect(find.byKey(const Key('booking-scheduled')), findsOneWidget);
    await tester.tap(find.byKey(const Key('booking-scheduled')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('booking-slot-0')), findsOneWidget);

    await tester.tap(find.byKey(const Key('presale-voice-button')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.text('售前语音室'), findsOneWidget);
    expect(find.byKey(const Key('minimize-voice-room')), findsOneWidget);
    expect(
      state.companionWorkOrders.first.stage,
      CompanionOrderStage.interview,
    );

    await tester.tap(find.byKey(const Key('minimize-voice-room')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(state.voiceRoomMinimized, isTrue);
    expect(find.byKey(const Key('voice-room-floating-bubble')), findsOneWidget);

    Navigator.of(tester.element(find.byKey(const Key('presale-voice-button'))))
        .pop();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(find.byKey(const Key('voice-room-floating-bubble')), findsOneWidget);

    await tester.tap(find.byKey(const Key('tab-profile')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.text('身份'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.byKey(const Key('switch-to-companion')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    await tester.tap(find.byKey(const Key('companion-tab-0')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    final inviteCard = find.byKey(
      const Key('interview-card-player-interview-1'),
    );
    expect(inviteCard, findsOneWidget);
    await tester.tap(
      find.descendant(of: inviteCard, matching: find.text('接受并进语音')),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(state.activeVoiceRoom?.companionJoined, isTrue);
    expect(find.text('陪玩已加入，正在沟通'), findsOneWidget);
  });

  testWidgets('待开始订单详情可以进入订单房', (tester) async {
    tester.view.physicalSize = const Size(375, 812);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final state = ClubState();
    const order = ClubOrder(
      id: 'ord-ready',
      number: 'OY-READY',
      serviceName: '测试护航',
      skuName: '标准',
      status: '待开始',
      description: '支付已确认，陪玩将在开始前与你确认服务安排。',
      appointment: '立即开始',
      amount: 1,
      action: '进入订单房',
      tone: OrderTone.success,
      updatedAt: '今天',
      timeline: [],
    );

    await tester.pumpWidget(
      ClubScope(
        notifier: state,
        child: MaterialApp(
          theme: OriginTheme.dark(),
          home: OrderDetailScreen(order: order),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('enter-order-room-button')), findsOneWidget);

    await tester.tap(find.byKey(const Key('enter-order-room-button')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(state.activeVoiceRoom?.kind, VoiceRoomKind.order);
    expect(find.text('订单语音室'), findsOneWidget);
  });

  testWidgets('进行中订单语音右上角 X 最小化为圆形浮球，退出房间弹出确认弹框', (tester) async {
    tester.view.physicalSize = const Size(375, 812);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final state = ClubState();

    await tester.pumpWidget(OriginClubApp(state: state));
    await tester.tap(find.byKey(const Key('tab-orders')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('order-filter-active')));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('OY202607240008'),
      260,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('OY202607240008'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('进入订单语音室'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));

    expect(state.activeVoiceRoom?.kind, VoiceRoomKind.order);
    expect(find.byKey(const Key('minimize-voice-room')), findsOneWidget);

    await tester.tap(find.byKey(const Key('minimize-voice-room')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(state.activeVoiceRoom, isNotNull);
    expect(state.voiceRoomMinimized, isTrue);
    expect(find.text('订单详情'), findsOneWidget);
    expect(find.byKey(const Key('voice-room-floating-bubble')), findsOneWidget);

    await tester.tap(find.byKey(const Key('voice-room-floating-bubble')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 400));
    expect(state.voiceRoomMinimized, isFalse);
    expect(find.text('订单语音室'), findsOneWidget);

    await tester.tap(find.byKey(const Key('voice-end-button')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    expect(find.byKey(const Key('voice-exit-dialog')), findsOneWidget);
    expect(find.text('最小化房间'), findsOneWidget);
    expect(find.byKey(const Key('voice-exit-dialog-leave')), findsOneWidget);

    await tester.tap(find.byKey(const Key('voice-exit-dialog-leave')));
    await tester.pumpAndSettle();
    expect(state.activeVoiceRoom, isNull);
    expect(find.byKey(const Key('voice-room-floating-bubble')), findsNothing);
    expect(find.text('订单详情'), findsOneWidget);
    expect(find.text('进入订单语音室'), findsOneWidget);
  });

  test('订单语音在状态层支持最小化并保持激活会话', () {
    final state = ClubState();
    final order = MockData.orders.firstWhere(
      (item) => item.id == 'ord-in-service',
    );
    state.startPlayerOrderVoice(order);

    expect(state.activeVoiceRoom?.kind, VoiceRoomKind.order);
    expect(state.minimizeVoiceRoom(), isTrue);
    expect(state.voiceRoomMinimized, isTrue);
    expect(state.hasMinimizedVoiceBubble, isTrue);
    expect(state.hasMinimizedChatVoice, isFalse);
    expect(state.activeVoiceRoom, isNotNull);
  });
}
