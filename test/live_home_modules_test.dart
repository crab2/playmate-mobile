import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:origin_club/core/api/api_error.dart';
import 'package:origin_club/core/app_state.dart';
import 'package:origin_club/core/models.dart';
import 'package:origin_club/features/ranking/live_leaderboard_models.dart';
import 'package:origin_club/features/ranking/ranking_models.dart';
import 'package:origin_club/screens/home_screen.dart';
import 'package:origin_club/screens/live_leaderboard_screen.dart';
import 'package:origin_club/screens/main_shell.dart';

import 'support/checkout_fixture.dart';

Map<String, dynamic> _strategyDto() => {
  'id': 'strategy-1',
  'displayTitle': '俱乐部荣耀榜',
  'subtitle': '按自然周期实时统计俱乐部人气与战绩',
  'topN': 20,
  'displayMode': 'EXACT',
  'periods': [
    {'code': 'WEEK', 'name': '周榜', 'sort': 1},
    {'code': 'MONTH', 'name': '月榜', 'sort': 2},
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

Map<String, dynamic> _homePreviewDto() => {
  'configured': true,
  'asOf': '2026-12-25T09:50:00+08:00',
  'strategy': _strategyDto(),
  'leaderboards': [
    {
      'periodType': 'WEEK',
      'periodName': '周榜',
      'trackCode': 'HONOR',
      'trackName': '王牌榜',
      'ruleSummary': '按玩家本周送礼面值实时排行',
      'rows': [
        {
          'publicRank': 1,
          'subjectType': 'PLAYER',
          'displayName': '夜阑听雨',
          'metricText': '9,800 原石',
        },
        {
          'publicRank': 2,
          'subjectType': 'PLAYER',
          'displayName': '星河霸主',
          'metricText': '6,200 原石',
        },
      ],
    },
    {
      'periodType': 'WEEK',
      'periodName': '周榜',
      'trackCode': 'GIFT_POPULARITY',
      'trackName': '星光榜',
      'ruleSummary': '按陪玩师本周礼物分成入账排行',
      'rows': [
        {
          'publicRank': 1,
          'subjectType': 'PLAYMATE',
          'playmateProfileId': 'pm-101',
          'displayName': '林晚星',
          'metricText': '4,500 能量币',
        },
      ],
    },
    {
      'periodType': 'WEEK',
      'periodName': '周榜',
      'trackCode': 'SERVICE_HEAT',
      'trackName': '战报榜',
      'ruleSummary': '按本周完单热度排行',
      'rows': const [],
    },
    {
      'periodType': 'WEEK',
      'periodName': '周榜',
      'trackCode': 'REPUTATION',
      'trackName': '勋章榜',
      'ruleSummary': '按本周口碑好评排行',
      'rows': const [],
    },
    // 月榜组合不应在首页重复平铺
    {
      'periodType': 'MONTH',
      'periodName': '月榜',
      'trackCode': 'HONOR',
      'trackName': '王牌榜',
      'rows': [
        {
          'publicRank': 1,
          'subjectType': 'PLAYER',
          'displayName': '月榜霸主',
          'metricText': '28,000 原石',
        },
      ],
    },
    {
      'periodType': 'MONTH',
      'periodName': '月榜',
      'trackCode': 'GIFT_POPULARITY',
      'trackName': '星光榜',
      'rows': const [],
    },
    {
      'periodType': 'MONTH',
      'periodName': '月榜',
      'trackCode': 'SERVICE_HEAT',
      'trackName': '战报榜',
      'rows': const [],
    },
    {
      'periodType': 'MONTH',
      'periodName': '月榜',
      'trackCode': 'REPUTATION',
      'trackName': '勋章榜',
      'rows': const [],
    },
  ],
};

Map<String, dynamic> _periodBoardsDto(String periodType) {
  final isMonth = periodType == 'MONTH';
  final periodName = isMonth ? '月榜' : '周榜';
  return {
    'HONOR': {
      'strategy': _strategyDto(),
      'periodType': periodType,
      'periodName': periodName,
      'trackCode': 'HONOR',
      'trackName': '王牌榜',
      'ruleSummary': '按玩家礼物贡献实时统计',
      'asOf': '2026-12-25T09:55:00+08:00',
      'rows': {
        'total': isMonth ? 2 : 4,
        'list': [
          {
            'publicRank': 1,
            'subjectType': 'PLAYER',
            'displayName': isMonth ? '月榜冠军' : '夜阑听雨',
            'metricText': isMonth ? '28,000 原石' : '9,800 原石',
          },
          {
            'publicRank': 2,
            'subjectType': 'PLAYER',
            'displayName': '星河霸主',
            'metricText': '6,200 原石',
          },
          if (!isMonth) ...[
            {
              'publicRank': 3,
              'subjectType': 'PLAYER',
              'displayName': '墨染青衫',
              'metricText': '4,100 原石',
            },
            {
              'publicRank': 4,
              'subjectType': 'PLAYER',
              'displayName': '云端漫步',
              'metricText': '2,600 原石',
            },
          ],
        ],
      },
      'mySummary': {
        'publicRank': isMonth ? 0 : 8,
        'subjectType': 'PLAYER',
        'displayName': '测试玩家',
        'metricText': isMonth ? '0 原石' : '1,200 原石',
      },
    },
    'GIFT_POPULARITY': {
      'strategy': _strategyDto(),
      'periodType': periodType,
      'periodName': periodName,
      'trackCode': 'GIFT_POPULARITY',
      'trackName': '星光榜',
      'ruleSummary': '按陪玩师礼物入账实时统计',
      'asOf': '2026-12-25T09:55:00+08:00',
      'rows': {
        'total': 1,
        'list': [
          {
            'publicRank': 1,
            'subjectType': 'PLAYMATE',
            'playmateProfileId': 'pm-101',
            'displayName': '林晚星',
            'exactMetricValue': '4500',
            'metricText': '',
          },
        ],
      },
    },
    'SERVICE_HEAT': {
      'strategy': _strategyDto(),
      'periodType': periodType,
      'periodName': periodName,
      'trackCode': 'SERVICE_HEAT',
      'trackName': '战报榜',
      'rows': {'total': 0, 'list': const []},
    },
    'REPUTATION': {
      'strategy': _strategyDto(),
      'periodType': periodType,
      'periodName': periodName,
      'trackCode': 'REPUTATION',
      'trackName': '勋章榜',
      'rows': {'total': 0, 'list': const []},
    },
  };
}

List<HomeBanner> _fourLiveBanners() => const [
  HomeBanner(
    id: 'b-1',
    imageUrl: '',
    tag: '热门活动',
    title: '荣耀王者 带你起飞',
    content: '全能英雄池任选 · 连胜护航 · 极速匹配专属陪玩',
    jumpType: 'SERVICE_LIST',
    targetTags: ['王者荣耀'],
  ),
  HomeBanner(
    id: 'b-2',
    imageUrl: '',
    tag: '特战专区',
    title: '《三角洲行动》特战开黑专区',
    content: '烽火地带摸金撤离 · 全面战场大兵团协同 · 俱乐部特战干员全程护航',
    jumpType: 'SERVICE_LIST',
    targetTags: ['三角洲'],
  ),
  HomeBanner(
    id: 'b-3',
    imageUrl: '',
    tag: '巅峰车队',
    title: '冲刺枪神巅峰',
    content: '顶尖技术车队全天候待命 · 精准报点 · 稳健带飞',
    jumpType: 'PLAYMATE_LIST',
  ),
  HomeBanner(
    id: 'b-4',
    imageUrl: '',
    tag: '语音甜心',
    title: '声优甜心 快乐开黑',
    content: '高清实时低延迟语音 · 听TA的声音 · 发现心动玩伴',
    jumpType: 'PLAYMATE_LIST',
  ),
];

Future<void> _pumpLiveWidget(
  WidgetTester tester,
  ClubState state,
  Widget child, {
  Size size = const Size(390, 844),
}) async {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(state.dispose);

  await tester.pumpWidget(
    ClubScope(
      notifier: state,
      child: MaterialApp(home: Scaffold(body: child)),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  test('LiveLeaderboardRow 优先使用服务端 metricText，缺失时按租户双币种格式化大整数', () {
    final honorRow = LiveLeaderboardRow.fromJson({
      'publicRank': 1,
      'subjectType': 'PLAYER',
      'displayName': '玩家甲',
      'exactMetricValue': '123456789012',
      'metricText': '',
    });
    expect(
      honorRow.resolvedMetricText(
        trackCode: 'HONOR',
        playerCurrencyName: '原石',
        providerCurrencyName: '能量币',
      ),
      '123,456,789,012 原石',
    );
    expect(honorRow.canOpenPlaymateProfile, isFalse);

    final starRow = LiveLeaderboardRow.fromJson({
      'publicRank': 1,
      'subjectType': 'PLAYMATE',
      'playmateProfileId': 'pm-1',
      'displayName': '陪玩乙',
      'exactMetricValue': '8500',
      'metricText': '',
    });
    expect(
      starRow.resolvedMetricText(
        trackCode: 'GIFT_POPULARITY',
        playerCurrencyName: '原石',
        providerCurrencyName: '能量币',
      ),
      '8,500 能量币',
    );
    expect(starRow.canOpenPlaymateProfile, isTrue);

    final tierRow = LiveLeaderboardRow.fromJson({
      'publicRank': 2,
      'subjectType': 'PLAYER',
      'displayName': '玩家丙',
      'metricText': '',
      'tierName': '荣耀王者',
    });
    expect(
      tierRow.resolvedMetricText(
        trackCode: 'HONOR',
        playerCurrencyName: '原石',
        providerCurrencyName: '能量币',
      ),
      '荣耀王者',
    );
  });

  test('HomePromoAd.fromLiveBanner 正确解析相对图片地址', () {
    final ad = HomePromoAd.fromLiveBanner(
      const HomeBanner(
        id: 'b-rel',
        imageUrl: '/files/banner/hero.png',
        tag: '活动',
        title: '测试活动',
        content: '副标题',
        jumpType: 'SERVICE_LIST',
      ),
      0,
      apiBaseUrl: 'https://pdev.storeteam.cn/api/',
    );
    expect(ad.imageUrl, 'https://pdev.storeteam.cn/files/banner/hero.png');
  });

  testWidgets('在线首页 Banner 使用轮播卡、排行榜仅展示默认周榜横向卡，不再纵向平铺 ListTile 和 ExpansionTile', (
    tester,
  ) async {
    final transport = CheckoutTransport((r) {
      return switch (r.path) {
        '/client/leaderboard/home-preview' => _homePreviewDto(),
        '/client/catalog/service/filter-options' => {
          'gameOptions': const [],
          'categoryOptions': const [],
        },
        _ => throw StateError('Unexpected path: ${r.path}'),
      };
    });
    final state = checkoutState(transport)
      ..banners = _fourLiveBanners()
      ..playerCurrencyName = '原石'
      ..providerCurrencyName = '能量币';

    List<String>? tappedTags;
    await _pumpLiveWidget(
      tester,
      state,
      HomeScreen(
        onFind: (_) {},
        onServiceTags: (tags) => tappedTags = tags,
      ),
    );

    // 1. 不再出现旧版纯文字 ListTile 与 ExpansionTile 堆叠
    expect(find.byType(ListTile), findsNothing);
    expect(find.byType(ExpansionTile), findsNothing);

    // 2. Banner 使用单屏轮播卡 + 4 个分页指示点，不会把 4 条同时纵向铺开
    expect(find.byKey(const Key('home-promo-banner-module')), findsOneWidget);
    expect(find.text('荣耀王者 带你起飞'), findsOneWidget);
    expect(find.text('声优甜心 快乐开黑'), findsNothing);
    expect(find.byKey(const Key('home-promo-dot-0')), findsOneWidget);
    expect(find.byKey(const Key('home-promo-dot-3')), findsOneWidget);

    // 点击第 2 个圆点可切换至《三角洲行动》并触发带标签跳转
    await tester.tap(find.byKey(const Key('home-promo-dot-1')));
    await tester.pumpAndSettle();
    expect(find.text('《三角洲行动》特战开黑专区'), findsOneWidget);

    await tester.tap(find.byKey(const Key('home-promo-slide-1')));
    await tester.pumpAndSettle();
    expect(tappedTags, ['三角洲']);

    // 3. 排行榜采用横向 Bento 色卡行，仅展示默认周榜，不重复平铺月榜
    expect(find.byKey(const Key('home-live-ranking-row')), findsOneWidget);
    expect(find.byKey(const Key('home-live-ranking-HONOR')), findsOneWidget);
    expect(
      find.byKey(const Key('home-live-ranking-GIFT_POPULARITY')),
      findsOneWidget,
    );
    expect(find.text('夜阑听雨'), findsOneWidget);
    expect(find.text('林晚星'), findsOneWidget);
    expect(find.text('月榜霸主'), findsNothing);
    expect(find.text('王牌榜 · 月榜'), findsNothing);

    // 4. 首页其余模块（快捷入口、推荐服务、底部专属客服）完整落在一屏内可见
    expect(find.text('推荐服务'), findsOneWidget);
    expect(find.byKey(const Key('home-support-entry-card')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('点击首页实时榜卡进入独立在线榜单详情页，支持切换周期、切榜、展示我的排名与点击陪玩主页', (
    tester,
  ) async {
    final transport = CheckoutTransport((r) {
      return switch (r.path) {
        '/client/leaderboard/home-preview' => _homePreviewDto(),
        '/client/leaderboard/period' => _periodBoardsDto(
          r.query['periodType']?.toString() ?? 'WEEK',
        ),
        '/client/leaderboard/summary' => {
          'configured': true,
          'asOf': '2026-12-25T09:56:00+08:00',
          'strategy': _strategyDto(),
          'leaderboards': const [],
        },
        '/client/catalog/service/filter-options' => {
          'gameOptions': const [],
          'categoryOptions': const [],
        },
        '/client/playmate/get' => {
          'playmateProfileId': 'pm-101',
          'nickname': '林晚星',
          'gameScopeNames': ['王者荣耀'],
          'online': true,
        },
        '/client/catalog/service/page' => {'list': const [], 'total': 0},
        _ => throw StateError('Unexpected path: ${r.path}'),
      };
    });
    final state = checkoutState(transport)
      ..banners = _fourLiveBanners()
      ..playerCurrencyName = '原石'
      ..providerCurrencyName = '能量币';

    await _pumpLiveWidget(
      tester,
      state,
      HomeScreen(onFind: (_) {}),
    );

    // 点击首页王牌榜卡片进入详情页
    await tester.tap(find.byKey(const Key('home-live-ranking-HONOR')));
    await tester.pumpAndSettle();

    expect(find.text('俱乐部荣耀榜'), findsOneWidget);
    expect(find.byKey(const Key('live-podium-rank-1')), findsOneWidget);
    expect(find.byKey(const Key('live-rank-row-4')), findsOneWidget);
    expect(find.byKey(const Key('live-rank-placeholder-5')), findsOneWidget);
    expect(find.byKey(const Key('live-leaderboard-my-summary')), findsOneWidget);
    expect(find.text('第 8 名'), findsOneWidget);

    // 切换至月榜，重新加载月榜数据
    await tester.tap(find.byKey(const Key('live-leaderboard-period-MONTH')));
    await tester.pumpAndSettle();
    expect(find.text('月榜冠军'), findsOneWidget);
    expect(find.text('暂未上榜'), findsOneWidget);

    // 切换至星光榜，使用租户陪玩币名格式化缺失 metricText，并点击陪玩进入主页
    await tester.tap(
      find.byKey(const Key('live-leaderboard-track-GIFT_POPULARITY')),
    );
    await tester.pumpAndSettle();
    expect(find.text('林晚星'), findsOneWidget);
    expect(find.text('4,500 能量币'), findsOneWidget);
    expect(find.byKey(const Key('live-leaderboard-my-summary')), findsNothing);

    await tester.tap(find.byKey(const Key('live-podium-rank-1')));
    await tester.pumpAndSettle();
    expect(find.text('林晚星'), findsWidgets);
    expect(tester.takeException(), isNull);
  });

  testWidgets('首页实时榜单加载失败保留错误恢复按钮，重试后恢复展示，且游客态不触发榜单请求', (
    tester,
  ) async {
    var failLeaderboard = true;
    final transport = CheckoutTransport((r) {
      if (r.path == '/client/leaderboard/home-preview') {
        if (failLeaderboard) {
          throw const ApiError('榜单服务繁忙', kind: ApiErrorKind.network);
        }
        return _homePreviewDto();
      }
      if (r.path == '/client/catalog/service/filter-options') {
        return {'gameOptions': const [], 'categoryOptions': const []};
      }
      throw StateError('Unexpected path: ${r.path}');
    });

    final state = checkoutState(transport)..banners = _fourLiveBanners();
    await _pumpLiveWidget(tester, state, HomeScreen(onFind: (_) {}));

    expect(find.byKey(const Key('home-live-ranking-error')), findsOneWidget);
    expect(find.text('榜单服务繁忙'), findsOneWidget);

    failLeaderboard = false;
    await tester.tap(find.byKey(const Key('home-live-ranking-retry')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('home-live-ranking-row')), findsOneWidget);

    // 游客态不请求榜单接口
    final guestTransport = CheckoutTransport((r) {
      if (r.path == '/client/catalog/service/filter-options') {
        return {'gameOptions': const [], 'categoryOptions': const []};
      }
      throw StateError('Guest should not request: ${r.path}');
    });
    final guestState = checkoutState(guestTransport)
      ..currentUser = null
      ..banners = _fourLiveBanners();
    await tester.pumpWidget(
      ClubScope(
        notifier: guestState,
        child: const MaterialApp(home: MainShell()),
      ),
    );
    await tester.pumpAndSettle();
    addTearDown(guestState.dispose);

    expect(
      guestTransport.calls.where((c) => c.path.contains('/leaderboard/')),
      isEmpty,
    );
    expect(find.byKey(const Key('home-promo-banner-module')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('在线榜单详情页在 320px 窄屏与 1280px 宽屏下均无布局溢出', (tester) async {
    for (final size in const [Size(320, 740), Size(1280, 900)]) {
      final transport = CheckoutTransport((r) {
        return switch (r.path) {
          '/client/leaderboard/summary' => {
            'configured': true,
            'asOf': '2026-12-25T09:56:00+08:00',
            'strategy': _strategyDto(),
            'leaderboards': const [],
          },
          '/client/leaderboard/period' => _periodBoardsDto(
            r.query['periodType']?.toString() ?? 'WEEK',
          ),
          _ => throw StateError('Unexpected path: ${r.path}'),
        };
      });
      final state = checkoutState(transport)
        ..playerCurrencyName = '原石'
        ..providerCurrencyName = '能量币';
      tester.view.physicalSize = size;
      tester.view.devicePixelRatio = 1;
      await tester.pumpWidget(
        ClubScope(
          notifier: state,
          child: const MaterialApp(home: LiveLeaderboardScreen()),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('俱乐部荣耀榜'), findsOneWidget);
      expect(tester.takeException(), isNull);
      state.dispose();
    }
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
  });
}
