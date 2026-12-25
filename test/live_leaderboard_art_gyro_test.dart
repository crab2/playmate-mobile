import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:origin_club/core/app_state.dart';
import 'package:origin_club/screens/live_leaderboard_screen.dart';
import 'package:origin_club/widgets/backdrop/backdrop_gyro_sample.dart';

import 'support/checkout_fixture.dart';

Map<String, dynamic> _strategyPayload() => {
  'id': 'strategy-s5',
  'displayTitle': 'S5赛季榜',
  'subtitle': '按自然周期实时统计俱乐部成绩',
  'topN': 10,
  'displayMode': 'EXACT',
  'periods': [
    {'code': 'DAY', 'name': '日榜', 'sort': 1},
    {'code': 'WEEK', 'name': '周榜', 'sort': 2},
    {'code': 'MONTH', 'name': '月榜', 'sort': 3},
  ],
  'tracks': [
    {'code': 'HONOR', 'name': '王牌榜', 'subjectType': 'PLAYER', 'sort': 1},
    {
      'code': 'GIFT_POPULARITY',
      'name': '星光榜',
      'subjectType': 'PLAYMATE',
      'sort': 2,
    },
    {
      'code': 'SERVICE_HEAT',
      'name': '战报榜',
      'subjectType': 'PLAYMATE',
      'sort': 3,
    },
    {
      'code': 'REPUTATION',
      'name': '勋章榜',
      'subjectType': 'PLAYMATE',
      'sort': 4,
    },
  ],
};

Map<String, dynamic> _periodBoardsPayload(String periodType) => {
  'periodType': periodType,
  'leaderboards': [
    for (final track in const [
      ('HONOR', '王牌榜', 'PLAYER', '10,000 原石'),
      ('GIFT_POPULARITY', '星光榜', 'PLAYMATE', '8,600 能量币'),
      ('SERVICE_HEAT', '战报榜', 'PLAYMATE', '36 单'),
      ('REPUTATION', '勋章榜', 'PLAYMATE', '99.6% 好评'),
    ])
      {
        'periodType': periodType,
        'periodName': periodType == 'WEEK' ? '周榜' : '日榜',
        'trackCode': track.$1,
        'trackName': track.$2,
        'ruleSummary': '${track.$2}自然周期统计规则',
        'asOf': '2026-12-25T10:23:00+08:00',
        'rows': {
          'total': 4,
          'list': [
            {
              'publicRank': 1,
              'subjectType': track.$3,
              'playmateProfileId': track.$3 == 'PLAYMATE' ? 'pm-1' : '',
              'displayName': '与光同行',
              'metricText': track.$4,
            },
            {
              'publicRank': 2,
              'subjectType': track.$3,
              'playmateProfileId': track.$3 == 'PLAYMATE' ? 'pm-2' : '',
              'displayName': '猫咪散步',
              'metricText': '2,440',
            },
            {
              'publicRank': 3,
              'subjectType': track.$3,
              'playmateProfileId': track.$3 == 'PLAYMATE' ? 'pm-3' : '',
              'displayName': '无谓',
              'metricText': '848',
            },
            {
              'publicRank': 4,
              'subjectType': track.$3,
              'playmateProfileId': track.$3 == 'PLAYMATE' ? 'pm-4' : '',
              'displayName': '跑刀小能手',
              'metricText': '40',
            },
          ],
        },
      },
  ],
};

ClubState _buildState() {
  final transport = CheckoutTransport((r) {
    return switch (r.path) {
      '/client/leaderboard/summary' => {
        'configured': true,
        'asOf': '2026-12-25T10:23:00+08:00',
        'strategy': _strategyPayload(),
        'leaderboards': const [],
      },
      '/client/leaderboard/period' => _periodBoardsPayload(
        r.query['periodType']?.toString() ?? 'WEEK',
      ),
      _ => throw StateError('Unexpected path: ${r.path}'),
    };
  });
  return checkoutState(transport)
    ..playerCurrencyName = '原石'
    ..providerCurrencyName = '能量币';
}

void main() {
  testWidgets('四大榜单切换时分别渲染独立矢量美术风格，且无布局异常', (tester) async {
    final state = _buildState();
    addTearDown(state.dispose);

    await tester.pumpWidget(
      ClubScope(
        notifier: state,
        child: const MaterialApp(home: LiveLeaderboardScreen()),
      ),
    );
    await tester.pumpAndSettle();

    // 默认王牌榜：金耀殿堂
    expect(
      find.byKey(const Key('live-leaderboard-art-imperialGold')),
      findsOneWidget,
    );

    // 切换星光榜：星穹流彩
    await tester.tap(
      find.byKey(const Key('live-leaderboard-track-GIFT_POPULARITY')),
    );
    await tester.pumpAndSettle();
    expect(
      find.byKey(const Key('live-leaderboard-art-astralPrism')),
      findsOneWidget,
    );

    // 切换战报榜：疾风脉冲
    await tester.tap(
      find.byKey(const Key('live-leaderboard-track-SERVICE_HEAT')),
    );
    await tester.pumpAndSettle();
    expect(
      find.byKey(const Key('live-leaderboard-art-kineticCyber')),
      findsOneWidget,
    );

    // 切换勋章榜：苍穹晶盾
    await tester.tap(
      find.byKey(const Key('live-leaderboard-track-REPUTATION')),
    );
    await tester.pumpAndSettle();
    expect(
      find.byKey(const Key('live-leaderboard-art-celestialCrystal')),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('手机陀螺仪样本驱动舞台 3D 透视倾角并展示 3D 徽章，无障碍减动效时保持静止', (
    tester,
  ) async {
    final state = _buildState();
    final gyroController = StreamController<BackdropGyroSample>.broadcast();
    addTearDown(state.dispose);
    addTearDown(gyroController.close);

    await tester.pumpWidget(
      ClubScope(
        notifier: state,
        child: MaterialApp(
          home: LiveLeaderboardScreen(gyroStream: gyroController.stream),
        ),
      ),
    );
    await tester.pumpAndSettle();

    Transform readStageTransform() => tester.widget<Transform>(
      find.byKey(const Key('live-leaderboard-gyro-stage')),
    );

    final initialMatrix = readStageTransform().transform.clone();
    expect(find.byKey(const Key('live-leaderboard-gyro-badge')), findsNothing);

    // 注入手机向右上方倾斜的陀螺仪数据
    gyroController.add(
      const BackdropGyroSample(
        tiltX: 0.72,
        tiltY: -0.45,
        rateX: 0.6,
        rateY: 0.3,
      ),
    );
    await tester.pump(const Duration(milliseconds: 120));
    await tester.pumpAndSettle();

    final tiltedMatrix = readStageTransform().transform.clone();
    expect(tiltedMatrix, isNot(equals(initialMatrix)));
    expect(
      find.byKey(const Key('live-leaderboard-gyro-badge')),
      findsOneWidget,
    );

    // 开启无障碍减动效后，舞台倾角归零且不报错
    await tester.pumpWidget(
      ClubScope(
        notifier: state,
        child: MediaQuery(
          data: const MediaQueryData(disableAnimations: true),
          child: MaterialApp(
            home: LiveLeaderboardScreen(gyroStream: gyroController.stream),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final disabledMatrix = readStageTransform().transform.clone();
    expect(disabledMatrix, equals(initialMatrix));
    expect(tester.takeException(), isNull);
  });
}
