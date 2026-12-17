import 'dart:async';
import 'package:origin_club/core/api/api_error.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:origin_club/core/app_state.dart';
import 'package:origin_club/core/theme.dart';
import 'package:origin_club/screens/identity_screen.dart';
import 'support/checkout_fixture.dart';

void main() {
  test('退出登录后丢弃迟到的认证结果', () async {
    final response = Completer<Object?>();
    final state = checkoutState(CheckoutTransport((_) => response.future))
      ..realNameVerified = false;
    addTearDown(state.dispose);
    final pending = state.refreshRealname();
    state.currentUser = null;
    response.complete({'verifyStatus': 2});
    await expectLater(pending, throwsA(isA<ApiError>()));
    expect(state.realNameVerified, isFalse);
  });

  testWidgets('暂不实名保留原页，首次核验失败后重提，成功同步状态', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final transport = CheckoutTransport(
      (req) => switch (req.path) {
        '/client/account/realname/me' => {'verifyStatus': 0},
        '/client/account/realname/submit' => {
          'verifyStatus': 3,
          'verifyRemark': '姓名不匹配',
        },
        '/client/account/realname/resubmit' => {
          'verifyStatus': 2,
          'realNameMasked': '测*',
          'idCardNoMasked': '000************00X',
        },
        _ => throw StateError(req.path),
      },
    );
    final state = checkoutState(transport)..realNameVerified = false;
    addTearDown(state.dispose);
    await tester.pumpWidget(
      ClubScope(
        notifier: state,
        child: MaterialApp(
          theme: OriginTheme.dark(),
          home: Scaffold(
            body: Builder(
              builder: (context) => TextButton(
                onPressed: () => showIdentityPrompt(context),
                child: const Text('下单'),
              ),
            ),
          ),
        ),
      ),
    );
    Future<void> tap(String label) async {
      await tester.ensureVisible(find.text(label));
      await tester.tap(find.text(label));
      await tester.pumpAndSettle();
    }

    await tap('下单');
    await tap('暂不实名');
    expect(transport.calls, isEmpty);
    await tap('下单');
    await tap('去实名认证');
    await tester.enterText(find.byType(TextField).first, '测试');
    await tester.enterText(find.byType(TextField).last, '00000020000101000x');
    await tap('开始核验');
    expect(transport.calls.length, 1);
    await tester.tap(find.byType(Checkbox));
    await tester.pumpAndSettle();
    await tap('开始核验');
    expect(find.text('姓名不匹配'), findsOneWidget);
    expect(state.realNameVerified, isFalse);
    await tap('重新提交');
    expect(state.realNameVerified, isTrue);
    expect(find.textContaining('测*'), findsOneWidget);
    expect(find.byType(TextField), findsNothing);
    expect(transport.calls.map((r) => r.method), ['GET', 'POST', 'PUT']);
    expect(transport.calls.last.body, {
      'realName': '测试',
      'idCardNo': '00000020000101000X',
    });
    await tap('返回');
    expect(find.text('下单'), findsOneWidget);
  });
}
