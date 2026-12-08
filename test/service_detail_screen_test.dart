import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:origin_club/core/mock_data.dart';
import 'package:origin_club/core/theme.dart';
import 'package:origin_club/screens/service_detail_screen.dart';
import 'package:origin_club/widgets/origin_ui.dart';

void main() {
  Future<void> pumpServiceDetail(WidgetTester tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        theme: OriginTheme.dark(),
        home: ServiceDetailScreen(service: MockData.services.first),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> openCompanionPicker(WidgetTester tester) async {
    final picker = find.byKey(const Key('open-companion-picker'));
    await tester.scrollUntilVisible(
      picker,
      260,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(picker);
    await tester.pumpAndSettle();
  }

  testWidgets('服务头图使用中性边框而不是信号色描边', (tester) async {
    await pumpServiceDetail(tester);

    final hero = tester.widget<Surface>(
      find.byKey(const Key('service-hero')),
    );
    expect(hero.glow, isFalse);
    expect(tester.takeException(), isNull);
  });

  testWidgets('指定陪玩弹层支持搜索筛选和选择', (tester) async {
    await pumpServiceDetail(tester);
    await openCompanionPicker(tester);

    expect(find.byKey(const Key('companion-picker-sheet')), findsOneWidget);
    expect(find.byKey(const Key('companion-search-field')), findsOneWidget);
    expect(find.byKey(const Key('companion-filter-available')), findsOneWidget);
    expect(find.text('5 位陪玩适配当前服务'), findsOneWidget);

    await tester.tap(find.byKey(const Key('companion-filter-top-rated')));
    await tester.pumpAndSettle();
    expect(
      find.byKey(const Key('companion-option-provider-deer')),
      findsOneWidget,
    );
    expect(
      find.byKey(const Key('companion-option-provider-echo')),
      findsNothing,
    );

    await tester.enterText(
      find.byKey(const Key('companion-search-field')),
      '没有这个人',
    );
    await tester.pumpAndSettle();
    expect(find.text('没有找到匹配的陪玩'), findsOneWidget);

    await tester.tap(find.byKey(const Key('clear-companion-filters')));
    await tester.pumpAndSettle();
    await tester.enterText(
      find.byKey(const Key('companion-search-field')),
      '语音报点',
    );
    await tester.pumpAndSettle();

    await tester.tap(
      find.byKey(const Key('companion-option-provider-deer')),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('companion-picker-sheet')), findsNothing);
    expect(find.text('小鹿'), findsOneWidget);
    expect(find.textContaining('可约 · 评分 4.97'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
