import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:origin_club/core/api/api_error.dart';
import 'package:origin_club/core/app_state.dart';
import 'package:origin_club/screens/recharge_screen.dart';

import 'support/checkout_fixture.dart';

const _path = '/client/payment/recharge/apple';
const _store = MethodChannel('origin.apple_recharge');
const _productId = 'recharge.diamonds.6';
const _token = '07932C01-AA98-4DA9-A202-7E08B7B4291B';
const _receipt = {
  'transactionId': '90001',
  'signedTransaction': 'apple.jws.payload',
};
const _quote = {
  'productId': _productId,
  'amountFen': 600,
  'diamondAmount': 45,
  'commissionBasisPoints': 2500,
  'fundName': '原石',
};
const _credit = {
  'rechargeRecordId': '80001',
  'rechargeOrderNo': 'RECHARGE-001',
  'diamondAmount': 45,
  'amountFen': 600,
  'fundName': '原石',
};

Future<void> _open(WidgetTester tester, ClubState club) async {
  await tester.pumpWidget(
    ClubScope(
      notifier: club,
      child: const MaterialApp(home: RechargeScreen()),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  final binding = TestWidgetsFlutterBinding.ensureInitialized();
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  setUp(() {
    binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
  });
  tearDown(() {
    messenger.setMockMethodCallHandler(_store, null);
  });

  testWidgets(
    'iOS 只显示 App Store 6 元档，服务端确认入账后才关闭交易',
    (tester) async {
      final calls = <String>[];
      var unfinished = false;
      var credited = false;
      var confirms = 0;
      messenger.setMockMethodCallHandler(_store, (call) async {
        calls.add(call.method);
        switch (call.method) {
          case 'unfinished':
            return [if (unfinished) _receipt];
          case 'product':
            expect(call.arguments, {'productId': _productId});
            return '¥6.00';
          case 'purchase':
            expect(call.arguments, {
              'productId': _productId,
              'appAccountToken': _token,
            });
            unfinished = true;
            return {'status': 'purchased', 'receipt': _receipt};
          case 'finish':
            expect(credited, isTrue);
            expect(call.arguments, {'transactionId': '90001'});
            unfinished = false;
            return null;
          default:
            throw StateError(call.method);
        }
      });
      final transport = CheckoutTransport((call) {
        switch (call.path) {
          case '$_path/product':
            return _quote;
          case '$_path/prepare':
            return {..._quote, 'appAccountToken': _token};
          case '$_path/confirm':
            expect(call.body, {
              'signedTransaction': _receipt['signedTransaction'],
            });
            if (++confirms == 1) {
              throw const ApiError('确认充值超时', kind: ApiErrorKind.timeout);
            }
            credited = true;
            return _credit;
          case '/client/account/wallet/summary':
            return {'availableBalance': credited ? 95 : 50, 'fundName': '原石'};
          default:
            throw StateError(call.path);
        }
      });
      final club = checkoutState(transport);
      addTearDown(club.dispose);
      await _open(tester, club);
      expect(find.text('¥6.00'), findsOneWidget);
      expect(find.text('45 原石'), findsOneWidget);
      expect(find.byType(TextField), findsNothing);
      expect(find.text('微信支付'), findsNothing);

      await tester.tap(find.text('通过 App Store 充值'));
      await tester.pumpAndSettle();
      expect(find.text('确认充值超时'), findsOneWidget);
      expect(calls, isNot(contains('finish')));
      expect(club.playerAvailableBalance, 50);

      await tester.tap(find.text('查询结果'));
      await tester.pumpAndSettle();
      expect(find.textContaining('已到账 45 原石'), findsOneWidget);
      expect(club.playerAvailableBalance, 95);
      expect(calls.where((method) => method == 'finish'), hasLength(1));
      expect(calls.where((method) => method == 'purchase'), hasLength(1));
    },
    variant: TargetPlatformVariant.only(TargetPlatform.iOS),
  );

  testWidgets('到账数量在支付前变动时重新确认报价', (tester) async {
    final calls = <String>[];
    messenger.setMockMethodCallHandler(_store, (call) async {
      calls.add(call.method);
      return switch (call.method) {
        'unfinished' => [],
        'product' => '¥6.00',
        _ => throw StateError(call.method),
      };
    });
    final transport = CheckoutTransport(
      (call) => switch (call.path) {
        '$_path/product' => _quote,
        '$_path/prepare' => {
          ..._quote,
          'diamondAmount': 52,
          'appAccountToken': _token,
        },
        '/client/account/wallet/summary' => {
          'availableBalance': 50,
          'fundName': '原石',
        },
        _ => throw StateError(call.path),
      },
    );
    final club = checkoutState(transport);
    addTearDown(club.dispose);
    await _open(tester, club);
    await tester.tap(find.text('通过 App Store 充值'));
    await tester.pumpAndSettle();
    expect(find.text('充值档已更新，请重新加载后确认'), findsOneWidget);
    expect(find.text('重新查询充值档'), findsOneWidget);
    expect(calls, isNot(contains('purchase')));
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

  testWidgets(
    '离开充值页后收到 App Store 通知仍可到账，保留其他账号的交易',
    (tester) async {
      final finished = <Object?>[];
      messenger.setMockMethodCallHandler(_store, (call) async {
        switch (call.method) {
          case 'unfinished':
            return [
              {
                'transactionId': '90000',
                'signedTransaction': 'other.account.jws',
              },
              _receipt,
            ];
          case 'finish':
            finished.add(call.arguments);
            return null;
          default:
            throw StateError(call.method);
        }
      });
      final transport = CheckoutTransport((call) {
        switch (call.path) {
          case '$_path/confirm':
            if (call.body['signedTransaction'] == 'other.account.jws') {
              throw const ApiError(
                '交易属于其他账号',
                kind: ApiErrorKind.business,
                code: 1013020010,
              );
            }
            return _credit;
          case '/client/account/wallet/summary':
            return {'availableBalance': 95, 'fundName': '原石'};
          default:
            throw StateError(call.path);
        }
      });
      final club = checkoutState(transport);
      addTearDown(club.dispose);
      await tester.pumpWidget(const SizedBox.shrink());

      await messenger.handlePlatformMessage(
        _store.name,
        _store.codec.encodeMethodCall(const MethodCall('transactionUpdated')),
        null,
      );
      await tester.pumpAndSettle();
      expect(
        transport.calls
            .where((call) => call.path == '$_path/confirm')
            .map((call) => call.body['signedTransaction']),
        ['other.account.jws', _receipt['signedTransaction']],
      );
      expect(finished, [
        {'transactionId': '90001'},
      ]);
      expect(club.playerAvailableBalance, 95);
    },
    variant: TargetPlatformVariant.only(TargetPlatform.iOS),
  );
}
