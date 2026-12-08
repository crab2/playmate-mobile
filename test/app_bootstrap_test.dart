import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:origin_club/core/app_container.dart';
import 'package:origin_club/main.dart';

void main() {
  testWidgets('启动时立刻画出 Flutter 加载页', (tester) async {
    final gate = Completer<AppContainer>();
    addTearDown(() {
      if (!gate.isCompleted) {
        gate.completeError(Exception('test ended'));
      }
    });

    await tester.pumpWidget(OriginClubBootstrap(boot: () => gate.future));

    expect(find.byKey(const Key('app-loading')), findsOneWidget);
    expect(find.text('正在连接俱乐部…'), findsOneWidget);
    expect(find.text('起源电竞'), findsOneWidget);
  });

  testWidgets('bootstrap 失败后可以重试', (tester) async {
    var calls = 0;
    await tester.pumpWidget(
      OriginClubBootstrap(
        boot: () async {
          calls += 1;
          throw Exception('offline');
        },
      ),
    );
    await tester.pump();
    await tester.pump();

    expect(find.byKey(const Key('app-loading-retry')), findsOneWidget);
    expect(find.text('启动失败'), findsOneWidget);
    expect(calls, 1);

    await tester.tap(find.byKey(const Key('app-loading-retry')));
    await tester.pump();
    await tester.pump();

    expect(calls, 2);
    expect(find.byKey(const Key('app-loading-retry')), findsOneWidget);
  });
}
