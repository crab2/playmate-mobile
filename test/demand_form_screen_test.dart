import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:origin_club/core/app_state.dart';
import 'package:origin_club/core/models.dart';
import 'package:origin_club/core/theme.dart';
import 'package:origin_club/screens/demand_form_screen.dart';

void main() {
  const sku = ServiceSku(
    name: '标准',
    description: '1小时',
    durationMinutes: 60,
    price: 1,
  );

  ClubService bareService() {
    return const ClubService(
      id: 'svc-test-escort',
      name: '测试护航-2026-08-05',
      shortDescription: 'MCP自动化测试',
      description: 'MCP自动化测试',
      game: '三角洲行动',
      category: '护航',
      startingPrice: 1,
      tags: [],
      skus: [sku],
      schedule: ['立即开始'],
      requirementLabels: [],
    );
  }

  ClubService schemaService() {
    return ClubService(
      id: 'svc-schema',
      name: '王者排位',
      shortDescription: '组队',
      description: '组队',
      game: '王者荣耀',
      category: '护航',
      startingPrice: 68,
      tags: const ['全程语音'],
      skus: const [sku],
      schedule: const ['立即开始'],
      requirementLabels: const ['游戏区服'],
      requirementFields: const [
        ServiceRequirementField(
          key: 'server',
          label: '游戏区服',
          type: 'SELECT',
          required: true,
          options: ['微信区', 'QQ区'],
        ),
      ],
    );
  }

  Future<void> pumpForm(
    WidgetTester tester, {
    required ClubService service,
  }) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      ClubScope(
        notifier: ClubState(),
        child: MaterialApp(
          theme: OriginTheme.dark(),
          home: DemandFormScreen(
            service: service,
            sku: sku,
            schedule: '立即开始',
            estimatedPrice: 1,
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  testWidgets('商品没有 orderFields 时补齐服务资料，且不因重点关注卡住提交', (
    tester,
  ) async {
    await pumpForm(tester, service: bareService());

    expect(find.text('服务资料'), findsOneWidget);
    expect(find.text('游戏区服'), findsOneWidget);
    expect(find.byKey(const Key('demand-focus-chip-意识报点')), findsOneWidget);
    expect(find.text('请至少选择一个重点关注方向'), findsNothing);

    await _agreeAndSubmit(tester);

    expect(find.text('需求已提交'), findsOneWidget);
    expect(find.text('请至少选择一个重点关注方向'), findsNothing);
  });

  testWidgets('存在必填 orderFields 时必须补齐才能提交', (tester) async {
    await pumpForm(tester, service: schemaService());

    expect(find.byKey(const Key('order-field-server')), findsOneWidget);
    expect(find.text('希望重点关注'), findsNothing);

    await _agreeAndSubmit(tester);

    expect(find.text('请选择游戏区服'), findsWidgets);
    expect(find.text('需求已提交'), findsNothing);
  });
}

Future<void> _agreeAndSubmit(WidgetTester tester) async {
  final agree = find.byKey(const Key('demand-agree'));
  await tester.scrollUntilVisible(
    agree,
    240,
    scrollable: find.byType(Scrollable).first,
  );
  await tester.drag(find.byType(ListView), const Offset(0, -120));
  await tester.pumpAndSettle();
  await tester.tap(find.text('我已阅读并同意服务规则'));
  await tester.pump();
  await tester.tap(find.byKey(const Key('demand-submit')));
  await tester.pumpAndSettle();
}
