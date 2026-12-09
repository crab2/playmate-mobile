import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:origin_club/core/api/api_error.dart';
import 'package:origin_club/core/app_state.dart';
import 'package:origin_club/core/theme.dart';
import 'package:origin_club/screens/profile_screen.dart';

import 'support/checkout_fixture.dart';

const profile = {
  'id': 'player-1',
  'nickname': '秋叶',
  'mobile': '13900008888',
  'sex': 2,
  'bio': '周末上线',
  'city': '杭州',
  'favoriteGames': [
    {'code': 'GO', 'name': '围棋'},
  ],
};
const card = {
  'name': '月享卡',
  'principalAmount': '10000',
  'bonusAmount': '600',
  'frozenAmount': '500',
  'status': 1,
  'expired': false,
  'expiresAt': '2027-01-01 00:00:00',
};
Object baseResponse(RecordedRequest r) => switch (r.path) {
  '/client/account/user/me' => profile,
  '/client/account/user/favorite-game-options' => [
    {'code': 'GO', 'name': '围棋'},
    {'code': 'VALORANT', 'name': 'VALORANT'},
  ],
  '/client/membership/summary' => {
    'summary': {'name': '黄金会员', 'growthExactFen': '7750.50'},
    'nextLevel': {'name': '铂金会员', 'thresholdExactFen': '100000'},
  },
  '/client/account/wallet/summary' => {
    'availableBalance': '3200',
    'fundName': '原石',
  },
  '/client/membership/home-overview' => {
    'totalCount': 21,
    'deck': [card],
  },
  _ => throw StateError('Unexpected ${r.path}'),
};

Future<void> openProfile(WidgetTester tester, ClubState state) async {
  tester.view.physicalSize = const Size(320, 720);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(state.dispose);
  await tester.pumpWidget(
    ClubScope(
      notifier: state,
      child: MaterialApp(
        theme: OriginTheme.dark(),
        home: Scaffold(
          body: ProfileScreen(onOrders: () {}, onSupport: () {}),
        ),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('资料失败后保留草稿，重试只提交变动字段并显示服务端回执', (tester) async {
    var writes = 0;
    final transport = CheckoutTransport((r) {
      if (r.path != '/client/account/user/update') return baseResponse(r);
      expect(r.method, 'PUT');
      expect(r.body, {'nickname': '白露', 'bio': ''});
      if (++writes == 1) {
        throw const ApiError('保存失败，请重试', kind: ApiErrorKind.business);
      }
      return {...profile, ...r.body, 'city': '苏州'};
    });
    final state = checkoutState(transport);
    await openProfile(tester, state);
    expect(find.text('ID player-1'), findsOneWidget);
    expect(find.textContaining('139****8888'), findsOneWidget);
    expect(find.textContaining('13900008888'), findsNothing);
    expect(find.text('周末上线'), findsOneWidget);
    await tester.tap(find.text('编辑资料'));
    await tester.pumpAndSettle();
    final fields = find.byType(TextFormField);
    await tester.enterText(fields.at(0), '白露');
    await tester.enterText(fields.at(2), '');
    final save = find.text('保存资料');
    await tester.ensureVisible(save);
    await tester.tap(save);
    await tester.pumpAndSettle();
    expect(find.text('保存失败，请重试'), findsOneWidget);
    expect(find.text('白露'), findsOneWidget);
    expect(state.playerDisplayName, '秋叶');
    await tester.ensureVisible(save);
    await tester.tap(save);
    await tester.pumpAndSettle();
    expect(state.playerDisplayName, '白露');
    expect(find.text('白露'), findsOneWidget);
    expect(find.textContaining('苏州'), findsOneWidget);
    expect(find.text('暂未填写个人简介'), findsOneWidget);
    expect(writes, 2);
  });

  testWidgets('手机上资产依次排列，卡片的余额、冻结状态与分页来自资金记录', (tester) async {
    final transport = CheckoutTransport((r) {
      if (r.path != '/client/membership/fund-page') return baseResponse(r);
      expect(r.query['pageSize'], 20);
      final second = r.query['pageNo'] == 2;
      return {
        'list': [
          {
            ...card,
            'name': second ? '历史卡' : '冻结卡',
            'frozenAmount': '10600',
            'expired': second,
          },
        ],
        'total': 21,
      };
    });
    await openProfile(tester, checkoutState(transport));
    final positions = [
      for (final label in ['会员等级', '账户余额', '我的会员卡', '账户记录'])
        tester.getTopLeft(find.text(label)).dy,
    ];
    expect(positions, orderedEquals([...positions]..sort()));
    expect(find.text('成长值 77.505 / 1000'), findsOneWidget);
    expect(find.text('月享卡'), findsOneWidget);
    expect(find.text('可用 10100 原石'), findsOneWidget);
    expect(transport.calls.where((r) => r.path.endsWith('-page')), isEmpty);
    await tester.ensureVisible(find.text('全部'));
    await tester.tap(find.text('全部'));
    await tester.pumpAndSettle();
    expect(find.text('冻结卡'), findsOneWidget);
    expect(find.text('冻结中'), findsOneWidget);
    expect(find.text('可用 0 原石'), findsOneWidget);
    await tester.tap(find.text('下一页'));
    await tester.pumpAndSettle();
    expect(find.text('历史卡'), findsOneWidget);
    expect(find.text('已过期'), findsOneWidget);
    expect(transport.calls.where((r) => r.path.endsWith('flow-page')), isEmpty);
  });

  testWidgets('钱包读取失败显示重试，确认零余额后显示租户币种', (tester) async {
    var walletReads = 0;
    final transport = CheckoutTransport((r) {
      if (r.path != '/client/account/wallet/summary') return baseResponse(r);
      if (++walletReads == 1) return {'fundName': '原石'};
      return {'availableBalance': 0, 'fundName': '原石'};
    });
    await openProfile(tester, checkoutState(transport));
    expect(find.text('未取得可用余额'), findsOneWidget);
    expect(find.textContaining('0  原石'), findsNothing);
    await tester.tap(find.text('重试'));
    await tester.pumpAndSettle();
    expect(find.text('0  原石'), findsOneWidget);
    expect(find.text('月享卡'), findsOneWidget);
    expect(
      transport.calls.where((r) => r.path.endsWith('home-overview')),
      hasLength(1),
    );
  });

  test('退出后迟到的本人资料和钱包回执不进入当前会话', () async {
    final pendingProfile = Completer<Object>();
    final pendingWallet = Completer<Object>();
    final transport = CheckoutTransport(
      (r) => switch (r.path) {
        '/client/account/user/me' => pendingProfile.future,
        '/client/account/wallet/summary' => pendingWallet.future,
        '/client/auth/logout' => null,
        _ => throw StateError('unexpected request'),
      },
    );
    final state = checkoutState(transport);
    addTearDown(state.dispose);
    final read = expectLater(
      state.readPlayerProfile(),
      throwsA(isA<ApiError>()),
    );
    final wallet = expectLater(
      state.readPlayerWallet(),
      throwsA(isA<ApiError>()),
    );
    await state.signOut();
    pendingProfile.complete(profile);
    pendingWallet.complete({'availableBalance': 300});
    await Future.wait([read, wallet]);
    expect(state.playerProfile, isNull);
    expect(state.playerAvailableBalance, isNull);
    expect(state.balance, 0);
  });
}
