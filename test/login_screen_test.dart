import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:origin_club/core/app_state.dart';
import 'package:origin_club/core/config/app_config.dart';
import 'package:origin_club/screens/login_screen.dart';
import 'package:origin_club/screens/main_shell.dart';
import 'package:origin_club/widgets/origin_brand_mark.dart';
import 'package:origin_club/widgets/origin_ui.dart';
import 'package:origin_club/widgets/twitch_discovery_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/checkout_fixture.dart';

const _brandPath = '/client/club/brand/get';
final _tenantCode = AppConfig.current.tenantCode;
const _logoUrl = 'https://images.example.com/store-logo.png';
final _phone = find.widgetWithText(TextField, '手机号码');
final _password = find.widgetWithText(TextField, '登录密码');
final _login = find.widgetWithText(PrimaryButton, '登录');

Future<void> _openLogin(
  WidgetTester tester,
  CheckoutTransport transport,
) async {
  tester.view.physicalSize = const Size(390, 844);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  final state = checkoutState(transport)..currentUser = null;
  addTearDown(state.dispose);
  await tester.pumpWidget(
    ClubScope(
      notifier: state,
      child: MaterialApp(
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context).copyWith(disableAnimations: true),
          child: child!,
        ),
        home: const LoginScreen(),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('有旧保存账号时仍保持输入为空，展示统一标志与当前店铺全称和口号', (tester) async {
    SharedPreferences.setMockInitialValues({
      'origin.auth.remembered.mobile.$_tenantCode': '13800000000',
    });
    final transport = CheckoutTransport((request) {
      expect(request.method, 'GET');
      expect(request.path, _brandPath);
      expect(request.auth, isFalse);
      expect(request.query, {'tenantCode': _tenantCode});
      return {
        'tenantCode': _tenantCode,
        'tenantName': '  测试电竞俱乐部  ',
        'tenantShortName': '测试简称',
        'brandLogoUrl': _logoUrl,
        'brandSlogan': '一起登场',
        'status': 0,
      };
    });

    await _openLogin(tester, transport);

    expect(transport.calls, hasLength(1));
    expect(find.text('测试电竞俱乐部'), findsOneWidget);
    expect(find.text('测试简称'), findsNothing);
    expect(find.text('一起登场'), findsOneWidget);
    expect(find.byType(OriginBrandMark), findsOneWidget);
    final phone = tester.widget<TextField>(_phone);
    expect(phone.controller!.text, isEmpty);
    expect(phone.autofillHints, isNull);
    expect(tester.widget<TextField>(_password).controller!.text, isEmpty);
    expect(find.text('联调账号'), findsNothing);
    expect(find.byType(CheckboxListTile), findsNothing);
    expect(tester.widget<PrimaryButton>(_login).onPressed, isNotNull);

    await tester.tap(_login);
    await tester.pump();
    expect(find.text('请输入已注册的 11 位手机号码'), findsOneWidget);
    expect(transport.calls, hasLength(1));
  });

  testWidgets('其他店铺的品牌不会显示，重试成功后恢复登录', (tester) async {
    var wrongTenant = true;
    final transport = CheckoutTransport(
      (request) => {
        'tenantCode': wrongTenant ? 'OTHER_CLUB' : _tenantCode,
        'tenantShortName': wrongTenant ? '其他店铺' : '当前店铺简称',
        'status': 0,
      },
    );

    await _openLogin(tester, transport);

    expect(find.text('其他店铺'), findsNothing);
    expect(find.text('无法确认店铺信息属于当前俱乐部'), findsOneWidget);
    expect(tester.widget<TextField>(_phone).enabled, isFalse);
    expect(tester.widget<PrimaryButton>(_login).onPressed, isNull);

    wrongTenant = false;
    await tester.tap(find.text('重新加载店铺信息'));
    await tester.pumpAndSettle();

    expect(find.text('当前店铺简称'), findsOneWidget);
    expect(find.byType(OriginBrandMark), findsOneWidget);
    expect(find.text('重新加载店铺信息'), findsNothing);
    expect(tester.widget<TextField>(_phone).enabled, isTrue);
    expect(tester.widget<PrimaryButton>(_login).onPressed, isNotNull);
  });

  testWidgets('已关闭的店铺仍显示真实名称并禁用登录', (tester) async {
    final transport = CheckoutTransport(
      (request) => {
        'tenantCode': _tenantCode,
        'tenantName': '已结束营业的店铺',
        'status': 1,
      },
    );

    await _openLogin(tester, transport);

    expect(find.text('已结束营业的店铺'), findsOneWidget);
    expect(find.text('当前俱乐部已关闭，暂不可登录'), findsOneWidget);
    expect(tester.widget<TextField>(_phone).enabled, isFalse);
    expect(tester.widget<PrimaryButton>(_login).onPressed, isNull);
    expect(find.byType(TwitchCard), findsNothing);
    expect(find.byType(BottomNavigationBar), findsNothing);
  });

  testWidgets('未登录点击订单、我的或客服时弹出同一无 tabbar 登录页', (tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final transport = CheckoutTransport((request) {
      if (request.path == _brandPath) {
        return {
          'tenantCode': _tenantCode,
          'tenantName': '测试电竞俱乐部',
          'brandSlogan': '一起登场',
          'status': 0,
        };
      }
      if (request.path == '/client/service/page' ||
          request.path == '/client/playmate/page') {
        return {'list': [], 'total': 0};
      }
      return {'list': []};
    });
    final state = checkoutState(transport)..currentUser = null;
    addTearDown(state.dispose);

    await tester.pumpWidget(
      ClubScope(
        notifier: state,
        child: MaterialApp(
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context).copyWith(disableAnimations: true),
            child: child!,
          ),
          home: const MainShell(),
        ),
      ),
    );
    await tester.pumpAndSettle();

    Future<void> verifyOpensLogin(Finder trigger) async {
      await tester.tap(trigger);
      await tester.pumpAndSettle();
      expect(find.byType(LoginScreen), findsOneWidget);
      expect(find.byType(TwitchCard), findsNothing);
      expect(find.byKey(const Key('tab-home')).hitTestable(), findsNothing);
      expect(find.byKey(const Key('tab-orders')).hitTestable(), findsNothing);
      expect(find.byKey(const Key('tab-profile')).hitTestable(), findsNothing);

      await tester.tap(find.byTooltip('返回'));
      await tester.pumpAndSettle();
      expect(find.byType(LoginScreen), findsNothing);
    }

    await verifyOpensLogin(find.byKey(const Key('tab-orders')));
    await verifyOpensLogin(find.byKey(const Key('tab-profile')));

    await tester.tap(find.byKey(const Key('tab-find')));
    await tester.pumpAndSettle();
    await verifyOpensLogin(find.byKey(const Key('find-support')));
    expect(find.text('选择适合你的服务'), findsOneWidget);
  });
}
