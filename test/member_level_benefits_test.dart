import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:origin_club/core/app_state.dart';
import 'package:origin_club/core/theme.dart';
import 'package:origin_club/features/wallet/member_level_visual.dart';
import 'package:origin_club/features/wallet/membership_models.dart';
import 'package:origin_club/screens/benefits_screen.dart';
import 'package:origin_club/screens/profile_screen.dart';
import 'package:origin_club/widgets/member_level_icon.dart';
import 'package:origin_club/widgets/member_level_widgets.dart';

import 'support/checkout_fixture.dart';

void main() {
  test('resolveMemberBadgeHex 与 deriveMemberMetallicPalette 对齐 PC 动态色板逻辑', () {
    expect(resolveMemberBadgeHex('#2FA882', 1), '#2fa882');
    expect(resolveMemberBadgeHex(' #C95C72 ', 4), '#c95c72');
    expect(resolveMemberBadgeHex('invalid', 0), '#8c8c8c');
    expect(resolveMemberBadgeHex('', 2), '#b7791f');
    expect(resolveMemberBadgeHex(null, 9), '#b7791f');

    final emerald = deriveMemberMetallicPalette('#2fa882', 1);
    expect(emerald.isObsidian, isFalse);
    expect(emerald.baseHex, '#2fa882');
    expect(emerald.specular, isNot(emerald.dark));

    final gray = deriveMemberMetallicPalette('#8c8c8c', 0);
    expect(gray.isObsidian, isFalse);
    expect(colorToHexForTest(gray.lightText), '#475467');

    final warmObsidian = deriveMemberMetallicPalette('#1a1610', 8);
    expect(warmObsidian.isObsidian, isTrue);

    final coolObsidian = deriveMemberMetallicPalette('#10192b', 6);
    expect(coolObsidian.isObsidian, isTrue);
    expect(coolObsidian.highlight, isNot(warmObsidian.highlight));
  });

  test('resolveMemberOrnament 动态适配尺寸、普通用户、相对阶梯与满级', () {
    expect(
      resolveMemberOrnament(
        levelCode: 10,
        levelRank: 10,
        isMaxLevel: true,
        size: 16,
      ),
      0,
    );
    expect(resolveMemberOrnament(levelCode: 0, levelRank: 0, size: 32), 0);
    expect(
      resolveMemberOrnament(
        levelCode: 2,
        levelRank: 2,
        isMaxLevel: true,
        size: 28,
      ),
      3,
    );
    expect(
      resolveMemberOrnament(
        levelCode: 2,
        levelRank: 10,
        tierIndex: 1,
        paidLevelCount: 3,
        size: 28,
      ),
      1,
    );
    expect(
      resolveMemberOrnament(
        levelCode: 5,
        levelRank: 25,
        tierIndex: 2,
        paidLevelCount: 3,
        size: 28,
      ),
      2,
    );
    expect(
      resolveMemberOrnament(
        levelCode: 9,
        levelRank: 80,
        tierIndex: 3,
        paidLevelCount: 3,
        size: 28,
      ),
      3,
    );
    expect(resolveMemberOrnament(levelCode: 1, levelRank: 1, size: 28), 1);
    expect(resolveMemberOrnament(levelCode: 2, levelRank: 2, size: 28), 2);
    expect(resolveMemberOrnament(levelCode: 12, levelRank: 12, size: 28), 3);
  });

  test('MemberBenefits 精确计算成长值差额、百分比与折扣格式化', () {
    expect(MemberBenefits.points('15025'), '150.25');
    expect(MemberBenefits.growthGap('20000', '15025'), '49.75');
    expect(MemberBenefits.growthGap('100000', '7750.50'), '922.495');
    expect(MemberBenefits.formatDiscount(9000), '9');
    expect(MemberBenefits.formatDiscount(9500), '9.5');
    expect(MemberBenefits.orderDiscountLabel(10000), isNull);

    const minimal = MemberBenefits(
      '1星',
      '1星',
      [],
      '2星',
      growthFen: '10',
      thresholdFen: '200000',
      levelCode: 1,
    );
    expect(minimal.hasMinimalProgress, isTrue);
    expect(minimal.percentLabel, '<1%');
  });

  testWidgets('MemberLevelIcon 与 MemberBadge 支持各尺寸渲染及普通等级隐藏策略', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: OriginTheme.dark(),
        home: const Scaffold(
          body: Column(
            children: [
              MemberBadge(
                member: MemberIdentityInfo(
                  levelCode: 0,
                  badgeText: '普通',
                  badgeColor: '#8c8c8c',
                ),
              ),
              MemberBadge(
                member: MemberIdentityInfo(
                  levelCode: 3,
                  levelRank: 3,
                  name: '星耀会员',
                  badgeText: '星耀',
                  badgeColor: '#c18a30',
                ),
              ),
              MemberLevelIcon(
                badgeColor: '#1a1610',
                levelCode: 8,
                isMaxLevel: true,
                size: 50,
                shimmer: false,
              ),
              MemberLevelIcon(badgeColor: '#2fa882', levelCode: 1, size: 16),
            ],
          ),
        ),
      ),
    );
    expect(find.text('普通'), findsNothing);
    expect(find.text('星耀'), findsOneWidget);
    expect(find.byType(MemberLevelIcon), findsNWidgets(3));
    expect(tester.takeException(), isNull);
  });

  testWidgets('玩家端等级概览与权益详情与 PC 端一致并展示 V 盾 Logo 图标', (tester) async {
    Future<void> openForWidth(double width) async {
      tester.view.physicalSize = Size(width, 900);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);

      final transport = CheckoutTransport(
        (r) => switch (r.path) {
          '/client/account/user/me' => {
            'id': '20',
            'nickname': '林小川',
            'mobile': '13800000000',
          },
          '/client/account/wallet/summary' => {
            'availableBalance': 120,
            'fundName': '原石',
          },
          '/client/membership/home-overview' => {'totalCount': 0, 'deck': []},
          '/client/membership/summary' => {
            'summary': {
              'levelCode': 2,
              'levelRank': 2,
              'name': '星耀会员',
              'badgeText': '星耀',
              'badgeColor': '#c18a30',
              'tierIndex': 2,
              'paidLevelCount': 3,
              'growthExactFen': '15025',
              'nextThresholdExactFen': '20000',
            },
            'discountBps': 9000,
            'dispatchPriority': 10,
            'gameBenefits': [
              {'gameId': 'g1', 'instruction': '每局结束复盘并给出建议'},
            ],
            'customerQrImage': {
              'url': 'https://example.invalid/customer-qr.png',
              'caption': '专属客服微信',
            },
            'managerQrImage': {
              'url': 'https://example.invalid/manager-qr.png',
              'caption': '店长微信',
            },
            'nextLevel': {
              'levelCode': 3,
              'levelRank': 3,
              'name': '王者',
              'badgeText': '王者',
              'badgeColor': '#1a1610',
              'tierIndex': 3,
              'paidLevelCount': 3,
              'thresholdExactFen': '20000',
              'discountBps': 8000,
              'dispatchPriority': 20,
              'gameBenefits': [
                {'gameId': 'g2', 'instruction': '优先匹配金牌导师'},
              ],
              'customerContact': true,
              'managerContact': true,
            },
          },
          _ => throw StateError('Unexpected ${r.path}'),
        },
      );

      final state = checkoutState(transport);
      addTearDown(state.dispose);

      await tester.pumpWidget(
        ClubScope(
          notifier: state,
          child: MaterialApp(
            key: ValueKey(width),
            theme: OriginTheme.dark(),
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context).copyWith(disableAnimations: true),
              child: child!,
            ),
            home: Scaffold(
              body: ProfileScreen(onOrders: () {}, onSupport: () {}),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // 资料头展示 MemberBadge（V 盾 Logo + 星耀）
      expect(find.text('星耀'), findsOneWidget);

      // 概览卡对齐 PC：星耀会员 + 订单 9 折 + 优先派单 + 成长进度 + 专属客服/店长之友
      expect(find.text('星耀会员'), findsOneWidget);
      expect(find.text('订单 9 折'), findsOneWidget);
      expect(find.text('优先派单'), findsOneWidget);
      expect(find.text('成长值 150.25 / 200'), findsOneWidget);
      expect(find.text('距王者还差 49.75 点 · 75%'), findsOneWidget);
      expect(find.text('专属客服'), findsOneWidget);
      expect(find.text('店长之友'), findsOneWidget);
      expect(find.byType(MemberLevelIcon), findsWidgets);

      // 打开专属客服二维码弹窗
      await tester.tap(find.text('专属客服'));
      await tester.pumpAndSettle();
      expect(find.text('专属客服微信'), findsOneWidget);
      await tester.tap(find.text('关闭'));
      await tester.pumpAndSettle();

      // 进入权益详情页
      await tester.tap(find.text('权益详情'));
      await tester.pumpAndSettle();

      expect(find.text('Lv.2'), findsOneWidget);
      expect(find.text('当前成长值 150.25 点'), findsOneWidget);
      expect(find.text('升级门槛 200 点'), findsOneWidget);
      expect(find.text('已达成 75% · 下一级 王者'), findsOneWidget);
      expect(find.text('当前等级'), findsOneWidget);
      expect(find.text('当前等级权益 · 共 6 项'), findsOneWidget);
      expect(find.text('专属身份标识'), findsNWidgets(2));
      expect(find.text('9折'), findsOneWidget);
      expect(find.text('生效中'), findsOneWidget);
      expect(find.text('每局结束复盘并给出建议'), findsOneWidget);
      expect(find.text('王者'), findsNWidgets(2));
      expect(find.text('升级解锁'), findsOneWidget);
      expect(find.text('还差 49.75 点 · 门槛 200 点'), findsOneWidget);
      expect(find.text('订单 8 折'), findsOneWidget);
      expect(find.text('8折'), findsOneWidget);
      expect(find.text('优先匹配金牌导师'), findsOneWidget);
      expect(
        find.text('订单完成或赠礼后自动累计成长值，每消费 1 元本金计 1 点'),
        findsOneWidget,
      );
      expect(tester.takeException(), isNull);
    }

    await openForWidth(320);
    await openForWidth(600);
  });

  testWidgets('基础会员（无权益）与满级会员在权益详情页均与 PC 一致', (tester) async {
    Future<void> pumpBenefits(MemberBenefits data) async {
      await tester.pumpWidget(
        ClubScope(
          notifier: ClubState(),
          child: MaterialApp(
            key: ValueKey(data.levelCode),
            theme: OriginTheme.dark(),
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context).copyWith(disableAnimations: true),
              child: child!,
            ),
            home: BenefitsScreen(initial: Future.value(data)),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    await pumpBenefits(MemberBenefits.demo);
    expect(find.text('普通玩家（演示）'), findsWidgets);
    expect(find.text('Lv.0'), findsOneWidget);
    expect(find.text('基础俱乐部服务'), findsOneWidget);
    expect(find.text('成长值自动累计'), findsOneWidget);
    expect(find.text('暂未解锁会员专属权益'), findsOneWidget);
    expect(find.text('1星会员'), findsOneWidget);
    expect(find.text('升级解锁'), findsOneWidget);

    await pumpBenefits(
      const MemberBenefits(
        '黑曜至尊',
        '至尊',
        ['订单 8 折', '优先派单'],
        '',
        growthFen: '500000',
        levelCode: 6,
        levelRank: 6,
        badgeColor: '#1a1610',
        tierIndex: 6,
        paidLevelCount: 6,
        discountBps: 8000,
        dispatchPriority: 30,
      ),
    );
    expect(find.text('已达最高等级'), findsOneWidget);
    expect(find.text('已解锁全部尊享等级礼遇'), findsOneWidget);
    expect(find.text('满级尊享 · 100%'), findsOneWidget);
    expect(find.text('当前已享权益'), findsOneWidget);
    expect(find.text('共 3 项生效中'), findsOneWidget);
    expect(find.text('升级解锁'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
