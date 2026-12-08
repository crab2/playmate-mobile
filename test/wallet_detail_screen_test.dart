import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:origin_club/core/app_state.dart';
import 'package:origin_club/core/theme.dart';
import 'package:origin_club/screens/home_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/checkout_fixture.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('实时模式下首页右上角展示原石余额，点击进入原石详情页并可充值', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final transport = CheckoutTransport((request) {
      return switch (request.path) {
        '/client/account/wallet/summary' => {
          'fundName': '原石',
          'availableBalance': '1280',
          'frozenBalance': '120',
          'balance': '1400',
          'conversion': {'unitsPerCny': 10, 'displayText': '1 元 = 10 原石'},
        },
        '/client/account/wallet/flow-page' => {
          'total': 1,
          'list': [
            {
              'title': '充值入账',
              'description': '微信充值',
              'occurredTime': '2026-12-02 10:00:00',
              'changeAmount': '1000',
              'fundName': '原石',
            },
          ],
        },
        '/client/payment/recharge/pending/latest' => null,
        _ => throw StateError('Unexpected request: ${request.path}'),
      };
    });

    final state = checkoutState(transport);
    addTearDown(state.dispose);
    await state.readPlayerWallet(refresh: true);

    await tester.pumpWidget(
      ClubScope(
        notifier: state,
        child: MaterialApp(
          theme: OriginTheme.dark(),
          home: Scaffold(body: HomeScreen(onFind: (_) {})),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('home-balance-entry')), findsOneWidget);
    expect(find.text('原石余额'), findsOneWidget);
    expect(find.text('1280'), findsOneWidget);
    expect(find.text('充值'), findsNothing);
    expect(find.text('客服'), findsNothing);

    final balanceRect = tester.getRect(
      find.byKey(const Key('home-balance-entry')),
    );
    final bellRect = tester.getRect(
      find.byIcon(Icons.notifications_none_rounded),
    );
    expect(balanceRect.right, lessThanOrEqualTo(bellRect.left));

    await tester.tap(find.byKey(const Key('home-balance-entry')));
    await tester.pumpAndSettle();

    expect(find.text('原石详情'), findsOneWidget);
    expect(find.text('可用原石'), findsOneWidget);
    expect(find.text('1 元 = 10 原石'), findsOneWidget);
    expect(find.text('1400'), findsOneWidget);
    expect(find.text('120'), findsOneWidget);
    expect(find.text('原石明细'), findsOneWidget);
    expect(find.text('+1000 原石'), findsOneWidget);
    expect(find.byKey(const Key('wallet-detail-recharge')), findsOneWidget);

    await tester.tap(find.byKey(const Key('wallet-detail-recharge')));
    await tester.pumpAndSettle();

    expect(find.text('原石充值'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('演示模式在原石详情页点击充值完成后返回同步更新余额', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final state = ClubState()..playerCurrencyName = '原石';
    addTearDown(state.dispose);

    await tester.pumpWidget(
      ClubScope(
        notifier: state,
        child: MaterialApp(
          theme: OriginTheme.dark(),
          home: Scaffold(body: HomeScreen(onFind: (_) {})),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.text('原石余额'), findsOneWidget);
    expect(find.text('3480'), findsOneWidget);

    await tester.tap(find.byKey(const Key('home-balance-entry')));
    await tester.pumpAndSettle();
    expect(find.text('原石详情'), findsOneWidget);

    await tester.tap(find.byKey(const Key('wallet-detail-recharge')));
    await tester.pumpAndSettle();
    expect(find.text('原石充值'), findsOneWidget);

    await tester.tap(find.text('确认充值 ¥100'));
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pumpAndSettle();
    expect(find.text('充值成功'), findsOneWidget);

    await tester.tap(find.text('完成'));
    await tester.pumpAndSettle();

    expect(find.text('原石详情'), findsOneWidget);
    expect(find.textContaining('4480'), findsWidgets);
    expect(tester.takeException(), isNull);
  });
}
