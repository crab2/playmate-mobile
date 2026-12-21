import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:origin_club/core/theme.dart';
import 'package:origin_club/widgets/order_room_entry_button.dart';

void main() {
  testWidgets('紧凑型进入订单房按钮可点击、悬停按压稳定且不阻塞 pumpAndSettle', (tester) async {
    var tapped = 0;
    await tester.pumpWidget(
      MaterialApp(
        theme: OriginTheme.light(),
        home: Scaffold(
          body: Center(
            child: OrderRoomEntryButton(
              key: const Key('compact-room-btn'),
              label: '进入订单房',
              compact: true,
              onPressed: () => tapped++,
            ),
          ),
        ),
      ),
    );

    // 挂载后的单次流光动效应在 pumpAndSettle 后完整结束
    await tester.pumpAndSettle();
    expect(find.text('进入订单房'), findsOneWidget);
    expect(find.byIcon(Icons.headset_mic_rounded), findsOneWidget);
    expect(find.byIcon(Icons.arrow_forward_rounded), findsOneWidget);

    // 悬停触发高亮与流光，仍可稳定收敛
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: Offset.zero);
    addTearDown(mouse.removePointer);
    final center = tester.getCenter(find.byKey(const Key('compact-room-btn')));
    await mouse.moveTo(center);
    await tester.pump(const Duration(milliseconds: 120));
    await tester.pumpAndSettle();

    // 按压与抬起触发回调
    await tester.tap(find.byKey(const Key('compact-room-btn')));
    await tester.pumpAndSettle();
    expect(tapped, 1);
    expect(tester.takeException(), isNull);
  });

  testWidgets('紧凑型进入订单房按钮在 320px 窄屏订单底栏不溢出', (tester) async {
    tester.view.physicalSize = const Size(320, 640);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(
      MaterialApp(
        theme: OriginTheme.light(),
        home: Scaffold(
          body: Padding(
            padding: const EdgeInsets.all(16),
            child: Container(
              padding: const EdgeInsets.all(16),
              color: OriginColors.surface,
              child: Row(
                children: [
                  const Expanded(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('20 原石', maxLines: 1),
                        Text('12-17 10:35', maxLines: 1),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  OrderRoomEntryButton(
                    label: '进入订单房',
                    compact: true,
                    onPressed: () {},
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );

    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);
  });

  testWidgets('通栏进入订单房按钮支持禁用态与减少动画模式', (tester) async {
    var tapped = 0;
    await tester.pumpWidget(
      MaterialApp(
        theme: OriginTheme.light(),
        home: MediaQuery(
          data: const MediaQueryData(disableAnimations: true),
          child: Scaffold(
            body: Padding(
              padding: const EdgeInsets.all(16),
              child: OrderRoomEntryButton(
                key: const Key('expanded-disabled-room-btn'),
                label: '进入订单语音室',
                onPressed: null,
              ),
            ),
          ),
        ),
      ),
    );

    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('expanded-disabled-room-btn')));
    await tester.pumpAndSettle();
    expect(tapped, 0);
    expect(find.text('进入订单语音室'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
