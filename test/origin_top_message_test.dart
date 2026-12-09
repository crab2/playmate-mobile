import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:origin_club/core/theme.dart';
import 'package:origin_club/widgets/origin_ui.dart';

void main() {
  group('inferOriginMessageTone 语义推断', () {
    test('区分成功、警告、错误与普通提示', () {
      expect(inferOriginMessageTone('已收藏表情包'), OriginMessageTone.success);
      expect(inferOriginMessageTone('个人资料已保存'), OriginMessageTone.success);
      expect(inferOriginMessageTone('订单号已复制'), OriginMessageTone.success);
      expect(
        inferOriginMessageTone('支付成功，可从订单详情进入履约房'),
        OriginMessageTone.success,
      );

      expect(
        inferOriginMessageTone('当前房间暂无可接收礼物的成员'),
        OriginMessageTone.warning,
      );
      expect(
        inferOriginMessageTone('请先在「我的 → 身份」完成实名认证'),
        OriginMessageTone.warning,
      );
      expect(
        inferOriginMessageTone('每次最多选择 9 张图片'),
        OriginMessageTone.warning,
      );
      expect(
        inferOriginMessageTone('订单已提交，试音房尚未就绪，请下拉刷新后重试进入'),
        OriginMessageTone.warning,
      );

      expect(
        inferOriginMessageTone('收藏表情包失败，请稍后重试'),
        OriginMessageTone.error,
      );
      expect(inferOriginMessageTone('网络异常，请检查您的网络'), OriginMessageTone.error);
      expect(inferOriginMessageTone('金额无效或余额不足'), OriginMessageTone.error);
      expect(
        inferOriginMessageTone('头像图片无法读取，请重新选择'),
        OriginMessageTone.error,
      );

      expect(
        inferOriginMessageTone('客服服务时间 10:00-24:00'),
        OriginMessageTone.info,
      );
      expect(inferOriginMessageTone('本轮接待已结束'), OriginMessageTone.info);
    });
  });

  group('showOriginMessage 顶部浮动提示', () {
    Widget buildHarness({
      required VoidCallback onBottomAction,
      EdgeInsets mediaPadding = const EdgeInsets.only(top: 44),
    }) {
      return MediaQuery(
        data: MediaQueryData(
          size: const Size(390, 844),
          padding: mediaPadding,
        ),
        child: MaterialApp(
          theme: OriginTheme.dark(),
          home: Scaffold(
            body: Builder(
              builder: (context) => Column(
                children: [
                  const Spacer(),
                  Padding(
                    padding: const EdgeInsets.all(12),
                    child: Row(
                      children: [
                        Expanded(
                          child: TextField(
                            key: const Key('bottom-chat-input'),
                            decoration: const InputDecoration(
                              hintText: '描述你的陪玩需求…',
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        FilledButton(
                          key: const Key('trigger-toast-button'),
                          onPressed: () {
                            onBottomAction();
                            showOriginMessage(context, '已收藏表情包');
                          },
                          child: const Text('收藏'),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    testWidgets('提示浮动在屏幕顶部安全区下方且不遮挡底部输入框与按钮', (tester) async {
      var tapCount = 0;
      await tester.pumpWidget(buildHarness(onBottomAction: () => tapCount++));

      await tester.tap(find.byKey(const Key('trigger-toast-button')));
      await tester.pumpAndSettle();

      expect(find.byKey(originTopMessageKey), findsOneWidget);
      expect(find.text('已收藏表情包'), findsOneWidget);
      expect(find.byIcon(Icons.done_rounded), findsOneWidget);

      final toastRect = tester.getRect(find.byKey(originTopMessageKey));
      final inputRect = tester.getRect(find.byKey(const Key('bottom-chat-input')));

      // 位于顶部安全区（44px）下方，且远高于屏幕中线与底部输入框
      expect(toastRect.top, greaterThanOrEqualTo(50));
      expect(toastRect.bottom, lessThan(140));
      expect(toastRect.bottom, lessThan(inputRect.top));
      // 短文案采用紧凑胶囊宽度，不撑满全屏宽度
      expect(toastRect.width, lessThan(260));

      // 提示展示期间仍可直接操作底部输入框与按钮
      await tester.enterText(find.byKey(const Key('bottom-chat-input')), '找上分');
      await tester.tap(find.byKey(const Key('trigger-toast-button')));
      await tester.pumpAndSettle();
      expect(tapCount, 2);
      expect(find.text('找上分'), findsOneWidget);
    });

    testWidgets('连续提示立即替换旧提示，且支持点击、上滑与自动收起', (tester) async {
      late BuildContext hostContext;
      await tester.pumpWidget(
        MaterialApp(
          theme: OriginTheme.dark(),
          home: Scaffold(
            body: Builder(
              builder: (context) {
                hostContext = context;
                return const SizedBox.expand();
              },
            ),
          ),
        ),
      );

      showOriginMessage(hostContext, '已收藏表情包');
      await tester.pumpAndSettle();
      expect(find.text('已收藏表情包'), findsOneWidget);

      // 新提示立即替换旧提示，不叠加显示
      showOriginMessage(hostContext, '网络异常，请检查您的网络');
      await tester.pumpAndSettle();
      expect(find.text('已收藏表情包'), findsNothing);
      expect(find.text('网络异常，请检查您的网络'), findsOneWidget);
      expect(find.byIcon(Icons.close_rounded), findsOneWidget);

      // 点击提示条可立即收起
      await tester.tap(find.byKey(originTopMessageKey));
      await tester.pumpAndSettle();
      expect(find.byKey(originTopMessageKey), findsNothing);

      // 上滑手势收起
      showOriginMessage(hostContext, '请先完成实名认证');
      await tester.pumpAndSettle();
      expect(find.byIcon(Icons.priority_high_rounded), findsOneWidget);
      await tester.drag(
        find.byKey(originTopMessageKey),
        const Offset(0, -40),
      );
      await tester.pumpAndSettle();
      expect(find.byKey(originTopMessageKey), findsNothing);

      // 自动延时收起
      showOriginMessage(
        hostContext,
        '安装口令已复制',
        duration: const Duration(milliseconds: 600),
      );
      await tester.pumpAndSettle();
      expect(find.text('安装口令已复制'), findsOneWidget);

      await tester.pump(const Duration(milliseconds: 700));
      await tester.pumpAndSettle();
      expect(find.text('安装口令已复制'), findsNothing);
    });

    testWidgets('在底部弹窗之上依然展示在屏幕最上方', (tester) async {
      late BuildContext hostContext;
      await tester.pumpWidget(
        MaterialApp(
          theme: OriginTheme.dark(),
          home: Scaffold(
            body: Builder(
              builder: (context) {
                hostContext = context;
                return const SizedBox.expand();
              },
            ),
          ),
        ),
      );

      showModalBottomSheet<void>(
        context: hostContext,
        builder: (sheetContext) => SizedBox(
          height: 280,
          child: Center(
            child: FilledButton(
              key: const Key('sheet-trigger-toast'),
              onPressed: () => showOriginMessage(sheetContext, '规格已更新，请核对后提交'),
              child: const Text('触发提示'),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('sheet-trigger-toast')));
      await tester.pumpAndSettle();

      expect(find.text('规格已更新，请核对后提交'), findsOneWidget);
      final toastRect = tester.getRect(find.byKey(originTopMessageKey));
      expect(toastRect.top, lessThan(80));
    });
  });
}
