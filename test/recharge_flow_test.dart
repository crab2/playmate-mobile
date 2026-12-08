import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:origin_club/core/api/api_client.dart';
import 'package:origin_club/core/api/api_error.dart';
import 'package:origin_club/core/app_state.dart';
import 'package:origin_club/core/config/app_config.dart';
import 'package:origin_club/features/wallet/recharge_repository.dart';
import 'package:origin_club/screens/recharge_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/checkout_fixture.dart';

const _path = '/client/payment/recharge';
const _walletPath = '/client/account/wallet/summary';
const _attempt = '1938475629384756293';
const _url = 'https://pay.wsmsd.cn/cashier?order=sandbox';

Map<String, Object> _order({
  String status = 'PENDING_PAYMENT',
  String wallet = 'ALIPAY',
  String amount = '12.34',
  String url = _url,
}) => {
  'paymentAttemptId': _attempt,
  'rechargeOrderNo': 'PAY-001',
  'paymentState': status,
  'payAmountCny': amount,
  'arrivalFundAmount': '123',
  'fundName': '星币',
  'paymentChannel': 'LAKALA_CASHIER',
  'paymentDeadline': DateTime.now()
      .toUtc()
      .add(const Duration(hours: 1))
      .toIso8601String(),
  'qrCodeContent': url,
  'accountType': wallet,
};

Map<String, Object> _wallet(int balance) => {
  'availableBalance': '$balance',
  'fundName': '星币',
};

Future<void> _open(
  WidgetTester tester,
  ClubState state, {
  Future<bool> Function(Uri)? launcher,
}) async {
  await tester.pumpWidget(
    ClubScope(
      notifier: state,
      child: MaterialApp(
        home: launcher == null
            ? const RechargeScreen()
            : RechargeScreen(openCashier: launcher),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('按 PC 协议创建充值，回到 App 后查询原尝试并刷新已到账余额', (tester) async {
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    var paid = false;
    final transport = CheckoutTransport(
      (request) => switch (request.path) {
        '$_path/pending/latest' => null,
        '$_path/create' => _order(),
        '$_path/get' => _order(status: paid ? 'PAID' : 'PENDING_PAYMENT'),
        _walletPath => _wallet(paid ? 173 : 50),
        _ => throw StateError(request.path),
      },
    );
    final state = checkoutState(transport);
    final opened = <Uri>[];
    await _open(
      tester,
      state,
      launcher: (url) async {
        opened.add(url);
        return true;
      },
    );
    await tester.enterText(find.byType(TextField), '12.34');
    await tester.tap(find.text('支付宝'));
    await tester.tap(find.text('确认充值'));
    await tester.pumpAndSettle();
    final create = transport.calls.singleWhere(
      (call) => call.path.endsWith('/create'),
    );
    expect(create.auth, isTrue);
    expect(create.body, {
      'purchaseType': 1,
      'requestNo': isNotEmpty,
      'payAmountCny': 12.34,
      'accountType': 'ALIPAY',
    });
    expect(state.playerAvailableBalance, 50);
    expect(find.text('待支付'), findsOneWidget);
    expect(opened, isEmpty);

    await tester.tap(find.text('打开支付宝收银台'));
    await tester.pumpAndSettle();
    expect(opened, [Uri.parse(_url)]);
    expect(find.text('充值成功'), findsNothing);
    expect(state.playerAvailableBalance, 50);

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
    await tester.pump(const Duration(seconds: 5));
    expect(transport.calls.where((call) => call.path == '$_path/get'), isEmpty);
    paid = true;
    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();
    expect(
      transport.calls.singleWhere((call) => call.path == '$_path/get').query,
      {'paymentAttemptId': _attempt},
    );
    expect(find.text('充值成功'), findsOneWidget);
    expect(find.text('已到账 123 星币'), findsOneWidget);
    expect(state.playerAvailableBalance, 173);
    expect(find.text('173 星币'), findsOneWidget);
  });

  testWidgets('建单超时后重开页面保留原请求号、金额和支付方式', (tester) async {
    final writes = <Map<String, dynamic>>[];
    final transport = CheckoutTransport((request) {
      switch (request.path) {
        case _walletPath:
          return _wallet(50);
        case '$_path/pending/latest':
          return null;
        case '$_path/create':
          writes.add(request.body);
          if (writes.length == 1) {
            throw const ApiError('网络请求超时', kind: ApiErrorKind.timeout);
          }
          return _order(status: 'PAID', amount: '7.01', wallet: 'UQRCODEPAY');
        default:
          throw StateError(request.path);
      }
    });
    await _open(tester, checkoutState(transport));
    await tester.enterText(find.byType(TextField), '7.01');
    await tester.tap(find.text('云闪付'));
    await tester.tap(find.text('确认充值'));
    await tester.pumpAndSettle();
    expect(find.text('网络请求超时'), findsOneWidget);
    expect(find.text('充值成功'), findsNothing);

    await tester.pumpWidget(const SizedBox.shrink());
    await _open(tester, checkoutState(transport));
    final field = tester.widget<TextField>(find.byType(TextField));
    expect(field.controller?.text, '7.01');
    expect(field.enabled, isFalse);
    await tester.tap(find.text('重试原充值请求'));
    await tester.pumpAndSettle();
    expect(writes, hasLength(2));
    expect(writes.first, writes.last);
    expect(writes.last['accountType'], 'UQRCODEPAY');
    expect(find.text('充值成功'), findsOneWidget);
  });

  testWidgets('创建遇到 PC 未完成单时恢复原单，取消遇到已付款时展示到账', (tester) async {
    var pendingReads = 0;
    final transport = CheckoutTransport(
      (request) => switch (request.path) {
        _walletPath => _wallet(173),
        '$_path/pending/latest' =>
          ++pendingReads == 1
              ? null
              : _order(url: 'https://other.invalid/cashier'),
        '$_path/create' => throw const ApiError(
          '已存在未完成订单',
          kind: ApiErrorKind.business,
          code: previousRechargePending,
        ),
        '$_path/cancel' => throw const ApiError(
          '当前充值单不可取消',
          kind: ApiErrorKind.business,
          code: 1002029008,
        ),
        '$_path/get' => _order(status: 'PAID'),
        _ => throw StateError(request.path),
      },
    );
    final state = checkoutState(transport);
    await _open(tester, state);
    await tester.tap(find.text('确认充值'));
    await tester.pumpAndSettle();
    expect(find.text('充值单号 PAY-001'), findsOneWidget);
    expect(find.text('打开支付宝收银台'), findsNothing);
    expect(find.text('确认充值'), findsNothing);
    await tester.tap(find.text('取消充值单'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('确认取消'));
    await tester.pumpAndSettle();
    expect(
      transport.calls.singleWhere((call) => call.path.endsWith('/cancel')).body,
      {'paymentAttemptId': _attempt},
    );
    expect(
      transport.calls.singleWhere((call) => call.path.endsWith('/get')).query,
      {'paymentAttemptId': _attempt},
    );
    expect(find.text('充值成功'), findsOneWidget);
    expect(find.text('充值单已关闭'), findsNothing);
  });

  test('正确处理金额边界以及不同支付状态，收银台仅允许受信的 HTTPS 地址', () async {
    expect(parseRechargeFen('0.01'), 1);
    expect(parseRechargeFen('1000000.00'), 100000000);
    for (final input in ['0', '1000000.01', '0.001', '-1', '1e2']) {
      expect(parseRechargeFen(input), isNull, reason: input);
    }
    final now = DateTime.utc(2026, 12, 2, 1);
    Map<String, Object> order = {
      ..._order(),
      'paymentDeadline': '',
      'orderExpireTime': '2026-12-02 09:30:00',
    };
    final repository = RechargeRepository(
      ApiClient(CheckoutTransport((_) => order)),
      AppConfig.current,
    );
    expect((await repository.get(_attempt)).cashierUri(now), Uri.parse(_url));
    expect(
      (await repository.get(
        _attempt,
      )).cashierUri(now.add(const Duration(minutes: 30))),
      isNull,
    );
    for (final url in [
      'https://pay.wsmsd.cn.evil.invalid/',
      'https://account@pay.wsmsd.cn/',
      'http://pay.wsmsd.cn/',
      'https://pay.wsmsd.cn:8443/',
      'weixin://pay',
    ]) {
      order = {...order, 'qrCodeContent': url};
      expect(
        (await repository.get(_attempt)).cashierUri(now),
        isNull,
        reason: url,
      );
    }
    order = {
      ...order,
      'paymentState': 'MANUAL_REVIEW',
      'payStatus': 2,
      'qrCodeContent': _url,
    };
    final inReview = await repository.get(_attempt);
    expect(inReview.status, RechargeStatus.manualReview);
    expect(inReview.cashierUri(now), isNull);
    order = {...order, 'refundState': 'PARTIAL'};
    expect(
      (await repository.get(_attempt)).status,
      RechargeStatus.partiallyRefunded,
    );
    order = {...order, 'paymentAttemptId': '123'};
    await expectLater(repository.get(_attempt), throwsA(isA<ApiError>()));
  });
}
