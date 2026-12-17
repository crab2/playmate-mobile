import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:origin_club/core/app_state.dart';
import 'package:origin_club/core/theme.dart';
import 'package:origin_club/core/voice_room_models.dart';
import 'package:origin_club/features/auth/auth_models.dart';
import 'package:origin_club/features/orders/room_models.dart';
import 'package:origin_club/screens/voice_room_screen.dart';
import 'package:origin_club/widgets/voice_room_aurora_backdrop.dart';

void main() {
  VoiceRoomAuroraPainter findPainter(WidgetTester tester) {
    final paintFinder = find.byKey(const Key('voice-room-aurora-paint'));
    expect(paintFinder, findsOneWidget);
    final customPaint = tester.widget<CustomPaint>(paintFinder);
    expect(customPaint.painter, isA<VoiceRoomAuroraPainter>());
    return customPaint.painter! as VoiceRoomAuroraPainter;
  }

  testWidgets('Gemini 风格流光背景随时间持续平滑推进相位并无缝循环', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: VoiceRoomAuroraBackdrop(voiceOnline: true, speakingCount: 1),
        ),
      ),
    );
    await tester.pump();

    final painter = findPainter(tester);
    final phase0 = painter.currentPhase;

    await tester.pump(const Duration(milliseconds: 2800));
    final phase1 = painter.currentPhase;
    expect(phase1, isNot(closeTo(phase0, 0.01)));

    // 跨过整周期（14s）后无缝回绕且无异常。
    await tester.pump(const Duration(seconds: 14));
    expect(painter.currentPhase, inInclusiveRange(0.0, 1.0));
    expect(tester.takeException(), isNull);
  });

  testWidgets('流光能量随语音在线状态与发言人数平滑响应', (tester) async {
    Future<void> mount({required bool online, required int speaking}) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: VoiceRoomAuroraBackdrop(
              voiceOnline: online,
              speakingCount: speaking,
            ),
          ),
        ),
      );
    }

    await mount(online: false, speaking: 0);
    await tester.pump();
    final painter = findPainter(tester);
    final idleEnergy = painter.currentEnergy;
    expect(idleEnergy, closeTo(0.48, 0.02));

    await mount(online: true, speaking: 0);
    await tester.pump(const Duration(milliseconds: 700));
    final onlineEnergy = painter.currentEnergy;
    expect(onlineEnergy, greaterThan(idleEnergy));
    expect(onlineEnergy, closeTo(0.76, 0.03));

    await mount(online: true, speaking: 2);
    await tester.pump(const Duration(milliseconds: 700));
    final speakingEnergy = painter.currentEnergy;
    expect(speakingEnergy, greaterThan(onlineEnergy));
    expect(speakingEnergy, closeTo(1.0, 0.02));
  });

  testWidgets('开启系统减少动态效果后停止持续动画并支持 pumpAndSettle', (tester) async {
    await tester.pumpWidget(
      const MediaQuery(
        data: MediaQueryData(disableAnimations: true),
        child: MaterialApp(
          home: Scaffold(
            body: VoiceRoomAuroraBackdrop(voiceOnline: true, speakingCount: 1),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final painter = findPainter(tester);
    final staticPhase = painter.currentPhase;
    await tester.pump(const Duration(seconds: 3));
    expect(painter.currentPhase, closeTo(staticPhase, 0.0001));
    expect(tester.takeException(), isNull);
  });

  testWidgets('退后台暂停流光动画，回到前台自动恢复', (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Scaffold(
          body: VoiceRoomAuroraBackdrop(voiceOnline: true, speakingCount: 1),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 1000));
    final painter = findPainter(tester);
    final activePhase = painter.currentPhase;
    expect(activePhase, greaterThan(0.16));

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    await tester.pump(const Duration(seconds: 3));
    expect(painter.currentPhase, closeTo(activePhase, 0.0001));

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 2000));
    expect(painter.currentPhase, greaterThan(activePhase + 0.1));
  });

  testWidgets('VoiceRoomScreen 集成流光背景且在窄屏手机与桌面宽屏均正常渲染', (
    tester,
  ) async {
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    tester.view.devicePixelRatio = 1.0;

    final state = ClubState()
      ..voicePhase = 'connected'
      ..voiceStatusLabel = '语音已连接'
      ..currentUser = const CurrentAccount(
        id: 'player-1',
        mobile: '13800000000',
        identityCodes: ['PLAYER'],
        nickname: 'fD.',
        avatarUrl: '',
        enabled: true,
        realname: true,
        playmate: false,
      )
      ..activeOrderRoom = const OrderRoomSnapshot(
        id: 'room-1',
        name: '订单履约房',
        chatRoomId: 'chat-1',
        orderId: 'order-1',
        members: [
          OrderRoomMember(
            userId: 'player-1',
            name: 'fD.',
            role: '玩家',
            voiceOnline: true,
          ),
          OrderRoomMember(
            userId: 'playmate-1',
            name: '牧马人',
            role: '陪玩',
            voiceOnline: true,
          ),
        ],
      )
      ..activeVoiceRoom = VoiceRoomSession(
        id: 'room-1',
        kind: VoiceRoomKind.order,
        playerName: 'fD.',
        companionId: 'playmate-1',
        companionName: '牧马人',
        companionAvatarAsset: '',
        startedAt: DateTime.now(),
        companionJoined: true,
        orderNumber: 'ORD-1',
        roomId: 'room-1',
        chatRoomId: 'chat-1',
        live: true,
      );
    addTearDown(state.dispose);

    for (final size in const [
      Size(320, 740),
      Size(390, 844),
      Size(1280, 900),
    ]) {
      tester.view.physicalSize = size;
      await tester.pumpWidget(
        ClubScope(
          notifier: state,
          child: MaterialApp(
            theme: OriginTheme.dark().copyWith(platform: TargetPlatform.iOS),
            home: const VoiceRoomScreen(),
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 500));

      final backdrop = tester.widget<VoiceRoomAuroraBackdrop>(
        find.byType(VoiceRoomAuroraBackdrop),
      );
      expect(backdrop.animate, isFalse);
      final phase = findPainter(tester).currentPhase;
      await tester.pump(const Duration(seconds: 2));
      expect(findPainter(tester).currentPhase, phase);
      expect(backdrop.voiceOnline, isTrue);
      expect(backdrop.speakingCount, 2);
      expect(tester.takeException(), isNull);
    }
  });
}
